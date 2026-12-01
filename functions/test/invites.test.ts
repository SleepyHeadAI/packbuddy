import { call, rejectsWith, resetEmulators } from './helpers';
import assert from 'node:assert/strict';
import { beforeEach, describe, it } from 'node:test';
import { Timestamp } from 'firebase-admin/firestore';
import { db } from '../src/core/app';
import { createTripInvite, INVITE_MAX_USES, joinTripByInvite, newInviteCode, normalizeInviteCode } from '../src/trips/invites';

const OWNER = { uid: 'owner' };
const GUEST = { uid: 'guest' };

describe('invite code format', () => {
  it('generates unambiguous PB-XXXX-XXXX codes and normalizes typed input', () => {
    for (let i = 0; i < 200; i++) assert.match(newInviteCode(), /^PB-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}$/);
    assert.equal(normalizeInviteCode(' pb abcd-efgh '), 'PB-ABCD-EFGH');
    assert.equal(normalizeInviteCode('ABCDEFGH'), 'PB-ABCD-EFGH');
    assert.equal(normalizeInviteCode('PB-ABCD-EFG0'), null, '0 is not in the alphabet');
    assert.equal(normalizeInviteCode('PB-ABC'), null);
  });
});

describe('createTripInvite / joinTripByInvite', () => {
  beforeEach(async () => {
    await resetEmulators();
    await db().doc('trips/t1').set({ user_id: OWNER.uid, collaborators: [], updated_at: 1 });
  });

  it('only the owner gets a code; a live code is reused', async () => {
    const first = await call(createTripInvite, { tripId: 't1' }, OWNER);
    assert.match(first.code as string, /^PB-/);
    assert.equal(first.maxUses, INVITE_MAX_USES);
    assert.equal((await call(createTripInvite, { tripId: 't1' }, OWNER)).code, first.code);
    await rejectsWith(call(createTripInvite, { tripId: 't1' }, GUEST), 'permission-denied', 'not_trip_owner');
    await rejectsWith(call(createTripInvite, { tripId: 'missing' }, OWNER), 'not-found', 'trip_not_found');
  });

  it('joining adds the caller to collaborators and consumes one use', async () => {
    const { code } = await call<{ code: string }>(createTripInvite, { tripId: 't1' }, OWNER);
    const res = await call(joinTripByInvite, { code: code.toLowerCase().replace(/-/g, ' ') }, GUEST);
    assert.deepEqual(res, { tripId: 't1', alreadyMember: false });

    const trip = (await db().doc('trips/t1').get()).data()!;
    assert.deepEqual(trip.collaborators, [GUEST.uid]);
    assert.equal(trip.isShared, true);
    assert.ok(trip.updated_at > 1);
    assert.equal(Date.parse(trip.updatedAt), trip.updated_at, 'both timestamp spellings move together');
    assert.ok(trip.server_updated_at instanceof Timestamp, 'Sync v2: the join is visible to delta reads');
    const invite = (await db().doc(`trip_invites/${code}`).get()).data()!;
    assert.equal(invite.uses, 1);

    // Joining again or as the owner does not consume a use.
    assert.deepEqual(await call(joinTripByInvite, { code }, GUEST), { tripId: 't1', alreadyMember: true });
    assert.deepEqual(await call(joinTripByInvite, { code }, OWNER), { tripId: 't1', alreadyMember: true });
    assert.equal((await db().doc(`trip_invites/${code}`).get()).get('uses'), 1);
  });

  it('rejects unknown, expired, revoked and used-up codes, and banned callers', async () => {
    const { code } = await call<{ code: string }>(createTripInvite, { tripId: 't1' }, OWNER);
    await rejectsWith(call(joinTripByInvite, { code: 'PB-ZZZZ-ZZZZ' }, GUEST), 'not-found', 'invite_invalid');
    await rejectsWith(call(joinTripByInvite, { code: 'not a code' }, GUEST), 'not-found', 'invite_invalid');

    await db().doc(`trip_invites/${code}`).update({ uses: INVITE_MAX_USES });
    await rejectsWith(call(joinTripByInvite, { code }, GUEST), 'resource-exhausted', 'invite_exhausted');

    await db().doc(`trip_invites/${code}`).update({ uses: 0, expiresAt: Timestamp.fromMillis(Date.now() - 1) });
    await rejectsWith(call(joinTripByInvite, { code }, GUEST), 'failed-precondition', 'invite_expired');

    await db().doc(`trip_invites/${code}`).update({ expiresAt: Timestamp.fromMillis(Date.now() + 60_000), revoked: true });
    await rejectsWith(call(joinTripByInvite, { code }, GUEST), 'failed-precondition', 'invite_expired');

    await db().doc(`trip_invites/${code}`).update({ revoked: false });
    await db().doc(`users/${GUEST.uid}`).set({ banStatus: 'temporary' });
    await rejectsWith(call(joinTripByInvite, { code }, GUEST), 'permission-denied', 'banned');
    assert.deepEqual((await db().doc('trips/t1').get()).get('collaborators'), []);
  });

  it('caps guessing: the 11th join attempt within an hour is rate limited', async () => {
    for (let i = 0; i < 10; i++) {
      await rejectsWith(call(joinTripByInvite, { code: 'PB-ZZZZ-ZZZ2' }, GUEST), 'not-found');
    }
    await rejectsWith(call(joinTripByInvite, { code: 'PB-ZZZZ-ZZZ2' }, GUEST), 'resource-exhausted', 'rate_limited');
  });
});
