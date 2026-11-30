import { rejectsWith, resetEmulators } from './helpers';
import assert from 'node:assert/strict';
import { beforeEach, describe, it } from 'node:test';
import { getAuth } from 'firebase-admin/auth';
import { grantAdmin, listAdmins, revokeAdmin } from '../src/admin/claims';
import { isProUser } from '../src/core/entitlement';
import { enforceRateLimit, requireObject } from '../src/core/guard';
import { Timestamp } from 'firebase-admin/firestore';

describe('admin custom claim tool', () => {
  beforeEach(resetEmulators);

  it('grants admin:true to a verified account and keeps other claims', async () => {
    await getAuth().createUser({ uid: 'a1', email: 'boss@example.com', emailVerified: true });
    await getAuth().setCustomUserClaims('a1', { beta: true });
    const user = await grantAdmin(getAuth(), ' Boss@Example.com ');
    assert.deepEqual(user.customClaims, { beta: true, admin: true });
    assert.deepEqual((await listAdmins(getAuth())).map((u) => u.uid), ['a1']);
  });

  it('refuses unverified e-mails (rules would deny them anyway)', async () => {
    await getAuth().createUser({ uid: 'a2', email: 'new@example.com', emailVerified: false });
    await assert.rejects(grantAdmin(getAuth(), 'new@example.com'), /not verified/);
    assert.equal((await getAuth().getUser('a2')).customClaims?.admin, undefined);
  });

  it('revoke removes only the admin claim', async () => {
    await getAuth().createUser({ uid: 'a3', email: 'old@example.com', emailVerified: true });
    await getAuth().setCustomUserClaims('a3', { admin: true, beta: true });
    assert.deepEqual((await revokeAdmin(getAuth(), 'old@example.com')).customClaims, { beta: true });
    assert.equal((await listAdmins(getAuth())).length, 0);
  });
});

describe('guard + entitlement helpers', () => {
  beforeEach(resetEmulators);

  it('fixed-window rate limit per user and action', async () => {
    await enforceRateLimit('u', 'act', 2, 60);
    await enforceRateLimit('u', 'act', 2, 60);
    await rejectsWith(enforceRateLimit('u', 'act', 2, 60), 'resource-exhausted', 'rate_limited');
    await enforceRateLimit('other', 'act', 2, 60);
    await enforceRateLimit('u', 'other-action', 2, 60);
  });

  it('payloads must be objects', () => {
    assert.deepEqual(requireObject(undefined), {});
    assert.throws(() => requireObject('x'));
    assert.throws(() => requireObject([1]));
  });

  it('server Pro: admin flags (respecting proExpiresAt) or an unexpired verified Play subscription', () => {
    const future = Timestamp.fromMillis(Date.now() + 60_000);
    const past = Timestamp.fromMillis(Date.now() - 60_000);
    assert.equal(isProUser(undefined), false);
    assert.equal(isProUser({ isPremium: true }), true);
    assert.equal(isProUser({ adminGrantedPro: true, proExpiresAt: past }), false);
    assert.equal(isProUser({ playSubscription: { active: true, expiresAt: future } }), true);
    assert.equal(isProUser({ playSubscription: { active: true, expiresAt: past } }), false);
    assert.equal(isProUser({ playSubscription: { active: false, expiresAt: future } }), false);
  });
});
