import { PROJECT_ID } from './helpers';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  RulesTestContext,
  RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import { collection, deleteField, doc, getDoc, getDocs, query, serverTimestamp, setDoc, Timestamp, updateDoc, where } from 'firebase/firestore';
import { getBytes, ref, uploadBytes } from 'firebase/storage';

const ROOT = resolve(__dirname, '..', '..', '..');
let env: RulesTestEnvironment;

const ADMIN_TOKEN = { email: 'boss@example.com', email_verified: true, admin: true, firebase: { sign_in_provider: 'google.com' as const } };
const OLD_ADMIN_EMAIL = { email: 'sleepyheadaitr@gmail.com', email_verified: true };
const upload = (ctx: RulesTestContext, path: string, size = 100) =>
  uploadBytes(ref(ctx.storage(), path), new Uint8Array(size), { contentType: 'application/octet-stream' });

async function seed(path: string, data: object) {
  await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), path), data));
}

before(async () => {
  const [fsHost, fsPort] = process.env.FIRESTORE_EMULATOR_HOST!.split(':');
  const [stHost, stPort] = process.env.FIREBASE_STORAGE_EMULATOR_HOST!.split(':');
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: readFileSync(resolve(ROOT, 'firestore.rules'), 'utf8'), host: fsHost, port: Number(fsPort) },
    storage: { rules: readFileSync(resolve(ROOT, 'storage.rules'), 'utf8'), host: stHost, port: Number(stPort) },
  });
});
after(() => env.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  await env.clearStorage();
});

