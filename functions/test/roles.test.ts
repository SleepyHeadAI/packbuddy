// Phase 4: shared-trip roles (owner / editor / viewer) and settle-up records in firestore.rules.
import { PROJECT_ID } from './helpers';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  arrayRemove,
  arrayUnion,
  deleteDoc,
  deleteField,
  doc,
  FieldPath,
  getDoc,
  setDoc,
  updateDoc,
} from 'firebase/firestore';

const ROOT = resolve(__dirname, '..', '..', '..');
let env: RulesTestEnvironment;

const MAIL = 'mail@example.com';
const db = (uid: string, token?: Record<string, unknown>) => env.authenticatedContext(uid, token).firestore();
const owner = () => db('owner');
const editor = () => db('ed');
const viewer = () => db('view');
const stranger = () => db('stranger');
const mailViewer = () => db('mv', { email: MAIL, email_verified: true });

async function seed(path: string, data: object) {
  await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), path), data));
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
  await seed('trips/t1', {
    user_id: 'owner',
    title: 'Roma',
    collaborators: ['ed', 'ed2', 'view', MAIL],
    memberRoles: { view: 'viewer', [MAIL]: 'viewer' },
  });
  await seed('trips/legacy', { user_id: 'owner', title: 'Pre-roles', collaborators: ['ed'] });
  await seed('trips/other', { user_id: 'stranger', title: 'Not yours', collaborators: [] });
  await seed('expenses/e-owner', { user_id: 'owner', trip_id: 't1', amount: 10 });
  await seed('expenses/e-ed', { user_id: 'ed', trip_id: 't1', amount: 5 });
  await seed('expenses/e-view', { user_id: 'view', trip_id: 't1', amount: 7 }); // added while still an editor
  await seed('checklist_items/c1', { user_id: 'owner', trip_id: 't1', is_packed: 0 });
  await seed('itinerary_items/i1', { user_id: 'owner', trip_id: 't1', title: 'Kolezyum' });
  await seed('settlements/s1', { user_id: 'ed', trip_id: 't1', from_uid: 'ed', to_uid: 'owner', amount: 5, currency: 'TRY', is_deleted: 0 });
});

describe('roles: reading a shared trip', () => {
  it('owner, editor and viewers (uid or verified e-mail) read; strangers and unverified e-mails do not', async () => {
    for (const reader of [owner(), editor(), viewer(), mailViewer()]) {
      await assertSucceeds(getDoc(doc(reader, 'trips/t1')));
      await assertSucceeds(getDoc(doc(reader, 'expenses/e-owner')));
      await assertSucceeds(getDoc(doc(reader, 'settlements/s1')));
    }
    await assertFails(getDoc(doc(stranger(), 'trips/t1')));
    await assertFails(getDoc(doc(stranger(), 'expenses/e-owner')));
    await assertFails(getDoc(doc(stranger(), 'settlements/s1')));
    await assertFails(getDoc(doc(db('mv', { email: MAIL, email_verified: false }), 'trips/t1')));
  });
});

describe('roles: the trip document', () => {
  it('owner changes details, members and roles', async () => {
    await assertSucceeds(updateDoc(doc(owner(), 'trips/t1'), { title: 'Roma 2026' }));
    await assertSucceeds(updateDoc(doc(owner(), 'trips/t1'), { 'memberRoles.ed': 'viewer' }));
    await assertSucceeds(updateDoc(doc(owner(), 'trips/t1'), { collaborators: arrayUnion('new-friend') }));
  });

  it('editor edits details but never members or roles', async () => {
    await assertSucceeds(updateDoc(doc(editor(), 'trips/t1'), { title: 'Roma by ed' }));
    await assertFails(updateDoc(doc(editor(), 'trips/t1'), { 'memberRoles.ed2': 'viewer' }));
    await assertFails(updateDoc(doc(editor(), 'trips/t1'), { 'memberRoles.ed': 'editor' }));
    await assertFails(updateDoc(doc(editor(), 'trips/t1'), { collaborators: arrayUnion('stranger') }));
  });

  it('a collaborator without a role entry is an editor (pre-roles trips keep working)', async () => {
    await assertSucceeds(updateDoc(doc(editor(), 'trips/legacy'), { title: 'still editable' }));
  });

  it('viewer and stranger cannot change anything', async () => {
    await assertFails(updateDoc(doc(viewer(), 'trips/t1'), { title: 'nope' }));
    await assertFails(updateDoc(doc(mailViewer(), 'trips/t1'), { title: 'nope' }));
    await assertFails(updateDoc(doc(viewer(), 'trips/t1'), { 'memberRoles.view': 'editor' }));
    await assertFails(updateDoc(doc(stranger(), 'trips/t1'), { title: 'nope' }));
  });

  it('only the owner deletes the trip', async () => {
    await assertFails(deleteDoc(doc(editor(), 'trips/t1')));
    await assertFails(deleteDoc(doc(viewer(), 'trips/t1')));
    await assertFails(deleteDoc(doc(stranger(), 'trips/t1')));
    await assertSucceeds(deleteDoc(doc(owner(), 'trips/t1')));
  });
});

