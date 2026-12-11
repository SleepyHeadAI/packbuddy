import { call, GOOGLE_SIGN_IN, rejectsWith, resetEmulators, TestAuth } from './helpers';
import assert from 'node:assert/strict';
import { beforeEach, describe, it } from 'node:test';
import { getAuth } from 'firebase-admin/auth';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import type { RemoteConfigTemplate } from 'firebase-admin/remote-config';
import { entitlementFrom } from '../src/billing/purchases';
import { db } from '../src/core/app';
import { deps, EmailMessage } from '../src/core/deps';
import { adminNoticeEmail, ADMIN_EMAIL_LANGUAGES, inactivityWarningEmail } from '../src/admin/emails';
import {
  adminPaywallFunnel, Analytics, analyticsCache, breakdownQuery, bucketKey, buildSeries, eventsQuery, funnelDeps, geoCitiesQuery, geoCountriesQuery, geoTotalsQuery,
  isConfigured, parseActivity, parseDurations, parseFunnel, parseGeo, pct1, PERIODS, periodsQuery, recentQuery, seriesQuery, timeline,
} from '../src/admin/funnel';
import { adminGetRemoteConfig, adminPublishRemoteConfig, rcValueError } from '../src/admin/remoteConfig';
import { backfillBanClaims, clearExpiredBans, computeAdminStats, estimateRevenue, runStatsRollup, syncReadsOn } from '../src/admin/stats';
import { INDEX, projectRows, Row } from '../src/admin/statsIndex';
import { adminPurgeUser, adminSendUserNotice, adminSetUserBan, inactivityExempt, migrateRestrictionClaims, runInactivityScan } from '../src/admin/users';

const DAY = 86_400_000;
const ADMIN: TestAuth = { uid: 'boss', email: 'boss@example.com', email_verified: true, ...GOOGLE_SIGN_IN };
const adminCall = (fn: Parameters<typeof call>[0], data: unknown) =>
  call(fn, data, { ...ADMIN, admin: true } as TestAuth);
const iso = (msAgo: number) => new Date(Date.now() - msAgo).toISOString();

const mails: EmailMessage[] = [];
let template: RemoteConfigTemplate;
let published: RemoteConfigTemplate[];

function rcTemplate(): RemoteConfigTemplate {
  return {
    etag: 'etag-1',
    conditions: [],
    parameterGroups: {},
    version: { versionNumber: '7' },
    parameters: {
      update_min_build: { defaultValue: { value: '20' }, valueType: 'NUMBER' },
      update_recommended_build: { defaultValue: { value: '30' }, valueType: 'NUMBER' },
      free_max_trips: { defaultValue: { value: '2' }, valueType: 'NUMBER', description: 'Free trips' },
      new_paywall_enabled: { defaultValue: { value: 'false' }, valueType: 'BOOLEAN' },
    },
  } as unknown as RemoteConfigTemplate;
}

beforeEach(async () => {
  await resetEmulators();
  mails.length = 0;
  published = [];
  template = rcTemplate();
  deps.email = () => ({ async send(m) { mails.push(m); } });
  deps.remoteConfig = () => ({
    async getTemplate() { return structuredClone(template); },
    async publishTemplate(t) {
      if (t.etag !== template.etag) throw new Error('etag mismatch');
      template = { ...structuredClone(t), etag: `etag-${published.length + 2}`, version: { versionNumber: '8' } } as RemoteConfigTemplate;
      published.push(t);
      return template;
    },
  });
});

const auditLogs = async () => (await db().collection('admin_audit_logs').get()).docs.map((d) => d.data());

describe('admin callables require the admin claim on a verified e-mail', () => {
  it('rejects anonymous, plain users and unverified admins', async () => {
    await rejectsWith(call(adminGetRemoteConfig, {}), 'unauthenticated');
    await rejectsWith(call(adminGetRemoteConfig, {}, { uid: 'u1', email_verified: true }), 'permission-denied', 'admin_required');
    await rejectsWith(call(adminGetRemoteConfig, {}, { ...ADMIN, email_verified: false, admin: true } as TestAuth),
      'permission-denied', 'admin_required');
  });
});

describe('adminSendUserNotice', () => {
  it('writes the in-app notice, queues a localized e-mail and an audit entry', async () => {
    await db().collection('users').doc('u1').set({ email: 'u1@example.com', displayName: 'Ayşe', appLanguage: 'tr' });
    const res = await adminCall(adminSendUserNotice, { uid: 'u1', title: 'Uyarı', message: 'Kural <b>ihlali</b>', warningType: 'policy', email: true });
    assert.deepEqual(res, { inApp: true, emailQueued: true });

    const notifs = await db().collection('users/u1/notifications').get();
    assert.equal(notifs.size, 1);
    assert.equal(notifs.docs[0].get('type'), 'policy');
    const user = (await db().collection('users').doc('u1').get()).data()!;
    assert.equal(user.latestAdminWarning.id, notifs.docs[0].id);
    assert.equal(mails.length, 1);
    assert.equal(mails[0].subject, '⚠️ PackBuddy Bildirimi: Uyarı');
    assert.match(mails[0].html, /Kural &lt;b&gt;ihlali&lt;\/b&gt;/);
    const [log] = await auditLogs();
    assert.equal(log.action, 'send_warning');
    assert.equal(log.adminEmail, ADMIN.email);
    assert.ok(log.createdAt instanceof Timestamp);
  });

  it('needs a channel and an existing user', async () => {
    await rejectsWith(adminCall(adminSendUserNotice, { uid: 'u1', title: 't', message: 'm', warningType: 'x', inApp: false }),
      'invalid-argument', 'no_channel');
    await rejectsWith(adminCall(adminSendUserNotice, { uid: 'ghost', title: 't', message: 'm', warningType: 'x' }),
      'not-found', 'user_not_found');
  });
});

