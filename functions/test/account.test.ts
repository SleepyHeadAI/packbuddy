import { BUCKET, call, rejectsWith, resetEmulators } from './helpers';
import assert from 'node:assert/strict';
import { beforeEach, describe, it } from 'node:test';
import { getAuth } from 'firebase-admin/auth';
import { getStorage } from 'firebase-admin/storage';
import { db } from '../src/core/app';
import { deleteAccount, OWNED_COLLECTIONS } from '../src/account/deleteAccount';

const UID = 'leaver';
const EMAIL = 'Leaver@Example.com';
const OTHER = 'stayer';
const now = () => Math.floor(Date.now() / 1000);

async function seed() {
  await getAuth().createUser({ uid: UID, email: EMAIL.toLowerCase(), emailVerified: true });
  await getAuth().createUser({ uid: OTHER, email: 'stayer@example.com' });
  const set = (path: string, data: object) => db().doc(path).set(data);
  await set(`users/${UID}`, { appLanguage: 'tr', isPro: false });
  await set(`users/${UID}/notifications/n1`, { title: 'x' });
  await set(`users/${UID}/sessions/s1`, { durationSeconds: 5 });
  await set('trips/mine', { user_id: UID, countryCode: 'IT' });
  await set('trips/legacy', { userId: UID });
  await set('expenses/e1', { user_id: UID, trip_id: 'mine' });
  await set('documents/d1', { user_id: UID });
  await set('documents/d1/chunks/c1', { data: 'x' });
  await set('checklist_items/c1', { userId: UID });
  await set('itinerary_items/i1', { user_id: UID });
  await set('travel_map/tm1', { user_id: UID });
  await set(`vault_keys/${UID}`, { key: 'k' });
  await set('usernames/leaver', { uid: UID });
  await set('friendships/f1', { users: [UID, OTHER] });
  await set('user_feedback/fb1', { user_id: UID });
  await set('play_purchases/h1', { uid: UID });
  await set('trip_invites/PB-AAAA-BBBB', { ownerUid: UID, tripId: 'mine' });
  await set(`vault_pin_otps/${UID}`, { hash: 'h' });
  await set(`user_moderation/${UID}`, { restrictedFeatures: ['trip_create'] });
  // Someone else's shared trip lists the leaver by uid and by (legacy) e-mail.
  await set('trips/shared', {
    user_id: OTHER,
    collaborators: [UID, EMAIL.toLowerCase(), 'friend-uid'],
    memberRoles: { [UID]: 'viewer', [EMAIL.toLowerCase()]: 'viewer', 'friend-uid': 'editor' },
  });
  await set('settlements/s1', { user_id: UID, trip_id: 'shared', from_uid: UID, to_uid: OTHER, amount: 5 });
  await set(`users/${OTHER}`, { appLanguage: 'en' });
  await set('expenses/other', { user_id: OTHER, trip_id: 'shared' });
  const bucket = getStorage().bucket(BUCKET);
  await bucket.file(`users/${UID}/vault/d1.bin`).save(Buffer.from('enc'));
  await bucket.file(`users/${UID}/vault/nested/old.bin`).save(Buffer.from('enc'));
  await bucket.file(`users/${OTHER}/vault/x.bin`).save(Buffer.from('enc'));
}

describe('deleteAccount', () => {
  beforeEach(async () => {
    await resetEmulators();
    await seed();
  });

  it('purges every owned record, shared-trip reference, Storage file and the Auth user', async () => {
    const res = await call(deleteAccount, { platform: 'android' }, { uid: UID, email: EMAIL.toLowerCase(), email_verified: true, auth_time: now() });
    assert.deepEqual(res, { deleted: true });

    for (const name of OWNED_COLLECTIONS) {
      for (const field of ['user_id', 'userId']) {
        assert.equal((await db().collection(name).where(field, '==', UID).get()).size, 0, `${name}.${field}`);
      }
    }
    for (const path of [`users/${UID}`, `users/${UID}/notifications/n1`, `users/${UID}/sessions/s1`, 'documents/d1/chunks/c1',
      `vault_keys/${UID}`, 'usernames/leaver', 'friendships/f1', 'user_feedback/fb1', 'play_purchases/h1',
      'trip_invites/PB-AAAA-BBBB', `vault_pin_otps/${UID}`, `user_moderation/${UID}`]) {
      assert.equal((await db().doc(path).get()).exists, false, path);
    }
    assert.deepEqual((await db().doc('trips/shared').get()).get('collaborators'), ['friend-uid']);
    assert.deepEqual((await db().doc('trips/shared').get()).get('memberRoles'), { 'friend-uid': 'editor' });
    const [left] = await getStorage().bucket(BUCKET).getFiles({ prefix: `users/${UID}/` });
    assert.equal(left.length, 0);
    await assert.rejects(getAuth().getUser(UID), { code: 'auth/user-not-found' });

    // Other users keep everything.
    assert.equal((await db().doc('expenses/other').get()).exists, true);
    assert.equal((await db().doc(`users/${OTHER}`).get()).exists, true);
    assert.equal((await getStorage().bucket(BUCKET).file(`users/${OTHER}/vault/x.bin`).exists())[0], true);
    await getAuth().getUser(OTHER);

    const archive = (await db().collection('deleted_accounts_archive').get()).docs.map((d) => d.data());
    assert.equal(archive.length, 1);
    assert.equal(archive[0].tripCount, 1);
    assert.equal(archive[0].countryCount, 1);
    assert.equal(archive[0].locale, 'tr');
    assert.equal(archive[0].platform, 'android');
    assert.equal(archive[0].isPro, false);
  });

  it('requires a recent sign-in and deletes nothing otherwise', async () => {
    await rejectsWith(call(deleteAccount, {}, { uid: UID, auth_time: now() - 3600 }), 'failed-precondition', 'requires_recent_login');
    await rejectsWith(call(deleteAccount, {}), 'unauthenticated');
    assert.equal((await db().doc('trips/mine').get()).exists, true);
    await getAuth().getUser(UID);
  });
});
