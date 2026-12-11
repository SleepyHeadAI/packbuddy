import { randomInt } from 'node:crypto';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { onCall } from 'firebase-functions/v2/https';
import { db } from '../core/app';
import { assertNotBanned, enforceRateLimit, fail, requireAuth, requireObject, requireString } from '../core/guard';

export const INVITE_TTL_MS = 7 * 24 * 3600 * 1000;
export const INVITE_MAX_USES = 10;

/** No 0/O/1/I: codes are read aloud and typed. 32^8 ≈ 1.1e12 codes, joins are rate limited. */
const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

export function newInviteCode(): string {
  const chars = Array.from({ length: 8 }, () => ALPHABET[randomInt(ALPHABET.length)]);
  return `PB-${chars.slice(0, 4).join('')}-${chars.slice(4).join('')}`;
}

/** Accepts any case, spaces and dashes ("pb abcd efgh" → "PB-ABCD-EFGH"). */
export function normalizeInviteCode(raw: string): string | null {
  const s = raw.toUpperCase().replace(/[^A-Z0-9]/g, '').replace(/^PB/, '');
  if (s.length !== 8 || [...s].some((c) => !ALPHABET.includes(c))) return null;
  return `PB-${s.slice(0, 4)}-${s.slice(4)}`;
}

const isOwner = (trip: FirebaseFirestore.DocumentData, uid: string) => trip.user_id === uid || trip.userId === uid;

/**
 * Trip docs carry both spellings (Trip.toJson); the app reads `updatedAt` first for sync ordering.
 * `server_updated_at` is the Sync v2 delta cursor: without it members would never see the change.
 */
export function tripTimestamps(now = new Date()) {
  return { updatedAt: now.toISOString(), updated_at: now.getTime(), server_updated_at: FieldValue.serverTimestamp() };
}

/** Callable: the trip owner gets a time- and use-limited invite code (an existing live one is reused). */
export const createTripInvite = onCall({ enforceAppCheck: true }, async (req) => {
  const { uid } = requireAuth(req);
  const tripId = requireString(requireObject(req.data), 'tripId', /^[A-Za-z0-9_-]+$/, 128);
  await enforceRateLimit(uid, 'create_invite', 20, 3600);
  await assertNotBanned(uid);

  const trip = await db().collection('trips').doc(tripId).get();
  if (!trip.exists) fail('not-found', 'trip_not_found');
  if (!isOwner(trip.data()!, uid)) fail('permission-denied', 'not_trip_owner');

  const now = Date.now();
  const live = (await db().collection('trip_invites').where('tripId', '==', tripId).get()).docs
    .find((d) => d.get('ownerUid') === uid && !d.get('revoked') &&
      (d.get('expiresAt') as Timestamp).toMillis() > now && (d.get('uses') as number) < (d.get('maxUses') as number));
  if (live) return { code: live.id, expiresAtMillis: (live.get('expiresAt') as Timestamp).toMillis(), maxUses: live.get('maxUses') };

  for (let attempt = 0; attempt < 5; attempt++) {
    const code = newInviteCode();
    const expiresAt = Timestamp.fromMillis(now + INVITE_TTL_MS);
    try {
      await db().collection('trip_invites').doc(code).create({
        tripId, ownerUid: uid, uses: 0, maxUses: INVITE_MAX_USES, revoked: false,
        redeemedBy: [], createdAt: FieldValue.serverTimestamp(), expiresAt,
      });
      return { code, expiresAtMillis: expiresAt.toMillis(), maxUses: INVITE_MAX_USES };
    } catch (err) {
      if ((err as { code?: number }).code !== 6) throw err; // 6 = ALREADY_EXISTS: draw again
    }
  }
  return fail('internal', 'invite_code_collision');
});

/**
 * Callable: joins a trip with an invite code. Server-side checks: code exists, not revoked or
 * expired, uses left, trip still exists, caller not banned. The caller's uid is added to
 * `collaborators` (which only the owner may change through the rules).
 */
export const joinTripByInvite = onCall({ enforceAppCheck: true }, async (req) => {
  const { uid } = requireAuth(req);
  const raw = requireString(requireObject(req.data), 'code', /^[A-Za-z0-9 -]+$/, 32);
  // Counted before the lookup, so guessing codes is capped too.
  await enforceRateLimit(uid, 'join_invite', 10, 3600);
  const code = normalizeInviteCode(raw);
  if (!code) fail('not-found', 'invite_invalid');
  await assertNotBanned(uid);

  return db().runTransaction(async (tx) => {
    const inviteRef = db().collection('trip_invites').doc(code);
    const invite = await tx.get(inviteRef);
    if (!invite.exists) fail('not-found', 'invite_invalid');
    const inv = invite.data()!;
    if (inv.revoked === true || (inv.expiresAt as Timestamp).toMillis() <= Date.now()) fail('failed-precondition', 'invite_expired');

    const tripRef = db().collection('trips').doc(inv.tripId as string);
    const trip = await tx.get(tripRef);
    if (!trip.exists) fail('not-found', 'trip_not_found');
    const t = trip.data()!;
    const collaborators: unknown[] = Array.isArray(t.collaborators) ? t.collaborators : [];
    if (isOwner(t, uid) || collaborators.includes(uid)) return { tripId: tripRef.id, alreadyMember: true };
    if ((inv.uses as number) >= (inv.maxUses as number)) fail('resource-exhausted', 'invite_exhausted');

    tx.update(tripRef, { collaborators: FieldValue.arrayUnion(uid), isShared: true, is_shared: 1, ...tripTimestamps() });
    tx.update(inviteRef, { uses: FieldValue.increment(1), redeemedBy: FieldValue.arrayUnion(uid) });
    return { tripId: tripRef.id, alreadyMember: false };
  });
});