describe('firestore.rules: admin via custom claim', () => {
  it('a verified admin claim reads any profile; the old hard-coded e-mail no longer does', async () => {
    await seed('users/u1', { displayName: 'U1' });
    await assertSucceeds(getDoc(doc(env.authenticatedContext('boss', ADMIN_TOKEN).firestore(), 'users/u1')));
    await assertFails(getDoc(doc(env.authenticatedContext('old', OLD_ADMIN_EMAIL).firestore(), 'users/u1')));
    await assertFails(getDoc(doc(env.authenticatedContext('boss', { ...ADMIN_TOKEN, email_verified: false }).firestore(), 'users/u1')));
  });

  it('the admin claim counts only with Google sign-in', async () => {
    await seed('users/u1', { displayName: 'U1' });
    const passwordAdmin = env.authenticatedContext('boss', { ...ADMIN_TOKEN, firebase: { sign_in_provider: 'password' } }).firestore();
    await assertFails(getDoc(doc(passwordAdmin, 'users/u1')));
    await assertFails(setDoc(doc(passwordAdmin, 'admin_audit_logs/l1'), { action: 'x', adminEmail: ADMIN_TOKEN.email, createdAt: serverTimestamp() }));
  });

  it('user_moderation is admin-read-only (written by adminSetUserBan only)', async () => {
    await seed('user_moderation/u1', { restrictedFeatures: ['trip_create'] });
    const admin = env.authenticatedContext('boss', ADMIN_TOKEN).firestore();
    await assertSucceeds(getDoc(doc(admin, 'user_moderation/u1')));
    await assertFails(setDoc(doc(admin, 'user_moderation/u1'), { restrictedFeatures: [] }));
    await assertFails(getDoc(doc(env.authenticatedContext('u1').firestore(), 'user_moderation/u1')));
    await assertFails(setDoc(doc(env.authenticatedContext('u1').firestore(), 'user_moderation/u1'), { restrictedFeatures: [] }));
  });

  it('vault support access and the append-only audit log are unchanged', async () => {
    await seed('vault_keys/u1', { key: 'k' });
    const admin = env.authenticatedContext('boss', ADMIN_TOKEN).firestore();
    await assertSucceeds(getDoc(doc(admin, 'vault_keys/u1')));
    await assertFails(setDoc(doc(admin, 'vault_keys/u1'), { key: 'other' }));
    const entry = { action: 'vault_view', adminEmail: ADMIN_TOKEN.email, createdAt: serverTimestamp() };
    await assertSucceeds(setDoc(doc(admin, 'admin_audit_logs/l1'), entry));
    await assertFails(updateDoc(doc(admin, 'admin_audit_logs/l1'), { action: 'edited' }));
    await assertSucceeds(setDoc(doc(admin, 'users/u1'), { isPremium: true }, { merge: true }));
  });

  it('audit entries need the server time and the own e-mail of the admin (no backdating or spoofing)', async () => {
    const admin = env.authenticatedContext('boss', ADMIN_TOKEN).firestore();
    await assertFails(setDoc(doc(admin, 'admin_audit_logs/a'), { action: 'x', adminEmail: ADMIN_TOKEN.email }));
    await assertFails(setDoc(doc(admin, 'admin_audit_logs/b'),
      { action: 'x', adminEmail: ADMIN_TOKEN.email, createdAt: Timestamp.fromMillis(Date.now() - 86_400_000) }));
    await assertFails(setDoc(doc(admin, 'admin_audit_logs/c'), { action: 'x', adminEmail: 'other@example.com', createdAt: serverTimestamp() }));
    await assertFails(setDoc(doc(env.authenticatedContext('u1').firestore(), 'admin_audit_logs/d'),
      { action: 'x', adminEmail: 'u1@example.com', createdAt: serverTimestamp() }));
  });

  it('admin summaries are readable by admins and written only by Cloud Functions', async () => {
    await seed('admin_stats/latest', { totals: { users: 1 } });
    await seed('admin_jobs/inactivity_scan', { scanned: 0 });
    const admin = env.authenticatedContext('boss', ADMIN_TOKEN).firestore();
    await assertSucceeds(getDoc(doc(admin, 'admin_stats/latest')));
    await assertSucceeds(getDoc(doc(admin, 'admin_jobs/inactivity_scan')));
    await assertFails(setDoc(doc(admin, 'admin_stats/latest'), { totals: {} }));
    await assertFails(setDoc(doc(admin, 'admin_jobs/new'), { x: 1 }));
    await assertFails(getDoc(doc(env.authenticatedContext('u1').firestore(), 'admin_stats/latest')));
  });

  it('server-only collections are closed to users and admins', async () => {
    await seed('vault_pin_otps/u1', { hash: 'h' });
    await seed('trip_invites/PB-AAAA-BBBB', { tripId: 't' });
    await seed('admin_stats_index/trips-0', { rows: { t1: [0, 0, 0, '', '', 'u1', 'JP', 'Tokyo'] } });
    for (const ctx of [env.authenticatedContext('u1'), env.authenticatedContext('boss', ADMIN_TOKEN)]) {
      const db = ctx.firestore();
      await assertFails(getDoc(doc(db, 'vault_pin_otps/u1')));
      await assertFails(getDoc(doc(db, 'trip_invites/PB-AAAA-BBBB')));
      await assertFails(setDoc(doc(db, 'trip_invites/PB-CCCC-DDDD'), { tripId: 't' }));
      await assertFails(setDoc(doc(db, 'play_purchases/x'), { uid: 'u1' }));
      await assertFails(setDoc(doc(db, 'rate_limits/x'), { count: 0 }));
      await assertFails(getDoc(doc(db, 'admin_stats_index/trips-0')));
      await assertFails(setDoc(doc(db, 'admin_stats_index/trips'), { shards: 1 }));
    }
  });
});

describe('firestore.rules: server-owned profile fields', () => {
  it('a user cannot create, change or delete playSubscription / vaultUsage / proExpiresAt', async () => {
    const db = env.authenticatedContext('u1').firestore();
    const future = Timestamp.fromMillis(Date.now() + 86_400_000);
    await assertFails(setDoc(doc(db, 'users/u1'), { playSubscription: { active: true, expiresAt: future } }));
    await assertFails(setDoc(doc(db, 'users/u1'), { vaultUsage: { count: 0, bytes: 0 } }));
    await assertSucceeds(setDoc(doc(db, 'users/u1'), { displayName: 'me' }));

    await seed('users/u1', {
      displayName: 'me',
      playSubscription: { active: false, expiresAt: future },
      vaultUsage: { count: 5, bytes: 10 },
      isPro: true,
      proExpiresAt: future,
    });
    await assertFails(updateDoc(doc(db, 'users/u1'), { 'playSubscription.active': true }));
    await assertFails(updateDoc(doc(db, 'users/u1'), { 'vaultUsage.count': 0 }));
    await assertFails(updateDoc(doc(db, 'users/u1'), { proExpiresAt: deleteField() }));
    await assertSucceeds(updateDoc(doc(db, 'users/u1'), { displayName: 'new', marketingNotificationsOptIn: true }));
  });

  it('a collaborator still cannot add themselves to a trip (joining is server-side)', async () => {
    await seed('trips/t1', { user_id: 'owner', collaborators: ['friend'] });
    const friend = env.authenticatedContext('friend').firestore();
    const stranger = env.authenticatedContext('stranger').firestore();
    await assertFails(updateDoc(doc(friend, 'trips/t1'), { collaborators: ['friend', 'stranger'] }));
    await assertFails(updateDoc(doc(stranger, 'trips/t1'), { collaborators: ['friend', 'stranger'] }));
  });
});

