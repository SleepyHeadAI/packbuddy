import { resetEmulators } from './helpers';
import assert from 'node:assert/strict';
import { beforeEach, describe, it } from 'node:test';
import { Timestamp } from 'firebase-admin/firestore';
import type { BatchResponse, MulticastMessage } from 'firebase-admin/messaging';
import { db } from '../src/core/app';
import { deps } from '../src/core/deps';
import { broadcastPush, isMarketingBroadcast, matchesAudience, userNotificationPush } from '../src/push/notifications';

const sent: MulticastMessage[] = [];
const STALE = 'stale-token';

beforeEach(async () => {
  await resetEmulators();
  sent.length = 0;
  deps.push = () => ({
    async sendEachForMulticast(m: MulticastMessage): Promise<BatchResponse> {
      sent.push(m);
      const responses = m.tokens.map((t) => t === STALE
        ? { success: false, error: { code: 'messaging/registration-token-not-registered' } }
        : { success: true, messageId: `id-${t}` });
      const failureCount = responses.filter((r) => !r.success).length;
      return { responses, successCount: responses.length - failureCount, failureCount } as unknown as BatchResponse;
    },
  });
});

const tokens = () => sent.flatMap((m) => m.tokens).sort();

async function seedUsers() {
  const users = db().collection('users');
  await users.doc('optin').set({ marketingNotificationsOptIn: true, fcmTokens: ['t-optin'], fcmToken: 't-optin' });
  await users.doc('optout').set({ marketingNotificationsOptIn: false, fcmTokens: ['t-optout'] });
  await users.doc('unknown').set({ fcmToken: 't-unknown' });
  await users.doc('pro').set({
    marketingNotificationsOptIn: true,
    fcmTokens: ['t-pro', STALE],
    fcmToken: STALE,
    playSubscription: { active: true, expiresAt: Timestamp.fromMillis(Date.now() + 86_400_000) },
  });
}

async function broadcast(id: string, data: Record<string, unknown>) {
  const ref = db().collection('broadcast_announcements').doc(id);
  await ref.set({ title: 'T', message: 'M', active: true, targetAudience: 'all', ...data });
  await broadcastPush.run({ data: await ref.get(), params: { id } } as unknown as Parameters<typeof broadcastPush.run>[0]);
  return (await ref.get()).get('push');
}

describe('isMarketingBroadcast (ETK/KVKK classification)', () => {
  it('only a plain announcement that does not open the paywall is a service message', () => {
    assert.equal(isMarketingBroadcast({ type: 'announcement', targetAction: 'none' }), false);
    assert.equal(isMarketingBroadcast({ type: 'announcement', targetAction: 'paywall' }), true);
    for (const type of ['discount', 'campaign', 'feature', undefined]) {
      assert.equal(isMarketingBroadcast({ type, targetAction: 'vault' }), true);
    }
  });
});

describe('broadcastPush', () => {
  it('marketing reaches only users with marketingNotificationsOptIn == true', async () => {
    await seedUsers();
    const push = await broadcast('b1', { type: 'discount', targetAction: 'paywall', discountPercent: 30 });
    assert.deepEqual(tokens(), [STALE, 't-optin', 't-pro']);
    assert.equal(push.marketing, true);
    assert.equal(push.recipients, 2);
    const data = sent[0].data!;
    assert.equal(data.id, 'b1');
    assert.equal(data.payload, 'broadcast:paywall:b1');
    assert.equal(data.discountPercent, '30');
    assert.equal(sent[0].notification, undefined, 'data-only, so the app de-duplicates and records it');
  });

  it('a service announcement reaches everyone with a token', async () => {
    await seedUsers();
    await broadcast('b2', { type: 'announcement', targetAction: 'none' });
    assert.deepEqual(tokens(), [STALE, 't-optin', 't-optout', 't-pro', 't-unknown']);
  });

  it('audience filters use server-side Pro; stale tokens are removed', async () => {
    await seedUsers();
    await broadcast('b3', { type: 'campaign', targetAudience: 'free_only' });
    assert.deepEqual(tokens(), ['t-optin']);
    sent.length = 0;
    await broadcast('b4', { type: 'campaign', targetAudience: 'pro_only' });
    assert.deepEqual(tokens(), [STALE, 't-pro']);

    const pro = (await db().collection('users').doc('pro').get()).data()!;
    assert.deepEqual(pro.fcmTokens, ['t-pro']);
    assert.equal(pro.fcmToken, undefined);
  });

  it('inactive broadcasts are not pushed', async () => {
    await seedUsers();
    assert.equal(await broadcast('b5', { type: 'announcement', active: false }), undefined);
    assert.equal(sent.length, 0);
  });
});

