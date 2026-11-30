import { call, futureIso, playSub, rejectsWith, resetEmulators } from './helpers';
import assert from 'node:assert/strict';
import { beforeEach, describe, it } from 'node:test';
import { Timestamp } from 'firebase-admin/firestore';
import { db } from '../src/core/app';
import { deps, PlayApi, PlaySubscriptionPurchase } from '../src/core/deps';
import { isProUser } from '../src/core/entitlement';
import { playRtdn, sha256, verifyPurchase } from '../src/billing/purchases';

const USER = { uid: 'buyer', email: 'buyer@example.com', email_verified: true };

class FakePlay implements PlayApi {
  subs = new Map<string, PlaySubscriptionPurchase>();
  acknowledged: string[] = [];
  failNext?: { code: number };
  async getSubscription(_pkg: string, token: string) {
    if (this.failNext) {
      const err = Object.assign(new Error('play'), this.failNext);
      this.failNext = undefined;
      throw err;
    }
    const s = this.subs.get(token);
    if (!s) throw Object.assign(new Error('not found'), { code: 404 });
    return s;
  }
  async acknowledge(_pkg: string, _productId: string, token: string) {
    this.acknowledged.push(token);
  }
}

let play: FakePlay;
const rtdn = (payload: object) => playRtdn.run({
  data: { message: { json: payload } },
} as unknown as Parameters<typeof playRtdn.run>[0]);
const userDoc = async (uid = USER.uid) => (await db().collection('users').doc(uid).get()).data();

describe('verifyPurchase', () => {
  beforeEach(async () => {
    await resetEmulators();
    play = new FakePlay();
    deps.play = () => play;
  });

  it('verifies with Play, acknowledges, binds the token and writes the entitlement', async () => {
    play.subs.set('tok-1', playSub({
      acknowledgementState: 'ACKNOWLEDGEMENT_STATE_PENDING',
      externalAccountIdentifiers: { obfuscatedExternalAccountId: sha256(USER.uid) },
    }));
    const res = await call(verifyPurchase, { productId: 'packbuddy_pro_monthly', purchaseToken: 'tok-1' }, USER);

    assert.equal(res.active, true);
    assert.ok((res.expiresAtMillis as number) > Date.now());
    assert.deepEqual(play.acknowledged, ['tok-1']);
    const mapping = await db().collection('play_purchases').doc(sha256('tok-1')).get();
    assert.equal(mapping.get('uid'), USER.uid);
    const user = await userDoc();
    assert.equal(user?.playSubscription.active, true);
    assert.equal(user?.playSubscription.tokenHash, sha256('tok-1'));
    assert.equal(isProUser(user), true);
  });

  it('rejects unauthenticated calls and malformed input', async () => {
    await rejectsWith(call(verifyPurchase, { productId: 'packbuddy_pro_monthly', purchaseToken: 't' }), 'unauthenticated', 'auth_required');
    await rejectsWith(call(verifyPurchase, { productId: 'other', purchaseToken: 't' }, USER), 'invalid-argument', 'invalid_productId');
    await rejectsWith(call(verifyPurchase, { productId: 'packbuddy_pro_monthly', purchaseToken: 'bad token!' }, USER), 'invalid-argument', 'invalid_purchaseToken');
    await rejectsWith(call(verifyPurchase, ['x'], USER), 'invalid-argument', 'invalid_payload');
  });

  it('refuses a purchase bound to another PackBuddy account', async () => {
    play.subs.set('tok-2', playSub({ externalAccountIdentifiers: { obfuscatedExternalAccountId: sha256('someone-else') } }));
    await rejectsWith(call(verifyPurchase, { productId: 'packbuddy_pro_monthly', purchaseToken: 'tok-2' }, USER),
      'permission-denied', 'purchase_owned_by_other_account');
    assert.equal((await userDoc())?.playSubscription, undefined);
  });

  it('refuses a token already claimed by another account (no sharing one purchase)', async () => {
    play.subs.set('tok-3', playSub());
    await call(verifyPurchase, { productId: 'packbuddy_pro_monthly', purchaseToken: 'tok-3' }, { uid: 'first' });
    await rejectsWith(call(verifyPurchase, { productId: 'packbuddy_pro_monthly', purchaseToken: 'tok-3' }, USER),
      'permission-denied', 'purchase_owned_by_other_account');
  });

  it('maps unknown tokens, product mismatch and Play outages to distinct errors', async () => {
    await rejectsWith(call(verifyPurchase, { productId: 'packbuddy_pro_monthly', purchaseToken: 'nope' }, USER), 'invalid-argument', 'purchase_invalid');
    play.subs.set('tok-a', playSub({ productId: 'packbuddy_pro_annual' }));
    await rejectsWith(call(verifyPurchase, { productId: 'packbuddy_pro_monthly', purchaseToken: 'tok-a' }, USER), 'invalid-argument', 'product_mismatch');
    play.failNext = { code: 503 };
    await rejectsWith(call(verifyPurchase, { productId: 'packbuddy_pro_annual', purchaseToken: 'tok-a' }, USER), 'unavailable', 'play_unavailable');
  });

  it('an expired or pending subscription is stored as inactive', async () => {
    play.subs.set('tok-old', playSub({ subscriptionState: 'SUBSCRIPTION_STATE_EXPIRED', expiryTime: futureIso(-86_400_000) }));
    const res = await call(verifyPurchase, { productId: 'packbuddy_pro_monthly', purchaseToken: 'tok-old' }, USER);
    assert.equal(res.active, false);
    assert.equal(isProUser(await userDoc()), false);
    play.subs.set('tok-pending', playSub({ subscriptionState: 'SUBSCRIPTION_STATE_PENDING' }));
    assert.equal((await call(verifyPurchase, { productId: 'packbuddy_pro_monthly', purchaseToken: 'tok-pending' }, USER)).active, false);
  });
});

