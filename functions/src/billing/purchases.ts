import { createHash } from 'node:crypto';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import * as logger from 'firebase-functions/logger';
import { onCall } from 'firebase-functions/v2/https';
import { onMessagePublished } from 'firebase-functions/v2/pubsub';
import { db, PACKAGE_NAME, PRODUCT_IDS } from '../core/app';
import { deps, PlaySubscriptionPurchase } from '../core/deps';
import { toMillis } from '../core/entitlement';
import { enforceRateLimit, fail, requireAuth, requireObject, requireString } from '../core/guard';

/** Pub/Sub topic configured as Real-time developer notifications target in Play Console. */
export const RTDN_TOPIC = 'play-rtdn';

/** CANCELED = auto-renew turned off; the user keeps Pro until `expiryTime`. */
const ENTITLED_STATES = new Set([
  'SUBSCRIPTION_STATE_ACTIVE',
  'SUBSCRIPTION_STATE_IN_GRACE_PERIOD',
  'SUBSCRIPTION_STATE_CANCELED',
]);

export const sha256 = (value: string) => createHash('sha256').update(value).digest('hex');

export interface PlayEntitlement {
  active: boolean;
  expiresAtMs: number;
  productId: string;
  state: string;
  autoRenewing: boolean;
  /** Current period is a free-trial phase (admin panel trial / conversion metrics). */
  inTrial: boolean;
  basePlanId: string;
}

export function entitlementFrom(sub: PlaySubscriptionPurchase, now = Date.now()): PlayEntitlement {
  const line = sub.lineItems?.find((l) => l.productId && PRODUCT_IDS.has(l.productId)) ?? sub.lineItems?.[0];
  const expiresAtMs = line?.expiryTime ? Date.parse(line.expiryTime) || 0 : 0;
  const state = sub.subscriptionState ?? 'SUBSCRIPTION_STATE_UNSPECIFIED';
  return {
    active: ENTITLED_STATES.has(state) && expiresAtMs > now,
    expiresAtMs,
    productId: line?.productId ?? '',
    state,
    autoRenewing: line?.autoRenewingPlan?.autoRenewEnabled === true,
    inTrial: Boolean(line?.offerPhase?.freeTrial),
    basePlanId: line?.offerDetails?.basePlanId ?? '',
  };
}

/**
 * Writes `users/{uid}.playSubscription`. A notification about an older token (e.g. the plan the
 * user switched away from) must not revoke a newer subscription that is still live.
 */
export async function writeEntitlement(uid: string, tokenHash: string, ent: PlayEntitlement): Promise<boolean> {
  const userRef = db().collection('users').doc(uid);
  return db().runTransaction(async (tx) => {
    const current = (await tx.get(userRef)).get('playSubscription');
    const otherLive = current && current.tokenHash !== tokenHash && current.active === true &&
      toMillis(current.expiresAt) > Date.now();
    if (otherLive && !ent.active) return false;
    tx.set(userRef, {
      playSubscription: {
        active: ent.active,
        expiresAt: Timestamp.fromMillis(ent.expiresAtMs),
        productId: ent.productId,
        state: ent.state,
        autoRenewing: ent.autoRenewing,
        inTrial: ent.inTrial,
        basePlanId: ent.basePlanId,
        tokenHash,
        verifiedAt: FieldValue.serverTimestamp(),
      },
    }, { merge: true });
    return true;
  });
}

/** Play API 400/404/410 means the token is not a real purchase of this app. */
function isPermanentPlayError(err: unknown): boolean {
  const status = (err as { code?: unknown; status?: unknown })?.code ?? (err as { status?: unknown })?.status;
  return status === 400 || status === 404 || status === 410;
}

/**
 * Callable: verifies a Google Play subscription purchase on the server and binds it to the
 * signed-in PackBuddy account. Pro then follows the account and Play's server time, not the device.
 */