describe('adminPurgeUser', () => {
  it('purges data, storage, the Auth user, archives anonymously and audits', async () => {
    await getAuth().createUser({ uid: 'victim', email: 'v@example.com' });
    await db().collection('users').doc('victim').set({ email: 'v@example.com', appLanguage: 'de', appPlatform: 'android' });
    await db().collection('trips').doc('t1').set({ user_id: 'victim', countryCode: 'FR' });
    await rejectsWith(adminCall(adminPurgeUser, { uid: 'victim', confirm: 'nope', reason: 'r' }), 'invalid-argument', 'confirmation_mismatch');

    await adminCall(adminPurgeUser, { uid: 'victim', confirm: 'victim', reason: 'support ticket #12' });
    assert.equal((await db().collection('users').doc('victim').get()).exists, false);
    assert.equal((await db().collection('trips').doc('t1').get()).exists, false);
    await assert.rejects(getAuth().getUser('victim'));
    const archive = (await db().collection('deleted_accounts_archive').get()).docs[0].data();
    assert.equal(archive.tripCount, 1);
    assert.equal(archive.platform, 'android');
    assert.equal((await auditLogs())[0].action, 'purge_user');
  });

  it('never purges another admin or the caller', async () => {
    await getAuth().createUser({ uid: 'other-admin', email: 'oa@example.com' });
    await getAuth().setCustomUserClaims('other-admin', { admin: true });
    await rejectsWith(adminCall(adminPurgeUser, { uid: 'other-admin', confirm: 'other-admin', reason: 'r' }),
      'failed-precondition', 'target_is_admin');
    await rejectsWith(adminCall(adminPurgeUser, { uid: 'boss', confirm: 'boss', reason: 'r' }), 'failed-precondition', 'cannot_purge_self');
  });
});

