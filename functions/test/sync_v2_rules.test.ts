// Phase 6 (Sync v2) in firestore.rules: `server_updated_at` is the delta cursor, so it may only be
// set to the server commit time; stamped self-leave and settlement-undo writes stay allowed.
import { PROJECT_ID } from './helpers';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { after, before, beforeEach, describe, it } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment, RulesTestEnvironment } from '@firebase/rules-unit-testing';
import {
  arrayRemove,
  deleteField,
  doc,
  FieldPath,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  writeBatch,
} from 'firebase/firestore';

const ROOT = resolve(__dirname, '..', '..', '..');
const STAMP = 'server_updated_at';
let env: RulesTestEnvironment;

const db = (uid: string) => env.authenticatedContext(uid).firestore();
const owner = () => db('owner');
const editor = () => db('ed');
const viewer = () => db('view');
const forgedFuture = () => Timestamp.fromMillis(Date.now() + 365 * 86_400_000);
const forgedPast = () => Timestamp.fromMillis(1_000);
const stamped = (data: object) => ({ ...data, [STAMP]: serverTimestamp() });

async function seed(path: string, data: object) {
  await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), path), { ...data, [STAMP]: Timestamp.fromMillis(5_000) }));
}

before(async () => {
  const [host, port] = process.env.FIRESTORE_EMULATOR_HOST!.split(':');
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: readFileSync(resolve(ROOT, 'firestore.rules'), 'utf8'), host, port: Number(port) },
  });
});
after(() => env.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  await seed('trips/t1', { user_id: 'owner', title: 'Roma', collaborators: ['ed', 'view'], memberRoles: { view: 'viewer' } });
  await seed('expenses/e1', { user_id: 'ed', trip_id: 't1', amount: 5 });
  await seed('checklist_items/c1', { user_id: 'owner', trip_id: 't1', is_packed: 0 });
  await seed('itinerary_items/i1', { user_id: 'owner', trip_id: 't1', title: 'Kolezyum' });
  await seed('documents/d1', { user_id: 'owner', title: 'Passport' });
  await seed('settlements/s1', { user_id: 'ed', trip_id: 't1', from_uid: 'ed', to_uid: 'owner', amount: 5, currency: 'TRY', is_deleted: 0 });
});

describe('Sync v2: server_updated_at must be the commit time', () => {
  it('trip create: serverTimestamp() passes, a forged future or past stamp fails', async () => {
    const trip = { user_id: 'owner', userId: 'owner', title: 'Lisbon', collaborators: [] };
    await assertSucceeds(setDoc(doc(owner(), 'trips/t2'), stamped(trip)));
    await assertFails(setDoc(doc(owner(), 'trips/t3'), { ...trip, [STAMP]: forgedFuture() }));
    await assertFails(setDoc(doc(owner(), 'trips/t4'), { ...trip, [STAMP]: forgedPast() }));
  });

  it('trip update: owner and editor stamp with the server time; a forged stamp fails', async () => {
    await assertSucceeds(updateDoc(doc(owner(), 'trips/t1'), stamped({ title: 'Roma 2026' })));
    await assertSucceeds(updateDoc(doc(editor(), 'trips/t1'), stamped({ title: 'Roma by ed' })));
    await assertFails(updateDoc(doc(owner(), 'trips/t1'), { title: 'x', [STAMP]: forgedFuture() }));
    await assertFails(updateDoc(doc(editor(), 'trips/t1'), { title: 'x', [STAMP]: forgedPast() }));
  });

  it('an update that leaves the stored stamp untouched is still allowed (older writers)', async () => {
    await assertSucceeds(updateDoc(doc(owner(), 'trips/t1'), { title: 'no stamp' }));
    await assertSucceeds(updateDoc(doc(editor(), 'expenses/e1'), { amount: 6 }));
  });

  for (const [path, fresh] of [
    ['expenses/e1', 'expenses/e2'],
    ['checklist_items/c1', 'checklist_items/c2'],
    ['itinerary_items/i1', 'itinerary_items/i2'],
  ] as const) {
    it(`${path.split('/')[0]}: an editor creates and edits stamped; forged stamps fail`, async () => {
      const record = { user_id: 'ed', trip_id: 't1', title: 'new' };
      await assertSucceeds(setDoc(doc(editor(), fresh), stamped(record)));
      await assertSucceeds(updateDoc(doc(editor(), path), stamped({ title: 'edited' })));
      await assertFails(setDoc(doc(editor(), `${fresh}-forged`), { ...record, [STAMP]: forgedFuture() }));
      await assertFails(updateDoc(doc(editor(), path), { title: 'forged', [STAMP]: forgedFuture() }));
      await assertFails(updateDoc(doc(viewer(), path), stamped({ title: 'viewer' })));
    });
  }

  it('documents: the owner writes stamped; a forged stamp fails', async () => {
    await assertSucceeds(setDoc(doc(owner(), 'documents/d2'), stamped({ user_id: 'owner', title: 'Visa' })));
    await assertSucceeds(updateDoc(doc(owner(), 'documents/d1'), stamped({ title: 'Passport 2' })));
    await assertFails(setDoc(doc(owner(), 'documents/d3'), { user_id: 'owner', title: 'x', [STAMP]: forgedPast() }));
    await assertFails(updateDoc(doc(owner(), 'documents/d1'), { title: 'x', [STAMP]: forgedFuture() }));
    // The chunks / subcollection rule no longer matches the parent document itself.
    await assertFails(updateDoc(doc(owner(), 'documents/d1'), stamped({ user_id: 'someone-else' })));
    await assertSucceeds(setDoc(doc(owner(), 'documents/d1/chunks/0'), { index: 0, chunk: 'AA==' }));
    // K10: `chunks` is the only writable subcollection of a vault document.
    await assertFails(setDoc(doc(owner(), 'documents/d1/notes/0'), { text: 'x' }));
    await assertFails(setDoc(doc(owner(), 'documents/d1/chunks/0/extra/1'), { text: 'x' }));
  });
});