describe('roles: leaving a trip (isSelfLeave)', () => {
  it('a viewer leaves and may drop their own role entry in the same write', async () => {
    await assertSucceeds(updateDoc(doc(viewer(), 'trips/t1'),
      'collaborators', arrayRemove('view'), new FieldPath('memberRoles', 'view'), deleteField()));
  });

  it('an e-mail viewer leaves by e-mail, role key included', async () => {
    await assertSucceeds(updateDoc(doc(mailViewer(), 'trips/t1'),
      'collaborators', arrayRemove(MAIL), new FieldPath('memberRoles', MAIL), deleteField()));
  });

  it('leaving cannot touch anybody else', async () => {
    await assertFails(updateDoc(doc(viewer(), 'trips/t1'),
      'collaborators', arrayRemove('view'), new FieldPath('memberRoles', MAIL), deleteField()));
    await assertFails(updateDoc(doc(viewer(), 'trips/t1'),
      'collaborators', arrayRemove('view'), new FieldPath('memberRoles', 'ed'), 'viewer'));
    await assertFails(updateDoc(doc(editor(), 'trips/t1'), { collaborators: arrayRemove('ed2') }));
  });
});

describe('roles: trip content (expenses, packing, itinerary)', () => {
  it('owner and editor add, edit and delete anything; editors may delete other people\'s records', async () => {
    await assertSucceeds(setDoc(doc(editor(), 'expenses/new-ed'), { user_id: 'ed', trip_id: 't1', amount: 3 }));
    await assertSucceeds(updateDoc(doc(editor(), 'expenses/e-owner'), { amount: 11 }));
    await assertSucceeds(updateDoc(doc(editor(), 'checklist_items/c1'), { is_packed: 1 }));
    await assertSucceeds(updateDoc(doc(editor(), 'itinerary_items/i1'), { title: 'Forum' }));
    await assertSucceeds(deleteDoc(doc(editor(), 'expenses/e-owner')));
    await assertSucceeds(deleteDoc(doc(owner(), 'expenses/e-ed')));
  });

  it('a viewer cannot add, edit or delete — not even records they added before', async () => {
    await assertFails(setDoc(doc(viewer(), 'expenses/new-view'), { user_id: 'view', trip_id: 't1', amount: 3 }));
    await assertFails(setDoc(doc(mailViewer(), 'expenses/new-mv'), { user_id: 'mv', trip_id: 't1', amount: 3 }));
    await assertFails(updateDoc(doc(viewer(), 'expenses/e-view'), { amount: 70 }));
    await assertFails(deleteDoc(doc(viewer(), 'expenses/e-view')));
    await assertFails(updateDoc(doc(viewer(), 'expenses/e-owner'), { amount: 0 }));
    await assertFails(updateDoc(doc(viewer(), 'checklist_items/c1'), { is_packed: 1 }));
    await assertFails(deleteDoc(doc(viewer(), 'itinerary_items/i1')));
    await assertFails(setDoc(doc(viewer(), 'checklist_items/new'), { user_id: 'view', trip_id: 't1' }));
  });

  it('strangers cannot write into the trip; personal and not-yet-synced records stay their own', async () => {
    await assertFails(setDoc(doc(stranger(), 'expenses/x'), { user_id: 'stranger', trip_id: 't1', amount: 1 }));
    await assertFails(updateDoc(doc(stranger(), 'expenses/e-owner'), { amount: 1 }));
    await assertSucceeds(setDoc(doc(viewer(), 'expenses/personal'), { user_id: 'view', amount: 1 }));
    await assertSucceeds(setDoc(doc(viewer(), 'expenses/offline'), { user_id: 'view', trip_id: 'not-synced-yet', amount: 1 }));
    await assertSucceeds(updateDoc(doc(viewer(), 'expenses/personal'), { amount: 2 }));
  });

  it('a record cannot be moved into a trip the caller does not belong to', async () => {
    await assertFails(updateDoc(doc(editor(), 'expenses/e-ed'), { trip_id: 'other' }));
  });
});