// K5: App Check enforced; requests without a valid Play Integrity / debug token are rejected.
export const verifyPurchase = onCall({ enforceAppCheck: true }, async (req) => {
  const { uid } = requireAuth(req);
  const data = requireObject(req.data);
  const productId = requireString(data, 'productId', /^packbuddy_pro_(monthly|annual)$/, 64);
  const purchaseToken = requireString(data, 'purchaseToken', /^[A-Za-z0-9._:-]+$/, 4096);
  await enforceRateLimit(uid, 'verify_purchase', 30, 3600);

  const tokenHash = sha256(purchaseToken);
  const mappingRef = db().collection('play_purchases').doc(tokenHash);
  const mapping = await mappingRef.get();
  if (mapping.exists && mapping.get('uid') !== uid) fail('permission-denied', 'purchase_owned_by_other_account');
  if (mapping.get('voided') === true) fail('failed-precondition', 'purchase_voided');

  let sub: PlaySubscriptionPurchase;
  try {
    sub = await deps.play().getSubscription(PACKAGE_NAME, purchaseToken);
  } catch (err) {
    if (isPermanentPlayError(err)) fail('invalid-argument', 'purchase_invalid');
    logger.error('Play API unavailable', err);
    fail('unavailable', 'play_unavailable');
  }

  // The app binds purchases to sha256(uid) (Play `obfuscatedAccountId`); legacy purchases have none.
  const boundTo = sub.externalAccountIdentifiers?.obfuscatedExternalAccountId;
  if (boundTo && boundTo !== sha256(uid)) fail('permission-denied', 'purchase_owned_by_other_account');
  if (!sub.lineItems?.some((l) => l.productId === productId)) fail('invalid-argument', 'product_mismatch');

  const ent = entitlementFrom(sub);
  if (ent.active && sub.acknowledgementState === 'ACKNOWLEDGEMENT_STATE_PENDING') {
    try {
      await deps.play().acknowledge(PACKAGE_NAME, productId, purchaseToken);
    } catch (err) {
      logger.warn('acknowledge failed (the app also acknowledges)', err);
    }
  }

  // First claim wins; the transaction stops two accounts from claiming one token at once.
  await db().runTransaction(async (tx) => {
    const snap = await tx.get(mappingRef);
    if (snap.exists && snap.get('uid') !== uid) fail('permission-denied', 'purchase_owned_by_other_account');
    tx.set(mappingRef, {
      uid,
      productId,
      updatedAt: FieldValue.serverTimestamp(),
      ...(snap.exists ? {} : { createdAt: FieldValue.serverTimestamp() }),
    }, { merge: true });
  });
  await writeEntitlement(uid, tokenHash, ent);

  return { active: ent.active, expiresAtMillis: ent.expiresAtMs, productId: ent.productId, state: ent.state };
});

interface RtdnPayload {
  packageName?: string;
  subscriptionNotification?: { notificationType?: number; purchaseToken?: string; subscriptionId?: string };
  voidedPurchaseNotification?: { purchaseToken?: string; orderId?: string; refundType?: number };
  testNotification?: { version?: string };
}

/**
 * Google Play Real-time developer notifications (renewal, cancel, hold, grace, expiry, revoke,
 * refund/chargeback). Each subscription event re-reads the purchase from Play, so the stored
 * entitlement is always Play's current truth. Only transient Play errors are rethrown (retried).
 */
export const playRtdn = onMessagePublished({ topic: RTDN_TOPIC, retry: true }, async (event) => {
  let payload: RtdnPayload;
  try {
    payload = event.data.message.json as RtdnPayload;
  } catch {
    logger.warn('RTDN: unreadable message');
    return;
  }
  if (payload.packageName !== PACKAGE_NAME) {
    logger.warn('RTDN: foreign package ignored', { packageName: payload.packageName });
    return;
  }
  if (payload.testNotification) {
    logger.info('RTDN: test notification received');
    return;
  }

  const voided = payload.voidedPurchaseNotification;
  if (voided?.purchaseToken) {
    const tokenHash = sha256(voided.purchaseToken);
    const mappingRef = db().collection('play_purchases').doc(tokenHash);
    const mapping = await mappingRef.get();
    await mappingRef.set({ voided: true, voidedAt: FieldValue.serverTimestamp() }, { merge: true });
    const uid = mapping.get('uid') as string | undefined;
    if (uid) {
      await writeEntitlement(uid, tokenHash, {
        active: false,
        expiresAtMs: Date.now(),
        productId: mapping.get('productId') ?? '',
        state: 'VOIDED',
        autoRenewing: false,
        inTrial: false,
        basePlanId: '',
      });
    }
    logger.info('RTDN: purchase voided', { tokenHash, linked: Boolean(uid) });
    return;
  }

  const note = payload.subscriptionNotification;
  if (!note?.purchaseToken) return;
  const tokenHash = sha256(note.purchaseToken);
  const mapping = await db().collection('play_purchases').doc(tokenHash).get();
  const uid = mapping.get('uid') as string | undefined;
  if (!uid) {
    // The app verifies every purchase/restore; the account is linked then.
    logger.info('RTDN: token not linked to an account yet', { tokenHash, type: note.notificationType });
    return;
  }
  if (mapping.get('voided') === true) return;

  let sub: PlaySubscriptionPurchase;
  try {
    sub = await deps.play().getSubscription(PACKAGE_NAME, note.purchaseToken);
  } catch (err) {
    if (isPermanentPlayError(err)) {
      logger.warn('RTDN: Play no longer knows this token', { tokenHash });
      return;
    }
    throw err;
  }
  const ent = entitlementFrom(sub);
  const written = await writeEntitlement(uid, tokenHash, ent);
  logger.info('RTDN: entitlement updated', { tokenHash, type: note.notificationType, active: ent.active, written });
});