describe('firestore.rules: K10 friendships and the deletion archive', () => {
  const as = (uid: string) => env.authenticatedContext(uid).firestore();
  const request = (from: string, to: string) => ({ users: [from, to], requesterId: from, receiverId: to, status: 'pending' });

  it('a friend request must use the sorted pair id, so one pair has one document', async () => {
    await assertSucceeds(setDoc(doc(as('bob'), 'friendships/alice_bob'), request('bob', 'alice')));
    await assertFails(setDoc(doc(as('carol'), 'friendships/random-id'), request('carol', 'alice')));
    await assertFails(setDoc(doc(as('carol'), 'friendships/carol_alice'), request('carol', 'alice')));
    await assertSucceeds(setDoc(doc(as('carol'), 'friendships/alice_carol'), request('carol', 'alice')));
    // The reverse request lands on the same document and may not overwrite the pending one.
    await assertFails(setDoc(doc(as('alice'), 'friendships/alice_bob'), request('alice', 'bob')));
    await assertSucceeds(updateDoc(doc(as('alice'), 'friendships/alice_bob'), { status: 'accepted' }));
  });

  it('only the Admin SDK writes deleted_accounts_archive; admins may read it', async () => {
    const entry = { tripCount: 1, countryCount: 1, itemCount: 0, expenseCount: 0, isPro: false, locale: 'tr', accountAgeDays: 3, platform: 'android', deletedAt: serverTimestamp() };
    await assertFails(setDoc(doc(as('u1'), 'deleted_accounts_archive/a1'), entry));
    const admin = env.authenticatedContext('boss', ADMIN_TOKEN).firestore();
    await assertFails(setDoc(doc(admin, 'deleted_accounts_archive/a2'), entry));
    await seed('deleted_accounts_archive/a3', { ...entry, deletedAt: Timestamp.now() });
    await assertSucceeds(getDoc(doc(admin, 'deleted_accounts_archive/a3')));
    await assertFails(getDoc(doc(as('u1'), 'deleted_accounts_archive/a3')));
    await assertFails(updateDoc(doc(admin, 'deleted_accounts_archive/a3'), { isPro: true }));
  });
});

describe('storage.rules: vault quota from server-side usage', () => {
  const path = (uid: string, id: string) => `users/${uid}/vault/${id}.bin`;

  it('nothing changes while there is no server usage (Spark / no functions)', async () => {
    await assertSucceeds(upload(env.authenticatedContext('u1'), path('u1', 'a')));
    await seed('users/u1', { displayName: 'no usage yet' });
    await assertSucceeds(upload(env.authenticatedContext('u1'), path('u1', 'b')));
  });

  it('Free at 5 files: a new file is blocked, replacing an existing one is allowed', async () => {
    await assertSucceeds(upload(env.authenticatedContext('u1'), path('u1', 'a')));
    await seed('users/u1', { vaultUsage: { count: 5, bytes: 500 } });
    const ctx = env.authenticatedContext('u1');
    await assertFails(upload(ctx, path('u1', 'new')));
    await assertSucceeds(upload(ctx, path('u1', 'a')));
  });

  it('Free over 50 MB is blocked; a verified Pro subscription lifts both limits', async () => {
    await seed('users/u1', { vaultUsage: { count: 1, bytes: 50 * 1024 * 1024 } });
    await assertFails(upload(env.authenticatedContext('u1'), path('u1', 'x'), 1000));
    await seed('users/u1', {
      vaultUsage: { count: 9, bytes: 50 * 1024 * 1024 },
      playSubscription: { active: true, expiresAt: Timestamp.fromMillis(Date.now() + 86_400_000) },
    });
    await assertSucceeds(upload(env.authenticatedContext('u1'), path('u1', 'x'), 1000));
  });

  it('admin claim reads vault blobs for support; the old e-mail and strangers cannot', async () => {
    await assertSucceeds(upload(env.authenticatedContext('u1'), path('u1', 'a')));
    await assertSucceeds(getBytes(ref(env.authenticatedContext('boss', ADMIN_TOKEN).storage(), path('u1', 'a'))));
    await assertFails(getBytes(ref(env.authenticatedContext('old', OLD_ADMIN_EMAIL).storage(), path('u1', 'a'))));
    await assertFails(getBytes(ref(env.authenticatedContext('u2').storage(), path('u1', 'a'))));
    await assertFails(upload(env.authenticatedContext('boss', ADMIN_TOKEN), path('u1', 'a')));
  });
});