describe('settlements ("mark as paid")', () => {
  const settle = (from: string, to: string, by: string, amount = 5) =>
    ({ user_id: by, trip_id: 't1', from_uid: from, to_uid: to, amount, currency: 'TRY', is_deleted: 0 });

  it('a party (editor) or the owner records one', async () => {
    await assertSucceeds(setDoc(doc(editor(), 'settlements/a'), settle('ed', 'owner', 'ed')));
    await assertSucceeds(setDoc(doc(editor(), 'settlements/b'), settle('owner', 'ed', 'ed')));
    await assertSucceeds(setDoc(doc(owner(), 'settlements/c'), settle('ed2', 'view', 'owner')));
  });

  it('non-parties, viewers, strangers and malformed records are rejected', async () => {
    await assertFails(setDoc(doc(editor(), 'settlements/d'), settle('ed2', 'owner', 'ed')));
    await assertFails(setDoc(doc(viewer(), 'settlements/e'), settle('view', 'owner', 'view')));
    await assertFails(setDoc(doc(mailViewer(), 'settlements/f'), settle(MAIL, 'owner', 'mv')));
    await assertFails(setDoc(doc(stranger(), 'settlements/g'), settle('stranger', 'owner', 'stranger')));
    await assertFails(setDoc(doc(editor(), 'settlements/h'), settle('ed', 'owner', 'ed', 0)));
    await assertFails(setDoc(doc(editor(), 'settlements/i'), settle('ed', 'ed', 'ed')));
    await assertFails(setDoc(doc(editor(), 'settlements/j'), settle('ed', 'owner', 'owner'))); // forged recorder
    await assertFails(setDoc(doc(editor(), 'settlements/k'), { ...settle('ed', 'owner', 'ed'), trip_id: 'other' }));
  });

  it('undo flips only the soft-delete flag, by a party or the owner', async () => {
    await assertSucceeds(setDoc(doc(editor(), 'settlements/s1'), { is_deleted: 1, isDeleted: true, updated_at: 1 }, { merge: true }));
    await assertFails(updateDoc(doc(editor(), 'settlements/s1'), { amount: 500 }));
    await assertFails(updateDoc(doc(editor(), 'settlements/s1'), { to_uid: 'ed2' }));
    await assertFails(updateDoc(doc(db('ed2'), 'settlements/s1'), { is_deleted: 0 })); // not a party
    await assertFails(updateDoc(doc(viewer(), 'settlements/s1'), { is_deleted: 0 }));
    await assertSucceeds(updateDoc(doc(owner(), 'settlements/s1'), { is_deleted: 0 }));
  });

  it('delete: a party or the owner; never a viewer or a stranger', async () => {
    await assertFails(deleteDoc(doc(viewer(), 'settlements/s1')));
    await assertFails(deleteDoc(doc(stranger(), 'settlements/s1')));
    await assertFails(deleteDoc(doc(db('ed2'), 'settlements/s1')));
    await assertSucceeds(deleteDoc(doc(editor(), 'settlements/s1')));
    await assertSucceeds(deleteDoc(doc(editor(), 'settlements/already-gone'))); // sync retry is harmless
  });

  it('a demoted party (now viewer) can no longer record or undo', async () => {
    await seed('trips/t1', { user_id: 'owner', collaborators: ['ed'], memberRoles: { ed: 'viewer' } });
    await assertFails(setDoc(doc(editor(), 'settlements/z'), settle('ed', 'owner', 'ed')));
    await assertFails(updateDoc(doc(editor(), 'settlements/s1'), { is_deleted: 1 }));
  });
});

describe('O6: packing item assignee must be a member of the trip', () => {
  it('owner uid and collaborator entries (uid or e-mail) are accepted, strangers are not', async () => {
    await assertSucceeds(updateDoc(doc(editor(), 'checklist_items/c1'), { assigned_to_uid: 'ed2', assignedToUid: 'ed2' }));
    await assertSucceeds(updateDoc(doc(editor(), 'checklist_items/c1'), { assigned_to_uid: 'owner', assignedToUid: 'owner' }));
    await assertSucceeds(updateDoc(doc(owner(), 'checklist_items/c1'), { assigned_to_uid: MAIL, assignedToUid: MAIL }));
    await assertSucceeds(updateDoc(doc(owner(), 'checklist_items/c1'), { assigned_to_uid: null, assignedToUid: null }));
    await assertFails(updateDoc(doc(editor(), 'checklist_items/c1'), { assigned_to_uid: 'stranger' }));
    await assertFails(updateDoc(doc(editor(), 'checklist_items/c1'), { assignedToUid: 'stranger' }));
    await assertFails(setDoc(doc(editor(), 'checklist_items/new'), { user_id: 'ed', trip_id: 't1', assigned_to_uid: 'stranger' }));
    await assertSucceeds(setDoc(doc(editor(), 'checklist_items/new'), { user_id: 'ed', trip_id: 't1', assigned_to_uid: 'view' }));
    await assertFails(updateDoc(doc(viewer(), 'checklist_items/c1'), { assigned_to_uid: 'view' }));
  });

  it('an item assigned to a member who left stays editable; personal items name only their owner', async () => {
    await seed('checklist_items/c2', { user_id: 'owner', trip_id: 't1', is_packed: 0, assigned_to_uid: 'gone' });
    await assertSucceeds(updateDoc(doc(editor(), 'checklist_items/c2'), { is_packed: 1 }));
    await assertFails(updateDoc(doc(editor(), 'checklist_items/c2'), { assigned_to_uid: 'gone2' }));
    await assertSucceeds(setDoc(doc(editor(), 'checklist_items/p1'), { user_id: 'ed', trip_id: '', assigned_to_uid: 'ed' }));
    await assertFails(setDoc(doc(editor(), 'checklist_items/p2'), { user_id: 'ed', trip_id: '', assigned_to_uid: 'owner' }));
  });
});
