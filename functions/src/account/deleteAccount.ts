import { getAuth } from 'firebase-admin/auth';
import { DocumentReference, FieldValue, Query } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import * as logger from 'firebase-functions/logger';
import { onCall } from 'firebase-functions/v2/https';
import { db } from '../core/app';
import { isProUser } from '../core/entitlement';
import { enforceRateLimit, fail, requireAuth, requireObject } from '../core/guard';
import { tripTimestamps } from '../trips/invites';

/** Collections whose documents carry `user_id` / `userId`; same list as the app's `ownedCollections`. */
export const OWNED_COLLECTIONS = ['trips', 'expenses', 'documents', 'checklist_items', 'itinerary_items', 'travel_map', 'settlements'];

/** The app re-authenticates right before calling, so the token must be this fresh. */
export const RECENT_LOGIN_SECONDS = 5 * 60;

async function refsOf(query: Query): Promise<DocumentReference[]> {
  return (await query.select().get()).docs.map((d) => d.ref);
}

/** recursiveDelete also removes subcollections (documents/{id}/chunks, users/{uid}/notifications …). */
async function deleteAll(refs: DocumentReference[]): Promise<void> {
  for (const ref of refs) await db().recursiveDelete(ref);
}

/**
 * Deletes everything owned by [uid]: owned records (both owner-field spellings, with
 * subcollections), its membership in other people's shared trips, social/profile records,
 * server-side records, every Storage object under users/{uid}/ and the profile itself.
 * Each step is idempotent; failures are collected so the caller can keep the Auth user for a retry.
 */
export async function purgeUserData(uid: string, email?: string): Promise<string[]> {
  const failures: string[] = [];
  const step = async (label: string, action: () => Promise<unknown>) => {
    try {
      await action();
    } catch (err) {
      logger.error(`purge step failed: ${label}`, err);
      failures.push(label);
    }
  };
  const col = (name: string) => db().collection(name);

  for (const name of OWNED_COLLECTIONS) {
    await step(name, async () => {
      const refs = [...await refsOf(col(name).where('user_id', '==', uid)), ...await refsOf(col(name).where('userId', '==', uid))];
      await deleteAll([...new Map(refs.map((r) => [r.path, r])).values()]);
    });
  }

  // Shared trips of other owners: drop every identity of this user from `collaborators`.
  await step('shared_trips', async () => {
    const identities: string[] = [uid, ...(email ? [email, email.toLowerCase()] : [])];
    const shared = await col('trips').where('collaborators', 'array-contains-any', identities).get();
    await Promise.all(shared.docs.map((d) => {
      // Role entries are keyed by the same identities (an e-mail is personal data too).
      const roles = d.get('memberRoles') as Record<string, unknown> | undefined;
      return d.ref.update({
        collaborators: FieldValue.arrayRemove(...identities),
        ...(roles ? { memberRoles: Object.fromEntries(Object.entries(roles).filter(([k]) => !identities.includes(k))) } : {}),
        ...tripTimestamps(),
      });
    }));
  });

  await step('vault_keys', () => col('vault_keys').doc(uid).delete());
  await step('vault_pin_otps', () => col('vault_pin_otps').doc(uid).delete());
  await step('user_moderation', () => col('user_moderation').doc(uid).delete());
  await step('usernames', async () => deleteAll(await refsOf(col('usernames').where('uid', '==', uid))));
  await step('friendships', async () => deleteAll(await refsOf(col('friendships').where('users', 'array-contains', uid))));
  await step('user_feedback', async () => deleteAll(await refsOf(col('user_feedback').where('user_id', '==', uid))));
  await step('play_purchases', async () => deleteAll(await refsOf(col('play_purchases').where('uid', '==', uid))));
  await step('trip_invites', async () => deleteAll(await refsOf(col('trip_invites').where('ownerUid', '==', uid))));
  await step('storage', () => getStorage().bucket().deleteFiles({ prefix: `users/${uid}/` }));
  await step('feedback_images', () => getStorage().bucket().deleteFiles({ prefix: `feedback_images/${uid}/` }));

  // Profile (with notifications/sessions) last among data, so a failed run is still discoverable.
  if (failures.length === 0) await step('users', () => db().recursiveDelete(col('users').doc(uid)));
  await step('rate_limits', async () => deleteAll(await refsOf(col('rate_limits').where('uid', '==', uid))));
  return failures;
}

/** Anonymous metrics for `deleted_accounts_archive` (same shape its rules allow); read before the purge. */
export async function deletionArchive(uid: string, platform: string): Promise<Record<string, unknown>> {
  const profile = (await db().collection('users').doc(uid).get()).data();
  const [trips, items, expenses] = await Promise.all([
    db().collection('trips').where('user_id', '==', uid).select('countryCode', 'country_code').get(),
    db().collection('checklist_items').where('user_id', '==', uid).count().get(),
    db().collection('expenses').where('user_id', '==', uid).count().get(),
  ]);
  const countries = new Set(trips.docs.map((d) => d.get('countryCode') ?? d.get('country_code')).filter(Boolean));
  let accountAgeDays = 0;
  try {
    const created = Date.parse((await getAuth().getUser(uid)).metadata.creationTime);
    if (created) accountAgeDays = Math.floor((Date.now() - created) / 86_400_000);
  } catch {
    // Auth record already gone on a retry; the archive keeps 0.
  }
  return {
    tripCount: trips.size,
    countryCount: countries.size,
    itemCount: items.data().count,
    expenseCount: expenses.data().count,
    isPro: isProUser(profile),
    locale: String(profile?.appLanguage ?? 'en').slice(0, 16),
    accountAgeDays,
    deletedAt: FieldValue.serverTimestamp(),
    platform,
  };
}

/**
 * Callable: atomic-from-the-user's-view account deletion. The Firebase Auth user is deleted only
 * after every data step succeeded; otherwise `internal/purge_incomplete` and the user can retry.
 */
export const deleteAccount = onCall({ enforceAppCheck: true }, async (req) => {
  const { uid, email, authTime } = requireAuth(req);
  const data = requireObject(req.data);
  if (Date.now() / 1000 - authTime > RECENT_LOGIN_SECONDS) fail('failed-precondition', 'requires_recent_login');
  await enforceRateLimit(uid, 'delete_account', 5, 3600);

  const platform = typeof data.platform === 'string' ? data.platform.slice(0, 32) : 'unknown';
  const archive = await deletionArchive(uid, platform);

  const failures = await purgeUserData(uid, email);
  if (failures.length) fail('internal', 'purge_incomplete', `purge incomplete: ${failures.join(', ')}`);

  await db().collection('deleted_accounts_archive').add(archive)
    .catch((err) => logger.warn('deleted account archive failed', err));
  await getAuth().deleteUser(uid).catch((err: { code?: string }) => {
    if (err?.code !== 'auth/user-not-found') throw err;
  });
  logger.info('Account deleted', { uid });
  return { deleted: true };
});