describe('playRtdn (Real-time developer notifications)', () => {
  beforeEach(async () => {
    await resetEmulators();
    play = new FakePlay();
    deps.play = () => play;
    play.subs.set('tok-r', playSub());
    await call(verifyPurchase, { productId: 'packbuddy_pro_monthly', purchaseToken: 'tok-r' }, USER);
  });

  const sub = (type: number, token = 'tok-r') => ({
    version: '1.0', packageName: 'com.sleepyhead.packbuddy',
    subscriptionNotification: { version: '1.0', notificationType: type, purchaseToken: token, subscriptionId: 'packbuddy_pro_monthly' },
  });

  it('renewal (2) moves the expiry forward from Play', async () => {
    const renewed = futureIso(60 * 86_400_000);
    play.subs.set('tok-r', playSub({ expiryTime: renewed }));
    await rtdn(sub(2));
    const expires = ((await userDoc())?.playSubscription.expiresAt as Timestamp).toMillis();
    assert.equal(expires, Date.parse(renewed));
  });

  it('cancel (3) keeps Pro until the paid period ends; expiry (13) / on-hold (5) revoke it', async () => {
    play.subs.set('tok-r', playSub({ subscriptionState: 'SUBSCRIPTION_STATE_CANCELED' }));
    await rtdn(sub(3));
    assert.equal(isProUser(await userDoc()), true);

    play.subs.set('tok-r', playSub({ subscriptionState: 'SUBSCRIPTION_STATE_ON_HOLD' }));
    await rtdn(sub(5));
    assert.equal(isProUser(await userDoc()), false);

    play.subs.set('tok-r', playSub({ subscriptionState: 'SUBSCRIPTION_STATE_EXPIRED', expiryTime: futureIso(-1000) }));
    await rtdn(sub(13));
    assert.equal((await userDoc())?.playSubscription.state, 'SUBSCRIPTION_STATE_EXPIRED');
  });

  it('refund / chargeback (voided) revokes Pro and blocks re-verification of that token', async () => {
    await rtdn({ packageName: 'com.sleepyhead.packbuddy', voidedPurchaseNotification: { purchaseToken: 'tok-r', orderId: 'GPA.1', refundType: 1 } });
    const user = await userDoc();
    assert.equal(user?.playSubscription.state, 'VOIDED');
    assert.equal(isProUser(user), false);
    await rejectsWith(call(verifyPurchase, { productId: 'packbuddy_pro_monthly', purchaseToken: 'tok-r' }, USER), 'failed-precondition', 'purchase_voided');
  });

  it('an old token expiring does not revoke the newer live plan (plan switch)', async () => {
    play.subs.set('tok-new', playSub({ productId: 'packbuddy_pro_annual', expiryTime: futureIso(365 * 86_400_000) }));
    await call(verifyPurchase, { productId: 'packbuddy_pro_annual', purchaseToken: 'tok-new' }, USER);
    play.subs.set('tok-r', playSub({ subscriptionState: 'SUBSCRIPTION_STATE_EXPIRED', expiryTime: futureIso(-1000) }));
    await rtdn(sub(13, 'tok-r'));
    const user = await userDoc();
    assert.equal(user?.playSubscription.tokenHash, sha256('tok-new'));
    assert.equal(isProUser(user), true);
  });

  it('ignores foreign packages, test and unlinked notifications; rethrows transient Play errors', async () => {
    await rtdn({ ...sub(13), packageName: 'com.evil.app' });
    await rtdn({ packageName: 'com.sleepyhead.packbuddy', testNotification: { version: '1.0' } });
    await rtdn(sub(2, 'never-verified'));
    assert.equal(isProUser(await userDoc()), true);
    play.failNext = { code: 500 };
    await assert.rejects(Promise.resolve(rtdn(sub(2))));
  });
});