describe('O10: extended broadcast audiences (analytics consent only)', () => {
  const DAY = 86_400_000;
  const now = Date.parse('2026-12-11T12:00:00Z');
  const consented = { legalAnalyticsConsent: true, appLanguage: 'de', nextTripAt: '2026-12-20', lastProGateAt: new Date(now - 2 * DAY).toISOString() };

  it('language, upcoming trip and a Pro gate in 7 days; nothing without consent', () => {
    const all = { targetLanguage: 'de', targetUpcomingTrip: true, targetProGate7d: true };
    assert.equal(matchesAudience(all, consented, now), true);
    assert.equal(matchesAudience(all, { ...consented, legalAnalyticsConsent: false }, now), false);
    assert.equal(matchesAudience({ targetLanguage: 'tr' }, consented, now), false);
    assert.equal(matchesAudience({ targetUpcomingTrip: true }, { ...consented, nextTripAt: '2026-12-10' }, now), false);
    assert.equal(matchesAudience({ targetUpcomingTrip: true }, { ...consented, nextTripAt: '2026-12-11' }, now), true);
    assert.equal(matchesAudience({ targetProGate7d: true }, { ...consented, lastProGateAt: new Date(now - 8 * DAY).toISOString() }, now), false);
    assert.equal(matchesAudience({ targetProGate7d: true }, { legalAnalyticsConsent: true }, now), false);
    // Plain plan audiences keep working for everyone.
    assert.equal(matchesAudience({ targetAudience: 'all' }, {}, now), true);
    assert.equal(matchesAudience({ targetAudience: 'pro_only', targetLanguage: '' }, {}, now), false);
  });

  it('the push goes only to consenting users that match', async () => {
    const users = db().collection('users');
    const soon = new Date(Date.now() + 5 * DAY).toISOString().slice(0, 10);
    await users.doc('de').set({ fcmToken: 't-de', legalAnalyticsConsent: true, appLanguage: 'de', nextTripAt: soon });
    await users.doc('deNoConsent').set({ fcmToken: 't-de2', legalAnalyticsConsent: false, appLanguage: 'de', nextTripAt: soon });
    await users.doc('tr').set({ fcmToken: 't-tr', legalAnalyticsConsent: true, appLanguage: 'tr', nextTripAt: soon });
    await users.doc('deNoTrip').set({ fcmToken: 't-de3', legalAnalyticsConsent: true, appLanguage: 'de' });
    const push = await broadcast('x1', { type: 'announcement', targetAction: 'none', targetLanguage: 'de', targetUpcomingTrip: true });
    assert.deepEqual(tokens(), ['t-de']);
    assert.equal(push.recipients, 1);
  });
});

describe('userNotificationPush', () => {
  it('pushes an admin warning to that user only, as an admin_warning payload', async () => {
    await seedUsers();
    const ref = db().collection('users').doc('optout').collection('notifications').doc('n1');
    await ref.set({ title: 'Warning', message: 'Please review', type: 'policy' });
    await userNotificationPush.run({ data: await ref.get(), params: { uid: 'optout', notifId: 'n1' } } as unknown as Parameters<typeof userNotificationPush.run>[0]);
    assert.deepEqual(tokens(), ['t-optout']);
    assert.equal(sent[0].data!.payload, 'admin_warning:n1');
    assert.equal(sent[0].data!.id, 'n1');
  });
});