describe('inactivity scan', () => {
  it('warns at 150+ days weekly, purges at 180+ days, leaves active users alone', async () => {
    const users = db().collection('users');
    await users.doc('active').set({ email: 'a@example.com', lastActiveAt: iso(10 * DAY) });
    await users.doc('warn').set({ email: 'w@example.com', appLanguage: 'tr', lastActiveAt: iso(160 * DAY) });
    await users.doc('warned').set({ email: 'x@example.com', lastActiveAt: iso(165 * DAY), lastInactivityWarningAt: iso(2 * DAY) });
    await users.doc('gone').set({ email: 'g@example.com', lastActiveAt: iso(200 * DAY) });

    const result = await runInactivityScan('system');
    assert.deepEqual(result, { scanned: 3, warningsSent: 1, purged: 1, failures: 0 });
    assert.equal((await users.doc('warn').get()).get('inactivityWarningCount'), 1);
    assert.equal((await users.doc('gone').get()).exists, false);
    assert.deepEqual(mails.map((m) => m.type).sort(), ['inactivity_purged_6_months', 'inactivity_warning_5th_month']);
    assert.match(mails.find((m) => m.uid === 'warn')!.subject, /20 Gün İçinde Silinecek \(Uyarı #1\)/);
    assert.equal((await db().collection('admin_jobs').doc('inactivity_scan').get()).get('purged'), 1);
  });

  it('never warns or purges anyone who ever had Pro, nor banned accounts', async () => {
    const users = db().collection('users');
    const future = Timestamp.fromMillis(Date.now() + 30 * DAY);
    const exempt: Record<string, object> = {
      playActive: { playSubscription: { active: true, expiresAt: future } },
      playPast: { playSubscription: { active: false, state: 'SUBSCRIPTION_STATE_EXPIRED', expiresAt: Timestamp.fromMillis(Date.now() - 90 * DAY) } },
      adminUnlimited: { adminGrantedPro: true, proExpiresAt: null },
      adminExpired: { adminGrantedPro: true, isPremium: true, proExpiresAt: Timestamp.fromMillis(Date.now() - DAY) },
      banPermanent: { banStatus: 'permanent' },
      banLegacy: { banStatus: 'banned' },
      banTemporary: { banStatus: 'temporary', banExpiresAt: new Date(Date.now() + 30 * DAY).toISOString() },
    };
    for (const [uid, extra] of Object.entries(exempt)) {
      await users.doc(uid).set({ email: `${uid}@example.com`, lastActiveAt: iso(400 * DAY), ...extra });
    }
    await users.doc('plain').set({ email: 'plain@example.com', lastActiveAt: iso(400 * DAY), banStatus: 'temporary', banExpiresAt: iso(DAY) });

    const result = await runInactivityScan('system');
    assert.deepEqual(result, { scanned: 8, warningsSent: 0, purged: 1, failures: 0 });
    for (const uid of Object.keys(exempt)) assert.equal((await users.doc(uid).get()).exists, true, uid);
    assert.equal((await users.doc('plain').get()).exists, false, 'an expired temporary ban does not protect');
    assert.deepEqual(mails.map((m) => m.uid), ['plain']);
    assert.equal(inactivityExempt({}), false);
  });
});

describe('stats rollup', () => {
  it('summarizes users, trips and expenses; location data only with analytics consent', async () => {
    const users = db().collection('users');
    await users.doc('c').set({
      createdAt: iso(2 * DAY), lastActiveAt: iso(1000), appPlatform: 'android', appVersion: '1.4.0', appBuild: 15,
      legalAnalyticsConsent: true, liveCity: 'Izmir', liveCountryCode: 'tr', appLanguage: 'tr',
      playSubscription: { active: true, expiresAt: Timestamp.fromMillis(Date.now() + DAY), productId: 'packbuddy_pro_annual', state: 'SUBSCRIPTION_STATE_ACTIVE', autoRenewing: true, inTrial: true },
    });
    await users.doc('n').set({ createdAt: iso(40 * DAY), lastActiveAt: iso(20 * DAY), appPlatform: 'ios', appBuild: 25, legalAnalyticsConsent: false, liveCity: 'Hidden' });
    await db().collection('trips').doc('t1').set({ user_id: 'c', countryCode: 'jp', destination: 'Tokyo, Japan', isShared: true });
    await db().collection('trips').doc('t2').set({ user_id: 'n', countryCode: 'it', destination: 'Rome' });
    await db().collection('trips').doc('t3').set({ user_id: 'c', is_deleted: 1 });
    await db().collection('expenses').doc('e1').set({ currency: 'eur' });

    const prevDay = new Date(Date.now() - 3 * DAY).toISOString().slice(0, 10);
    const stats = await computeAdminStats(Date.now(), { [prevDay]: { dau: 9 } });
    assert.deepEqual(stats.totals, { users: 2, trips: 2, sharedTrips: 1, expenses: 1 });
    assert.equal(stats.rates.dau, 1);
    assert.equal(stats.rates.mau, 2);
    assert.equal(stats.rates.belowMinBuild, 1); // build 15 < update_min_build 20
    assert.equal(stats.rates.belowRecommendedBuild, 2);
    assert.equal(stats.rates.inTrial, 1);
    assert.deepEqual(stats.dist.platform, { android: 1, ios: 1 });
    assert.deepEqual(stats.dist.liveCity, { Izmir: 1 });
    assert.deepEqual(stats.dist.destinationCountry, { JP: 1 });
    assert.deepEqual(stats.dist.destinationCity, { Tokyo: 1 });
    assert.deepEqual(stats.dist.plan, { annual: 1, free: 1 });
    assert.equal(stats.daily[prevDay].dau, 9);
    const today = new Date().toISOString().slice(0, 10);
    assert.equal(stats.daily[today].dau, 1);

    await runStatsRollup('system');
    const latest = (await db().collection('admin_stats').doc('latest').get()).data()!;
    assert.equal(latest.trigger, 'schedule');
    assert.ok(latest.generatedAt instanceof Timestamp);
  });

  it('O10: estimated revenue and Firestore reads per active user', async () => {
    const users = db().collection('users');
    const now = Date.now();
    const live = Timestamp.fromMillis(now + DAY);
    const yesterday = new Date(now - DAY).toISOString().slice(0, 10);
    const today = new Date(now).toISOString().slice(0, 10);
    await users.doc('m').set({ playSubscription: { active: true, expiresAt: live, productId: 'packbuddy_pro_monthly' }, syncReads: { day: yesterday, docs: 120 } });
    await users.doc('a').set({ playSubscription: { active: true, expiresAt: live, productId: 'packbuddy_pro_annual' }, syncReads: { day: today, docs: 5, prevDay: yesterday, prevDocs: 80 } });
    await users.doc('trial').set({ playSubscription: { active: true, expiresAt: live, productId: 'packbuddy_pro_annual', inTrial: true } });
    await users.doc('refund').set({ playSubscription: { active: false, state: 'VOIDED', expiresAt: Timestamp.fromMillis(now - 2 * DAY), productId: 'packbuddy_pro_monthly' } });
    await users.doc('oldRefund').set({ playSubscription: { active: false, state: 'VOIDED', expiresAt: Timestamp.fromMillis(now - 40 * DAY), productId: 'packbuddy_pro_annual' } });

    const stats = await computeAdminStats(now);
    // MRR = 0.99 + 4.99 / 12 (the trial pays nothing yet); refunds30 = one monthly price.
    assert.deepEqual(stats.revenue, {
      currency: 'USD', mrr: 1.41, arr: 16.87, refunds30: 0.99, net30: 0.35, payingMonthly: 1, payingAnnual: 1,
    });
    assert.equal(stats.rates.syncReadUsers, 2);
    assert.equal(stats.rates.docsReadPerActiveUser, 100);
    assert.equal(syncReadsOn({ day: today, docs: 3 }, yesterday), null);
    assert.equal(syncReadsOn({ day: yesterday, docs: -1 }, yesterday), null);
    assert.equal(estimateRevenue({}).mrr, 0);
  });

  it('U6-A: content stats read only documents changed since lastRollupAt; hard deletes rebuild', async () => {
    const expenses = db().collection('expenses');
    const old = Timestamp.fromMillis(Date.now() - DAY);
    for (let i = 0; i < 5; i++) await expenses.doc(`e${i}`).set({ currency: 'eur', server_updated_at: old });
    const spec = { fields: ['currency', 'is_deleted'], toRow: (d: FirebaseFirestore.DocumentData): Row => [d.is_deleted === 1 ? 1 : 0, String(d.currency)] };

    const first = await projectRows('expenses', spec, false);
    assert.equal(first.mode, 'full'); // no projection yet
    assert.equal(first.rows.length, 5);
    assert.equal(first.reads, 6); // state + 5 documents

    await expenses.doc('e0').set({ currency: 'usd', server_updated_at: FieldValue.serverTimestamp() });
    await expenses.doc('e5').set({ currency: 'try', server_updated_at: FieldValue.serverTimestamp() });
    const delta = await projectRows('expenses', spec, false);
    assert.equal(delta.mode, 'delta');
    assert.equal(delta.reads, 5); // state + count() + 1 shard + the 2 changed documents
    assert.deepEqual(delta.rows.map((r) => r[1]).sort(), ['eur', 'eur', 'eur', 'eur', 'try', 'usd']);

    await expenses.doc('e1').delete(); // invisible to a delta query: count() catches it
    const afterDelete = await projectRows('expenses', spec, false);
    assert.equal(afterDelete.mode, 'full');
    assert.equal(afterDelete.rows.length, 5);
    assert.equal((await projectRows('expenses', spec, true)).mode, 'full'); // manual run
  });

  it('U6-A: a withdrawn analytics consent scrubs stored destinations on the next delta night', async () => {
    await db().collection('users').doc('c').set({ legalAnalyticsConsent: true });
    await db().collection('trips').doc('t1').set({ user_id: 'c', countryCode: 'jp', destination: 'Tokyo, Japan' });
    const first = await computeAdminStats();
    assert.equal(first.rollup.trips, 'full');
    assert.deepEqual(first.dist.destinationCountry, { JP: 1 });

    await db().collection('users').doc('c').set({ legalAnalyticsConsent: false });
    const second = await computeAdminStats();
    assert.equal(second.rollup.trips, 'delta');
    assert.equal(second.totals.trips, 1);
    assert.equal(second.dist.destinationCountry, undefined);
    const shard = (await db().collection(INDEX).doc('trips-0').get()).get('rows') as Record<string, Row>;
    assert.deepEqual(shard.t1.slice(6), ['', '']);
  });

  it('lifts only expired temporary bans', async () => {
    const users = db().collection('users');
    const now = Date.now();
    await users.doc('expired').set({ banStatus: 'temporary', banExpiresAt: new Date(now - DAY).toISOString(), banReason: 'spam' });
    await users.doc('expiredTs').set({ banStatus: 'temporary', banExpiresAt: Timestamp.fromMillis(now - 1000) });
    await users.doc('active').set({ banStatus: 'temporary', banExpiresAt: new Date(now + DAY).toISOString() });
    await users.doc('noExpiry').set({ banStatus: 'temporary' });
    await users.doc('perm').set({ banStatus: 'permanent', banExpiresAt: new Date(now - DAY).toISOString() });

    assert.equal(await clearExpiredBans(now), 2);
    const status = async (id: string) => (await users.doc(id).get()).data()!;
    assert.deepEqual(await status('expired'), { banStatus: 'none', banExpiresAt: null, banReason: null, updatedAt: new Date(now).toISOString() });
    assert.equal((await status('expiredTs')).banStatus, 'none');
    assert.equal((await status('active')).banStatus, 'temporary');
    assert.equal((await status('noExpiry')).banStatus, 'temporary');
    assert.equal((await status('perm')).banStatus, 'permanent');
  });

  it('clears the banned claim of an expired ban and backfills it for older bans', async () => {
    const now = Date.now();
    await getAuth().createUser({ uid: 'old', email: 'old@example.com' });
    await getAuth().setCustomUserClaims('old', { banned: true, beta: true });
    await db().doc('users/old').set({ banStatus: 'temporary', banExpiresAt: new Date(now - DAY).toISOString() });
    await getAuth().createUser({ uid: 'legacy', email: 'legacy@example.com' });
    await db().doc('users/legacy').set({ banStatus: 'permanent' });

    assert.equal(await clearExpiredBans(now), 1);
    assert.deepEqual((await getAuth().getUser('old')).customClaims, { beta: true });
    assert.equal(await backfillBanClaims(now), 1);
    assert.equal((await getAuth().getUser('legacy')).customClaims?.banned, true);
    assert.equal(await backfillBanClaims(now), 0); // idempotent
  });

  it('moves profile restrictions from older panels into the claim and off the profile', async () => {
    await getAuth().createUser({ uid: 'r1', email: 'r1@example.com' });
    await getAuth().setCustomUserClaims('r1', { beta: true });
    await db().doc('users/r1').set({ restrictedFeatures: ['vault_upload', 'bad key'], displayName: 'R' });

    assert.equal(await migrateRestrictionClaims(), 1);
    assert.deepEqual((await getAuth().getUser('r1')).customClaims, { beta: true, restrictedFeatures: ['vault_upload'] });
    const profile = (await db().doc('users/r1').get()).data()!;
    assert.equal(profile.restrictedFeatures, undefined);
    assert.equal(profile.displayName, 'R');
    assert.deepEqual((await db().doc('user_moderation/r1').get()).get('restrictedFeatures'), ['vault_upload']);
    assert.equal(await migrateRestrictionClaims(), 0); // idempotent
  });
});

describe('O9: adminSetUserBan', () => {
  const ban = (data: Record<string, unknown>) => adminCall(adminSetUserBan, data);

  it('bans via claim + profile + audit and revokes refresh tokens; unban clears the claim', async () => {
    await getAuth().createUser({ uid: 'bad', email: 'bad@example.com' });
    const before = (await getAuth().getUser('bad')).tokensValidAfterTime;
    await new Promise((r) => setTimeout(r, 1100)); // tokensValidAfterTime has 1 s resolution
    const expires = new Date(Date.now() + 7 * DAY).toISOString();
    await ban({ uid: 'bad', banStatus: 'temporary', banExpiresAt: expires, banReason: ' spam ', restrictedFeatures: ['vault', 'x y'] });

    const user = await getAuth().getUser('bad');
    assert.equal(user.customClaims?.banned, true);
    assert.deepEqual(user.customClaims?.restrictedFeatures, ['vault']);
    assert.notEqual(user.tokensValidAfterTime, before);
    const profile = (await db().doc('users/bad').get()).data()!;
    assert.equal(profile.banStatus, 'temporary');
    assert.equal(profile.banExpiresAt, expires);
    assert.equal(profile.banReason, 'spam');
    assert.equal(profile.restrictedFeatures, undefined); // claim only: the user may delete their profile
    assert.equal(typeof profile.moderationUpdatedAt, 'string');
    assert.deepEqual((await db().doc('user_moderation/bad').get()).get('restrictedFeatures'), ['vault']);
    const logs = await db().collection('admin_audit_logs').where('targetUid', '==', 'bad').get();
    assert.equal(logs.docs[0].get('action'), 'ban_user');
    assert.equal(logs.docs[0].get('adminUid'), 'boss');

    await ban({ uid: 'bad', banStatus: 'none', restrictedFeatures: [] });
    assert.equal((await getAuth().getUser('bad')).customClaims?.banned, undefined);
    assert.equal((await getAuth().getUser('bad')).customClaims?.restrictedFeatures, undefined);
    assert.equal((await db().doc('user_moderation/bad').get()).exists, false);
    assert.equal((await db().doc('users/bad').get()).get('banStatus'), 'none');
  });

  it('validates input and refuses non-admins, self-bans and admin targets', async () => {
    await getAuth().createUser({ uid: 'other-admin', email: 'oa@example.com' });
    await getAuth().setCustomUserClaims('other-admin', { admin: true });
    await rejectsWith(call(adminSetUserBan, { uid: 'x', banStatus: 'permanent' }, { uid: 'u1' }), 'permission-denied', 'admin_required');
    // An admin claim without Google sign-in (e.g. e-mail / password) is refused.
    await rejectsWith(call(adminSetUserBan, { uid: 'x', banStatus: 'none' }, { ...ADMIN, admin: true, firebase: { sign_in_provider: 'password' } } as TestAuth),
      'permission-denied', 'admin_required');
    await rejectsWith(ban({ uid: 'x', banStatus: 'forever' }), 'invalid-argument', 'invalid_banStatus');
    await rejectsWith(ban({ uid: 'x', banStatus: 'temporary', banExpiresAt: iso(DAY) }), 'invalid-argument', 'invalid_banExpiresAt');
    await rejectsWith(ban({ uid: 'boss', banStatus: 'permanent' }), 'failed-precondition', 'cannot_ban_self');
    await rejectsWith(ban({ uid: 'other-admin', banStatus: 'permanent' }), 'failed-precondition', 'target_is_admin');
  });
});

describe('Remote Config editor', () => {
  it('validates known bounds and value types', () => {
    assert.equal(rcValueError('free_max_vault_docs', 'NUMBER', '5'), null);
    assert.equal(rcValueError('free_max_vault_docs', 'NUMBER', '6'), 'out_of_bounds'); // server cap
    assert.equal(rcValueError('update_min_build', 'NUMBER', '1.5'), 'out_of_bounds');
    assert.equal(rcValueError('flag', 'BOOLEAN', 'yes'), 'not_boolean');
    assert.equal(rcValueError('cfg', 'JSON', '{"a":1}'), null);
    assert.equal(rcValueError('cfg', 'JSON', '{'), 'not_json');
  });

  it('lists parameters and publishes a reviewed diff with an audit entry', async () => {
    const got = await adminCall(adminGetRemoteConfig, {}) as { etag: string; parameters: Array<{ key: string; bounds: unknown }> };
    assert.equal(got.etag, 'etag-1');
    assert.deepEqual(got.parameters.find((p) => p.key === 'free_max_trips')?.bounds, { min: 0, max: 50 });

    await rejectsWith(adminCall(adminPublishRemoteConfig, { etag: 'old', changes: [{ key: 'free_max_trips', value: '3' }] }),
      'aborted', 'stale_template');
    await rejectsWith(adminCall(adminPublishRemoteConfig, { etag: 'etag-1', changes: [{ key: 'free_max_trips', value: '99' }] }),
      'invalid-argument', 'free_max_trips:out_of_bounds');
    await rejectsWith(adminCall(adminPublishRemoteConfig, { etag: 'etag-1', changes: [{ key: 'brand_new', value: 'x' }] }),
      'invalid-argument', 'value_type_required');

    const res = await adminCall(adminPublishRemoteConfig, {
      etag: 'etag-1',
      changes: [{ key: 'free_max_trips', value: '3' }, { key: 'feature_x_enabled', value: 'true', valueType: 'BOOLEAN' }],
    });
    assert.deepEqual(res, { etag: 'etag-2', versionNumber: '8' });
    assert.deepEqual(template.parameters.free_max_trips.defaultValue, { value: '3' });
    assert.equal(template.parameters.feature_x_enabled.valueType, 'BOOLEAN');
    const [log] = await auditLogs();
    assert.deepEqual(log.details.changes, [
      { key: 'free_max_trips', before: '2', after: '3' },
      { key: 'feature_x_enabled', before: null, after: 'true' },
    ]);
  });
});

describe('paywall funnel and app analytics (PostHog)', () => {
  /** Answers each HogQL query by what it selects; counts the round trips. */
  let queries: string[];
  const realNow = funnelDeps.now;
  const dayAgo = (n: number) => new Date(Date.now() - n * DAY).toISOString().slice(0, 10);
  const posthog = (fail?: RegExp) => async (q: string): Promise<unknown[][]> => {
    queries.push(q);
    if (fail?.test(q)) throw new Error('PostHog 500');
    const sec = Math.floor(Date.now() / 3_600_000) * 3600;
    if (q.includes('AS last_seen')) return [['TR', 'Turkey', 3, 6, 0, sec], ['DE', 'Germany', 1, 0, 3, sec - 60], ['', null, 2, 2, 0, sec]];
    if (q.includes('AS city')) return [['TR', 'Istanbul', 2, 4, 0], ['DE', 'Berlin', 1, 3, 0], ['TR', 'Ankara', 1, 1, 0]];
    if (q.includes('$geoip_country_code')) return [[4, 10, 0]];
    if (q.includes('FROM sessions')) return q.includes('toDate(') ? [[dayAgo(0), 452.8, 2], [dayAgo(10), 180, 1]] : [[sec, 300, 2]];
    if (q.includes('AS period')) return [['current', 12, 30, 41], ['previous', 8, 0, 20]];
    if (q.includes('AS day')) return q.includes('toDate(') ? [[dayAgo(0), 5, 7, 9]] : [[sec, 3, 4, 0], [sec - 24 * 3600, 1, 1, 0]];
    if (q.includes('AS at')) return [['trip_created', sec + 30, 'TripScreen'], ['$screen', sec, null], [null, sec, null]];
    if (q.includes('$screen_name')) return [['/', 40, 9], [null, 3, 1]];
    if (q.includes('AS cohort')) return [[10, 4]];
    if (q.includes('AS feature_key')) return [['paywall_viewed', 'trip_limit', 'trip_limit', 6, 5], ['purchase_failed', '', '', 1, 1], ['bogus', 'x', 'y', 9, 9]];
    return [['Application Opened', 41, 12], ['paywall_viewed', 10, 8], ['purchase_started', 4, 4], ['purchase_completed', 1, 1]];
  };
  beforeEach(() => {
    queries = [];
    analyticsCache.clear();
    funnelDeps.configured = () => true;
    funnelDeps.now = realNow;
  });

  it('builds whitelisted HogQL and orders the funnel steps', async () => {
    assert.match(eventsQuery(PERIODS['30d']), /toStartOfDay\(now\(\)\) - INTERVAL 29 DAY/);
    assert.match(eventsQuery(PERIODS['30d']), /NOT IN \('\$identify', '\$set', '\$set_once', '\$groupidentify', '\$feature_flag_called'/);
    assert.deepEqual(parseFunnel([['purchase_completed', 2, 2], ['paywall_viewed', 50, 40]]).map((s) => s.total), [50, 0, 2]);

    funnelDeps.hogql = posthog();
    const res = await adminCall(adminPaywallFunnel, { days: 7 }) as Record<string, unknown> & { steps: Array<{ persons: number }> };
    assert.equal(res.period, '7d');
    assert.equal(res.unit, 'day');
    assert.deepEqual(res.steps.map((s) => s.persons), [8, 4, 1]);
    assert.deepEqual(res.summary, {
      current: { users: 12, sessions: 30, avgSessionSeconds: 226.4, avgDailyUsers: 5 / 7 },
      previous: { users: 8, sessions: 20, avgSessionSeconds: 180, avgDailyUsers: 0 },
    });
    const daily = res.daily as Array<{ day: string; users: number; avgSessionSeconds: number | null }>;
    assert.equal(daily.length, 14);
    assert.deepEqual(daily.at(-1), { day: dayAgo(0), users: 5, sessions: 7, avgSessionSeconds: 226.4 });
    assert.equal(daily[0].avgSessionSeconds, null);
    assert.deepEqual((res.topEvents as Array<{ name: string }>).map((e) => e.name)[0], 'Application Opened');
    assert.deepEqual(res.topScreens, [{ name: '/', total: 40, persons: 9 }]);
    assert.deepEqual(res.retention, { cohort: 10, returned: 4 });
    assert.equal('recentEvents' in res, false);
    assert.deepEqual(res.paywallBreakdown, [
      { event: 'paywall_viewed', triggerSource: 'trip_limit', featureKey: 'trip_limit', total: 6, persons: 5 },
      { event: 'purchase_failed', triggerSource: 'unknown', featureKey: 'none', total: 1, persons: 1 },
    ]);
    assert.match(breakdownQuery(PERIODS['7d']), /event IN \('paywall_viewed', 'purchase_started', 'purchase_completed', 'paywall_dismissed', 'purchase_failed', 'purchase_cancelled'\)/);
    assert.deepEqual(res.failed, []);
    assert.equal(((await adminCall(adminPaywallFunnel, { period: '90d' })) as { days: number }).days, 90);
    await rejectsWith(adminCall(adminPaywallFunnel, { days: 3 }), 'invalid-argument', 'invalid_days');
    await rejectsWith(adminCall(adminPaywallFunnel, { period: '1y' }), 'invalid-argument', 'invalid_period');
    await rejectsWith(adminCall(adminPaywallFunnel, { period: 'constructor' }), 'invalid-argument', 'invalid_period');
  });

  it('breaks today into 24 hourly buckets compared with the same hours of yesterday', async () => {
    const q = seriesQuery(PERIODS.today_24h);
    assert.match(q, /toUnixTimestamp\(toStartOfHour\(timestamp\)\) AS day/);
    assert.match(q, /toStartOfHour\(now\(\)\) - INTERVAL 47 HOUR/);
    assert.match(periodsQuery(PERIODS.today_24h), /toStartOfHour\(now\(\)\) - INTERVAL 23 HOUR, 'current'/);

    funnelDeps.hogql = posthog();
    const res = await adminCall(adminPaywallFunnel, { period: 'today_24h' }) as unknown as Analytics;
    assert.equal(res.unit, 'hour');
    assert.equal(res.days, 0);
    const points = res.daily!;
    assert.equal(points.length, 48);
    const hour = new Date(Math.floor(Date.now() / 3_600_000) * 3_600_000).toISOString();
    assert.deepEqual(points.at(-1), { day: hour, users: 3, sessions: 4, avgSessionSeconds: 150 });
    // The same hour yesterday sits exactly one period (24 buckets) earlier.
    assert.deepEqual(points.at(-25), { day: new Date(Date.parse(hour) - DAY).toISOString(), users: 1, sessions: 1, avgSessionSeconds: null });
    assert.equal(res.summary!.current.avgSessionSeconds, 150);
    assert.equal(res.summary!.current.avgDailyUsers, null);
    assert.deepEqual(res.retention, { cohort: 10, returned: 4 });
  });

  it('serves the live view: 30 minute buckets, the event stream, no retention, a 45 s cache', async () => {
    assert.match(seriesQuery(PERIODS.live_30m), /toStartOfMinute\(now\(\)\) - INTERVAL 59 MINUTE/);
    assert.match(recentQuery(), /now\(\) - INTERVAL 30 MINUTE .* ORDER BY timestamp DESC LIMIT 50/);

    let t = Date.now();
    funnelDeps.now = () => t;
    funnelDeps.hogql = posthog();
    const res = await adminCall(adminPaywallFunnel, { period: 'live_30m' }) as unknown as Analytics;
    assert.equal(res.unit, 'minute');
    assert.equal(res.daily!.length, 60);
    assert.equal(res.retention, null);
    assert.equal(queries.some((q) => q.includes('AS cohort')), false);
    assert.equal(queries.length, 10);
    assert.deepEqual(res.geoStats!.countries.map((c) => [c.code, c.users, c.userSharePct]), [['TR', 3, 75], ['DE', 1, 25]]);
    const sec = Math.floor(Date.now() / 3_600_000) * 3600;
    assert.deepEqual(res.recentEvents, [
      { event: 'trip_created', at: new Date((sec + 30) * 1000).toISOString(), screen: 'TripScreen' },
      { event: '$screen', at: new Date(sec * 1000).toISOString(), screen: null },
    ]);

    t += 40_000;
    assert.equal((await adminCall(adminPaywallFunnel, { period: 'live_30m' }) as unknown as Analytics).cached, true);
    t += 10_000;
    assert.equal((await adminCall(adminPaywallFunnel, { period: 'live_30m' }) as unknown as Analytics).cached, undefined);
    assert.equal(queries.length, 20);
  });

  it('serves the 5-minute cache per period and bypasses it on forceRefresh', async () => {
    funnelDeps.hogql = posthog();
    await adminCall(adminPaywallFunnel, { days: 30 });
    const rounds = queries.length;
    const again = await adminCall(adminPaywallFunnel, { period: '30d' }) as { cached?: boolean };
    assert.equal(again.cached, true);
    assert.equal(queries.length, rounds);
    await adminCall(adminPaywallFunnel, { days: 90 });
    assert.equal(queries.length, 2 * rounds);
    const fresh = await adminCall(adminPaywallFunnel, { period: '30d', forceRefresh: true }) as { cached?: boolean };
    assert.equal(fresh.cached, undefined);
    assert.equal(queries.length, 3 * rounds);
  });

  it('keeps the other parts when one query fails; caches that, but never a total failure', async () => {
    funnelDeps.hogql = posthog(/FROM sessions/);
    const res = await adminCall(adminPaywallFunnel, { days: 7 }) as unknown as Analytics;
    assert.deepEqual(res.failed, ['duration']);
    assert.equal(res.geoStats!.totalLocatedUsers, 4);
    assert.equal(res.error, 'PostHog 500');
    assert.equal(res.summary!.current.users, 12);
    assert.equal(res.summary!.current.avgSessionSeconds, null);
    assert.equal(res.daily!.at(-1)!.avgSessionSeconds, null);
    assert.equal(analyticsCache.size, 1);

    analyticsCache.clear();
    funnelDeps.hogql = posthog(/./);
    const down = await adminCall(adminPaywallFunnel, { period: 'live_30m' }) as unknown as Analytics;
    assert.equal(down.failed.length, 8);
    assert.equal(down.paywallBreakdown, null);
    assert.equal(down.geoStats, null);
    assert.deepEqual(down.steps, []);
    assert.equal(down.summary, null);
    assert.equal(down.recentEvents, null);
    assert.equal(analyticsCache.size, 0);
  });

  it('computes location shares with one decimal, keeps unlocated activity apart and lists each country\'s top 3 cities', () => {
    assert.equal(pct1(1, 3), 33.3);
    assert.equal(pct1(2, 3), 66.7);
    assert.equal(pct1(5, 0), 0);
    const sec = 1_764_000_000;
    const geo = parseGeo(
      [[3, 0, 7]],
      [['de', 'Germany', 1, 0, 2, sec], ['TR', 'Turkey', 3, 5, 0, sec + 60], ['', null, 4, 4, 0, sec], [null, null, 1, 1, 0, sec], ['XYZ', 'Bad', 9, 9, 0, sec]],
      [
        ['TR', 'Ankara', 1, 1, 0], ['TR', 'Istanbul', 3, 4, 0], ['TR', 'Izmir', 1, 1, 0], ['TR', 'Bursa', 1, 1, 0], ['DE', 'Berlin', 1, 0, 2],
        ['TR', '', 5, 5, 0], [null, 'Nowhere', 5, 5, 0],
        ...Array.from({ length: 30 }, (_, i) => ['FR', `Town ${i}`, 0, 1, 0]),
      ],
    );
    assert.equal(geo.totalLocatedUsers, 3);
    // No `$session_id` on the events: app opens stand in, as in the activity series.
    assert.equal(geo.totalLocatedSessions, 7);
    assert.deepEqual(geo.countries.map((c) => [c.code, c.users, c.sessions, c.userSharePct, c.sessionSharePct]), [
      ['TR', 3, 5, 100, 71.4],
      ['DE', 1, 2, 33.3, 28.6],
    ]);
    assert.equal(geo.countries[0].name, 'Turkey');
    assert.equal(geo.countries[0].lastSeenAt, new Date((sec + 60) * 1000).toISOString());
    assert.deepEqual(geo.countries[0].topCities, ['Istanbul', 'Ankara', 'Izmir']);
    assert.deepEqual(geo.countries[1].topCities, ['Berlin']);
    assert.equal(geo.unlocatedUsers, 14);
    assert.equal(geo.unlocatedSessions, 14);
    assert.equal(geo.cities.length, 25);
    assert.deepEqual(geo.cities[0], { city: 'Istanbul', countryCode: 'TR', users: 3, sessions: 4, sharePct: 100 });
    assert.deepEqual(parseGeo([], [], []), { countries: [], cities: [], totalLocatedUsers: 0, totalLocatedSessions: 0, unlocatedUsers: 0, unlocatedSessions: 0 });
  });

  it('serves the 1-year and all-time periods as location-only answers with a 15-minute cache', async () => {
    assert.match(geoCountriesQuery(PERIODS['365d']), /timestamp >= toStartOfDay\(now\(\)\) - INTERVAL 364 DAY AND event NOT IN/);
    assert.match(geoCitiesQuery(PERIODS.live_30m), /toStartOfMinute\(now\(\)\) - INTERVAL 29 MINUTE/);
    for (const q of [geoTotalsQuery(PERIODS.all), geoCountriesQuery(PERIODS.all), geoCitiesQuery(PERIODS.all)]) {
      assert.doesNotMatch(q, /timestamp >=/);
      assert.match(q, /WHERE event NOT IN \('\$identify'/);
    }

    let t = Date.now();
    funnelDeps.now = () => t;
    funnelDeps.hogql = posthog();
    const all = await adminCall(adminPaywallFunnel, { period: 'all' }) as unknown as Analytics;
    assert.equal(all.period, 'all');
    assert.equal(all.days, 0);
    assert.equal(queries.length, 3);
    assert.ok(queries.every((q) => q.includes('$geoip_country_code')));
    assert.deepEqual([all.steps, all.summary, all.daily, all.topEvents, all.retention, all.failed], [[], null, null, null, null, []]);
    assert.equal('recentEvents' in all, false);
    assert.deepEqual(all.geoStats!.countries.map((c) => c.code), ['TR', 'DE']);
    assert.deepEqual(all.geoStats!.countries[0].topCities, ['Istanbul', 'Ankara']);

    const year = await adminCall(adminPaywallFunnel, { period: '365d' }) as unknown as Analytics;
    assert.equal(year.days, 365);
    assert.equal(queries.length, 6);
    t += 14 * 60_000;
    assert.equal((await adminCall(adminPaywallFunnel, { period: 'all' }) as unknown as Analytics).cached, true);
    t += 2 * 60_000;
    assert.equal((await adminCall(adminPaywallFunnel, { period: 'all' }) as unknown as Analytics).cached, undefined);
    assert.equal(queries.length, 9);

    // The 24-hour view now refreshes after 2 minutes.
    await adminCall(adminPaywallFunnel, { period: 'today_24h' });
    t += 100_000;
    assert.equal((await adminCall(adminPaywallFunnel, { period: 'today_24h' }) as unknown as Analytics).cached, true);
    t += 30_000;
    assert.equal((await adminCall(adminPaywallFunnel, { period: 'today_24h' }) as unknown as Analytics).cached, undefined);
  });

  it('isolates a location failure from the rest, and never caches a failed location-only answer', async () => {
    funnelDeps.hogql = posthog(/\$geoip_country_code/);
    const res = await adminCall(adminPaywallFunnel, { period: '30d' }) as unknown as Analytics;
    assert.deepEqual(res.failed, ['geo']);
    assert.equal(res.geoStats, null);
    assert.equal(res.summary!.current.users, 12);
    assert.equal(analyticsCache.size, 1);

    const all = await adminCall(adminPaywallFunnel, { period: 'all' }) as unknown as Analytics;
    assert.deepEqual(all.failed, ['geo']);
    assert.equal(analyticsCache.has('all'), false);
  });

  it('fills missing days with zeros for both periods and ends on the newest bucket PostHog returned', () => {
    const now = Date.parse('2026-12-03T22:00:00Z');
    const activity = parseActivity([['2026-12-01', 3, 0, 2], ['2026-11-27', 1, 1, 1], ['garbage', 9, 9, 9]], 'day');
    const keys = timeline(PERIODS['7d'], activity.keys(), now);
    const points = buildSeries(keys, activity, parseDurations([['2026-12-01', 90, 3], ['2026-11-27', 5, 0]], 'day'));
    assert.equal(points.length, 14);
    assert.equal(points[0].day, '2026-11-20');
    assert.deepEqual(points.at(-1), { day: '2026-12-03', users: 0, sessions: 0, avgSessionSeconds: null });
    assert.deepEqual(points.find((p) => p.day === '2026-12-01'), { day: '2026-12-01', users: 3, sessions: 2, avgSessionSeconds: 30 });
    // Project time zone already on 4 December (UTC+3 at 22:00 UTC).
    assert.equal(timeline(PERIODS['7d'], ['2026-12-04'], now).at(-1), '2026-12-04');
    assert.equal(bucketKey(1764799200, 'hour'), '2025-12-03T22:00:00.000Z');
    assert.equal(bucketKey('x', 'minute'), null);
  });

  it('reports an unconfigured PostHog instead of failing', async () => {
    assert.equal(isConfigured('', 'phx_real'), false);
    assert.equal(isConfigured('12345', 'unset'), false);
    assert.equal(isConfigured('12345', ' '), false);
    assert.equal(isConfigured('12345', 'phx_real'), true);

    funnelDeps.configured = () => false;
    funnelDeps.hogql = async () => assert.fail('PostHog must not be queried when unconfigured');
    assert.deepEqual(await adminCall(adminPaywallFunnel, { days: 30 }), { period: '30d', days: 30, configured: false, steps: [] });
    assert.deepEqual(await adminCall(adminPaywallFunnel, { period: 'live_30m' }), { period: 'live_30m', days: 0, configured: false, steps: [] });
  });
});

describe('admin e-mails and billing extras', () => {
  it('has the same 20 languages as the app and escapes admin text', () => {
    assert.equal(ADMIN_EMAIL_LANGUAGES.length, 20);
    assert.match(adminNoticeEmail('xx', { name: '', title: '<x>', message: 'm' }).html, /&lt;x&gt;/);
    assert.equal(inactivityWarningEmail('en', { name: 'A', days: 5, count: 2 }).subject,
      '⚠️ Your PackBuddy account will be deleted in 5 days (Notice #2)');
    assert.match(adminNoticeEmail('ar', { name: 'A', title: 't', message: 'm' }).html, /dir="rtl"/);
  });

  it('stores the free-trial phase and base plan of a Play subscription', () => {
    const ent = entitlementFrom({
      subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
      lineItems: [{ productId: 'packbuddy_pro_monthly', expiryTime: new Date(Date.now() + DAY).toISOString(), offerPhase: { freeTrial: {} }, offerDetails: { basePlanId: 'monthly' } }],
    });
    assert.equal(ent.inTrial, true);
    assert.equal(ent.basePlanId, 'monthly');
  });
});