// K2: SyncEngine.maxTripsPerBatch. A trip-scoped write costs two rule calls on its trip
// (exists() + get() in canWriteTripRecord) and the ban check two on users/{uid}; a batch may make
// at most 20. Measured on the emulator: 9 trips commit, 10 are rejected, so the client caps at 9.
describe('Sync v2: one batch touching many shared trips', () => {
  const TRIPS = 9; // = SyncEngine.maxTripsPerBatch
  beforeEach(async () => {
    for (let i = 0; i < TRIPS; i++) {
      await seed(`trips/m${i}`, { user_id: 'owner', title: `Trip ${i}`, collaborators: ['ed'] });
    }
  });

  it(`an editor's batch with expenses, checklist items and settlements in ${TRIPS} trips commits`, async () => {
    const fs = editor();
    const batch = writeBatch(fs);
    for (let i = 0; i < TRIPS; i++) {
      batch.set(doc(fs, `expenses/me${i}`), stamped({ user_id: 'ed', trip_id: `m${i}`, amount: i + 1 }));
      batch.set(doc(fs, `checklist_items/mc${i}`), stamped({ user_id: 'ed', trip_id: `m${i}`, title: 'Socks' }));
      batch.set(doc(fs, `settlements/ms${i}`), stamped({ user_id: 'ed', trip_id: `m${i}`, from_uid: 'ed', to_uid: 'owner', amount: 1, currency: 'TRY', is_deleted: 0 }));
    }
    await assertSucceeds(batch.commit());
  });

  it('one record the caller may not write still fails the whole batch (why viewer trips are never queued)', async () => {
    const fs = viewer();
    const batch = writeBatch(fs);
    batch.set(doc(fs, 'expenses/v1'), stamped({ user_id: 'view', trip_id: 't1', amount: 1 }));
    batch.set(doc(fs, 'documents/v2'), stamped({ user_id: 'view', title: 'Visa' }));
    await assertFails(batch.commit());
    await assertSucceeds(setDoc(doc(viewer(), 'documents/v2'), stamped({ user_id: 'view', title: 'Visa' })));
  });
});

describe('Sync v2: stamped "leave trip" (SyncEngine.leaveSharedTrip)', () => {
  const leave = (extra: Record<string, unknown> = {}) =>
    updateDoc(doc(viewer(), 'trips/t1'),
      'collaborators', arrayRemove('view'),
      new FieldPath('memberRoles', 'view'), deleteField(),
      'updated_at', Date.now(),
      'updatedAt', new Date().toISOString(),
      ...Object.entries(extra).flat());

  it('the exact keys the app sends, server stamp included, are allowed', async () => {
    await assertSucceeds(leave({ [STAMP]: serverTimestamp() }));
  });

  it('a forged stamp or any extra field makes the leave fail', async () => {
    await assertFails(leave({ [STAMP]: forgedFuture() }));
    await assertFails(leave({ [STAMP]: serverTimestamp(), title: 'hijack' }));
  });
});

describe('Sync v2: stamped settlements ("mark as paid" / undo)', () => {
  it('a party records a stamped settlement; a forged stamp fails', async () => {
    const s = { user_id: 'ed', userId: 'ed', trip_id: 't1', from_uid: 'ed', to_uid: 'owner', amount: 7, currency: 'TRY', is_deleted: 0 };
    await assertSucceeds(setDoc(doc(editor(), 'settlements/s2'), stamped(s)));
    await assertFails(setDoc(doc(editor(), 'settlements/s3'), { ...s, [STAMP]: forgedFuture() }));
  });

  it('undo (SyncEngine.deleteRemoteSettlement keys) passes with the server stamp only', async () => {
    const undo = { is_deleted: 1, isDeleted: true, updated_at: Date.now() };
    await assertFails(updateDoc(doc(editor(), 'settlements/s1'), { ...undo, [STAMP]: forgedPast() }));
    await assertFails(updateDoc(doc(editor(), 'settlements/s1'), stamped({ ...undo, amount: 1 })));
    await assertFails(updateDoc(doc(viewer(), 'settlements/s1'), stamped(undo)));
    await assertSucceeds(updateDoc(doc(editor(), 'settlements/s1'), stamped(undo)));
  });
});
