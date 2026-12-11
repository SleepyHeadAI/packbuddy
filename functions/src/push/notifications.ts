import { DocumentData, FieldPath, FieldValue, Query } from 'firebase-admin/firestore';
import * as logger from 'firebase-functions/logger';
import { onDocumentCreated } from 'firebase-functions/v2/firestore';
import { db } from '../core/app';
import { deps } from '../core/deps';
import { isProUser } from '../core/entitlement';

const MAX_TOKENS_PER_SEND = 500;
const STALE_TOKEN_ERRORS = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

/**
 * ETK/KVKK: only plain service announcements go out without marketing consent. Discounts,
 * campaigns, feature promos and anything that opens the paywall are marketing.
 */
export function isMarketingBroadcast(data: DocumentData): boolean {
  return data.type !== 'announcement' || data.targetAction === 'paywall';
}

const DAY = 86_400_000;

/** O10: the broadcast uses a filter beyond the plan (language, upcoming trip, Pro gate in 7 days). */
export function hasExtendedAudience(b: DocumentData): boolean {
  return (typeof b.targetLanguage === 'string' && b.targetLanguage.trim() !== '') ||
    b.targetUpcomingTrip === true || b.targetProGate7d === true;
}

/**
 * Who a broadcast reaches: the plan filter for everyone; extended filters only reach users with
 * analytics consent (the app writes `nextTripAt` / `lastProGateAt` only then). Mirrors the app's
 * `BroadcastAudience.matches`.
 */
export function matchesAudience(b: DocumentData, user: DocumentData, now = Date.now()): boolean {
  const plan = typeof b.targetAudience === 'string' ? b.targetAudience : 'all';
  const pro = isProUser(user, now);
  if ((plan === 'free_only' && pro) || (plan === 'pro_only' && !pro)) return false;
  if (!hasExtendedAudience(b)) return true;
  if (user.legalAnalyticsConsent !== true) return false;
  const lang = typeof b.targetLanguage === 'string' ? b.targetLanguage.trim().toLowerCase() : '';
  if (lang && String(user.appLanguage ?? '').toLowerCase() !== lang) return false;
  const today = new Date(now).toISOString().slice(0, 10);
  if (b.targetUpcomingTrip === true && !(typeof user.nextTripAt === 'string' && user.nextTripAt >= today)) return false;
  if (b.targetProGate7d === true) {
    const gate = typeof user.lastProGateAt === 'string' ? Date.parse(user.lastProGateAt) : NaN;
    if (!(gate >= now - 7 * DAY)) return false;
  }
  return true;
}

function tokensOf(user: DocumentData): string[] {
  const list = Array.isArray(user.fcmTokens) ? user.fcmTokens : [];
  return [...new Set([...list, user.fcmToken].filter((t): t is string => typeof t === 'string' && t.length > 0))];
}

/** Data-only payload: the app's background handler shows it, de-duplicates by `id` and records history. */
async function sendToTokens(owners: Map<string, string>, data: Record<string, string>): Promise<{ success: number; failure: number }> {
  const tokens = [...owners.keys()];
  let success = 0;
  let failure = 0;
  for (let i = 0; i < tokens.length; i += MAX_TOKENS_PER_SEND) {
    const batch = tokens.slice(i, i + MAX_TOKENS_PER_SEND);
    const res = await deps.push().sendEachForMulticast({ tokens: batch, data, android: { priority: 'high' } });
    success += res.successCount;
    failure += res.failureCount;
    const cleanup = res.responses.flatMap((r, idx) =>
      !r.success && STALE_TOKEN_ERRORS.has(r.error?.code ?? '') ? [batch[idx]] : []);
    await Promise.all(cleanup.map((token) => {
      const ref = db().collection('users').doc(owners.get(token)!);
      return db().runTransaction(async (tx) => {
        const user = await tx.get(ref);
        if (!user.exists) return;
        tx.update(ref, {
          fcmTokens: FieldValue.arrayRemove(token),
          ...(user.get('fcmToken') === token ? { fcmToken: FieldValue.delete() } : {}),
        });
      }).catch((err) => logger.warn('stale token cleanup failed', err));
    }));
  }
  return { success, failure };
}

/**
 * Admin broadcast → real FCM push, also when the app is closed. Marketing broadcasts only reach
 * users whose `marketingNotificationsOptIn` is true (recorded with a server timestamp in Phase 1).
 */
export const broadcastPush = onDocumentCreated('broadcast_announcements/{id}', async (event) => {
  const snap = event.data;
  const b = snap?.data();
  if (!snap || !b || b.active === false || b.push) return;

  const marketing = isMarketingBroadcast(b);
  const owners = new Map<string, string>();
  let recipients = 0;

  let page: Query = db().collection('users');
  if (marketing) page = page.where('marketingNotificationsOptIn', '==', true);
  if (hasExtendedAudience(b)) page = page.where('legalAnalyticsConsent', '==', true);
  page = page.orderBy(FieldPath.documentId()).limit(500);
  for (let last: string | undefined; ;) {
    const users = await (last ? page.startAfter(last) : page).get();
    for (const u of users.docs) {
      const data = u.data();
      if (marketing && data.marketingNotificationsOptIn !== true) continue;
      if (!matchesAudience(b, data)) continue;
      const tokens = tokensOf(data);
      if (tokens.length) recipients++;
      for (const t of tokens) owners.set(t, u.id);
    }
    if (users.size < 500) break;
    last = users.docs[users.docs.length - 1].id;
  }

  const id = event.params.id;
  const targetAction = typeof b.targetAction === 'string' ? b.targetAction : '';
  const result = await sendToTokens(owners, {
    id,
    title: String(b.title ?? ''),
    body: String(b.message ?? ''),
    message: String(b.message ?? ''),
    type: String(b.type ?? 'announcement'),
    targetAction,
    payload: `broadcast:${targetAction}:${id}`,
    ...(typeof b.discountPercent === 'number' ? { discountPercent: String(b.discountPercent) } : {}),
  });
  await snap.ref.set({
    push: { sentAt: FieldValue.serverTimestamp(), marketing, recipients, successCount: result.success, failureCount: result.failure },
  }, { merge: true });
  logger.info('Broadcast push sent', { id, marketing, recipients, ...result });
});

/**
 * Admin warning / notice to one user (users/{uid}/notifications) → push to that user's devices.
 * These are account/service messages, so no marketing consent applies.
 */
export const userNotificationPush = onDocumentCreated('users/{uid}/notifications/{notifId}', async (event) => {
  const n = event.data?.data();
  if (!n) return;
  const { uid, notifId } = event.params;
  const user = (await db().collection('users').doc(uid).get()).data();
  const owners = new Map(tokensOf(user ?? {}).map((t) => [t, uid] as const));
  if (!owners.size) return;
  const result = await sendToTokens(owners, {
    id: notifId,
    title: String(n.title ?? ''),
    body: String(n.message ?? ''),
    message: String(n.message ?? ''),
    type: 'admin_warning',
    payload: `admin_warning:${notifId}`,
  });
  logger.info('User notification push sent', { uid, notifId, ...result });
});