describe('firestore.rules: usernames registry cannot be enumerated', () => {
  it('single handle get works; listing is limited to the caller\'s own handles', async () => {
    await seed('usernames/alice', { uid: 'u1' });
    await seed('usernames/bob', { uid: 'u2' });
    const u2 = env.authenticatedContext('u2').firestore();
    await assertSucceeds(getDoc(doc(u2, 'usernames/alice')));
    await assertFails(getDocs(collection(u2, 'usernames')));
    await assertFails(getDocs(query(collection(u2, 'usernames'), where('uid', '==', 'u1'))));
    await assertSucceeds(getDocs(query(collection(u2, 'usernames'), where('uid', '==', 'u2'))));
    await assertSucceeds(getDocs(collection(env.authenticatedContext('boss', ADMIN_TOKEN).firestore(), 'usernames')));
  });
});

describe('O9: ban is the `banned` custom claim (no profile read)', () => {
  const trip = { user_id: 'u1', title: 'Roma', server_updated_at: serverTimestamp() };

  it('a banned claim blocks writes; a banStatus field alone no longer does', async () => {
    await assertFails(setDoc(doc(env.authenticatedContext('u1', { banned: true }).firestore(), 'trips/t1'), trip));
    await seed('users/u1', { banStatus: 'permanent' });
    await assertFails(updateDoc(doc(env.authenticatedContext('u1', { banned: true }).firestore(), 'users/u1'), { displayName: 'x' }));
    await assertSucceeds(setDoc(doc(env.authenticatedContext('u1').firestore(), 'trips/t1'), trip));
  });
});

describe('O12b: feedback screenshots live in Storage', () => {
  const entry = (uid: string, id: string, extra: object = {}) =>
    ({ id, user_id: uid, user_email: 'a@b.c', message: 'hi', created_at: new Date().toISOString(), status: 'new', ...extra });
  const jpg = (ctx: RulesTestContext, path: string, size = 100, contentType = 'image/jpeg') =>
    uploadBytes(ref(ctx.storage(), path), new Uint8Array(size), { contentType });

  it('new entries may not carry image_base64, only their own Storage path', async () => {
    const db = env.authenticatedContext('u1').firestore();
    await assertFails(setDoc(doc(db, 'user_feedback/fb_1'), entry('u1', 'fb_1', { image_base64: 'AAAA' })));
    await assertFails(setDoc(doc(db, 'user_feedback/fb_2'), entry('u1', 'fb_2', { imageStoragePath: 'feedback_images/u2/fb_2.jpg' })));
    await assertSucceeds(setDoc(doc(db, 'user_feedback/fb_3'), entry('u1', 'fb_3', { imageStoragePath: 'feedback_images/u1/fb_3.jpg' })));
    await seed('user_feedback/legacy', entry('u1', 'legacy', { image_base64: 'AAAA' }));
    await assertSucceeds(getDoc(doc(env.authenticatedContext('boss', ADMIN_TOKEN).firestore(), 'user_feedback/legacy')));
  });

  it('own folder, image type, 2 MB; only an admin reads', async () => {
    const u1 = env.authenticatedContext('u1');
    await assertSucceeds(jpg(u1, 'feedback_images/u1/fb_1.jpg'));
    await assertFails(jpg(u1, 'feedback_images/u2/fb_1.jpg'));
    await assertFails(jpg(u1, 'feedback_images/u1/fb_2.jpg', 100, 'application/pdf'));
    await assertFails(jpg(u1, 'feedback_images/u1/fb_3.jpg', 2 * 1024 * 1024 + 1));
    await assertFails(jpg(u1, 'feedback_images/u1/other.png'));
    await assertFails(getBytes(ref(u1.storage(), 'feedback_images/u1/fb_1.jpg')));
    await assertSucceeds(getBytes(ref(env.authenticatedContext('boss', ADMIN_TOKEN).storage(), 'feedback_images/u1/fb_1.jpg')));
  });
});
