import { getAuth } from 'firebase-admin/auth';
import { DocumentData, FieldPath, FieldValue } from 'firebase-admin/firestore';
import * as logger from 'firebase-functions/logger';
import { onCall } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { db, LIST_PRICES, PLAY_FEE } from '../core/app';
import { deps } from '../core/deps';
import { isProUser, LIMITS, toMillis } from '../core/entitlement';
import { AuthContext, enforceRateLimit, requireAdmin } from '../core/guard';
import { setBanClaim } from './claims';
import { migrateRestrictionClaims } from './users';
import { Mode, paged, projectRows, Projection } from './statsIndex';

/**
 * Nightly summary for the web admin panel: one document (`admin_stats/latest`) holds every
 * high-cardinality distribution and the daily series, so the panel pays ~1 read for all charts.
 * Exact headline numbers stay live count() aggregations in the panel.
 *
 * users and deleted accounts are scanned in full with select() (time-based rates such as DAU or
 * Pro expiry change without a write). trips, expenses, itinerary items and vault documents are
 * read as deltas past the last rollup (U6-A, see statsIndex.ts); a manual run rebuilds them.
 *
 * To chart a new field: add a `count(...)` line below and an entry in the panel's
 * `src/config/featureRegistry.ts` pointing at `dist.<key>`.
 */
const DAY = 86_400_000;
const SERIES_DAYS = 400;
const TOP = 30;

type Counter = Record<string, number>;
export interface DailyPoint { signups?: number; trips?: number; dau?: number; wau?: number; mau?: number; pro?: number }

const str = (v: unknown) => (typeof v === 'string' ? v.trim() : '');
const dayKey = (ms: number) => new Date(ms).toISOString().slice(0, 10);
const isDeleted = (d: DocumentData) => d.is_deleted === 1 || d.is_deleted === true || d.isDeleted === true;
/** Map keys are stored literally by set(); keep them short and non-empty. */
const key = (raw: string) => raw.replace(/^_+|_+$/g, '').slice(0, 60) || 'unknown';

function count(c: Counter, raw: string): void {
  const k = key(raw);
  c[k] = (c[k] ?? 0) + 1;
}

export function topN(c: Counter, n = TOP): Counter {
  const sorted = Object.entries(c).sort((a, b) => b[1] - a[1]);
  const out = Object.fromEntries(sorted.slice(0, n));
  const rest = sorted.slice(n).reduce((s, [, v]) => s + v, 0);
  if (rest) out.other = (out.other ?? 0) + rest;
  return out;
}

const scan = (collection: string, fields: string[], each: (d: DocumentData, id: string) => void) =>
  paged(db().collection(collection).select(...fields).orderBy(FieldPath.documentId()), each);

const DELETED = ['is_deleted', 'isDeleted'];
type TripRow = [deleted: number, created: number, shared: number, mode: string, currency: string, owner: string, country: string, city: string];

/** Trips; the destination is kept only while the owner has analytics consent (KVKK/GDPR). */
function tripProjection(consented: Set<string>): Projection<TripRow> {
  const scrub = (r: TripRow): TripRow => (consented.has(r[5]) ? r : [r[0], r[1], r[2], r[3], r[4], r[5], '', '']);
  return {
    fields: [
      'user_id', 'userId', 'countryCode', 'country_code', 'destination', 'isShared', 'is_shared', 'collaborators',
      'transportMode', 'transport_mode', 'defaultCurrency', 'default_currency', ...DELETED, 'createdAt', 'created_at',
    ],
    toRow: (t) => scrub([
      isDeleted(t) ? 1 : 0,
      toMillis(t.createdAt ?? t.created_at),
      t.isShared === true || t.is_shared === 1 || (Array.isArray(t.collaborators) && t.collaborators.length > 0) ? 1 : 0,
      str(t.transportMode ?? t.transport_mode).toLowerCase(),
      str(t.defaultCurrency ?? t.default_currency).toUpperCase(),
      str(t.user_id ?? t.userId),
      str(t.countryCode ?? t.country_code).toUpperCase(),
      str(t.destination).split(',')[0].trim(),
    ]),
    scrub,
  };
}

/** One category-like field per live document (expenses, itinerary items, vault documents). */
const fieldsProjection = (...fields: string[]): Projection<[number, ...string[]]> => ({
  fields: [...fields, ...DELETED],
  toRow: (d) => [isDeleted(d) ? 1 : 0, ...fields.map((f) => str(d[f]))],
});

async function remoteBuilds(): Promise<{ updateMinBuild: number; updateRecommendedBuild: number }> {
  const read = (params: Record<string, { defaultValue?: unknown }>, name: string) => {
    const v = params[name]?.defaultValue as { value?: string } | undefined;
    return Number(v?.value ?? 0) || 0;
  };
  try {
    const t = await deps.remoteConfig().getTemplate();
    return { updateMinBuild: read(t.parameters, 'update_min_build'), updateRecommendedBuild: read(t.parameters, 'update_recommended_build') };
  } catch (err) {
    logger.warn('stats: Remote Config unavailable', err);
    return { updateMinBuild: 0, updateRecommendedBuild: 0 };
  }
}

function vaultBucket(u: DocumentData, pro: boolean): string {
  const bytes = Number(u.vaultUsage?.bytes ?? u.totalVaultStorageBytes ?? 0);
  if (!bytes) return '';
  const pct = (bytes / (pro ? LIMITS.proMaxBytes : LIMITS.freeMaxBytes)) * 100;
  return pct >= 90 ? '90+' : pct >= 75 ? '75-90' : pct >= 50 ? '50-75' : pct >= 25 ? '25-50' : '0-25';
}

/**
 * O10: estimated revenue from [LIST_PRICES]. MRR counts paying subscribers (annual as 1/12 a
 * month), ARR = 12 × MRR; `net30` is the last 30 days' MRR minus refunds in that window, after
 * Play's fee. Amounts in major units of `currency`, rounded to cents.
 */
export function estimateRevenue(n: Counter): Record<string, number | string> {
  const m = LIST_PRICES.monthlyMinor;
  const a = LIST_PRICES.annualMinor;
  const mrrMinor = (n.payingMonthly ?? 0) * m + ((n.payingAnnual ?? 0) * a) / 12;
  const refundsMinor = (n.refundedMonthly30 ?? 0) * m + (n.refundedAnnual30 ?? 0) * a;
  const major = (minor: number) => Math.round(minor) / 100;
  return {
    currency: LIST_PRICES.currency,
    mrr: major(mrrMinor),
    arr: major(mrrMinor * 12),
    refunds30: major(refundsMinor),
    net30: major(Math.max(0, mrrMinor - refundsMinor) * (1 - PLAY_FEE)),
    payingMonthly: n.payingMonthly ?? 0,
    payingAnnual: n.payingAnnual ?? 0,
  };
}

/** Docs read by sync on [day] from a user's `syncReads` meter (`{day, docs, prevDay, prevDocs}`). */
export function syncReadsOn(meter: unknown, day: string): number | null {
  if (!meter || typeof meter !== 'object') return null;
  const m = meter as Record<string, unknown>;
  const v = m.day === day ? m.docs : m.prevDay === day ? m.prevDocs : undefined;
  return typeof v === 'number' && Number.isFinite(v) && v >= 0 ? Math.round(v) : null;
}

/** [full] rebuilds the delta projections of the content collections (see statsIndex.ts). */
export async function computeAdminStats(now = Date.now(), previousDaily: Record<string, DailyPoint> = {}, full = false): Promise<DocumentData> {
  const started = Date.now();
  const rc = await remoteBuilds();
  const dist: Record<string, Counter> = {};
  const c = (name: string) => (dist[name] ??= {});
  const totals: Counter = {};
  const rates: Counter = {};
  const add = (bucket: Counter, name: string, n = 1) => { bucket[name] = (bucket[name] ?? 0) + n; };
  const daily: Record<string, DailyPoint> = {};
  const firstDay = dayKey(now - (SERIES_DAYS - 1) * DAY);
  const point = (ms: number) => {
    const k = dayKey(ms);
    return k >= firstDay && ms <= now ? (daily[k] ??= {}) : undefined;
  };
  const consented = new Set<string>();
  const yesterday = dayKey(now - DAY);
  const revenueCounts: Counter = {};
  const rollup: Record<string, Mode> = {};
  let reads = 0;
  const project = async <R extends (string | number)[]>(collection: string, spec: Projection<R>) => {
    const p = await projectRows(collection, spec, full);
    reads += p.reads;
    rollup[collection] = p.mode;
    return p.rows;
  };

  // ---- users -------------------------------------------------------------------------------
  reads += await scan('users', [
    'createdAt', 'lastActiveAt', 'appPlatform', 'appVersion', 'appBuild', 'appLanguage', 'appThemeMode',
    'countryCode', 'liveCountryCode', 'liveCity', 'legalAnalyticsConsent', 'marketingNotificationsOptIn',
    'isPremium', 'is_premium', 'isPro', 'pro', 'adminGrantedPro', 'proExpiresAt', 'playSubscription',
    'vaultUsage', 'totalVaultStorageBytes', 'deletionStatus', 'banStatus', 'syncReads',
  ], (u, uid) => {
    add(totals, 'users');
    const created = toMillis(u.createdAt);
    const p = created ? point(created) : undefined;
    if (p) p.signups = (p.signups ?? 0) + 1;
    const active = toMillis(u.lastActiveAt);
    if (active >= now - DAY) add(rates, 'dau');
    if (active >= now - 7 * DAY) add(rates, 'wau');
    if (active >= now - 30 * DAY) add(rates, 'mau');

    count(c('platform'), str(u.appPlatform).toLowerCase() || 'unknown');
    const build = Number(u.appBuild);
    if (Number.isFinite(build) && build > 0) {
      count(c('appVersion'), `${str(u.appVersion) || '?'} (${build})`);
      add(rates, 'knownBuild');
      if (rc.updateMinBuild && build < rc.updateMinBuild) add(rates, 'belowMinBuild');
      if (rc.updateRecommendedBuild && build < rc.updateRecommendedBuild) add(rates, 'belowRecommendedBuild');
    } else {
      count(c('appVersion'), 'unknown');
    }
    count(c('language'), str(u.appLanguage).toLowerCase() || 'unknown');
    count(c('theme'), str(u.appThemeMode).toLowerCase() || 'unknown');
    count(c('homeCountry'), str(u.countryCode).toUpperCase() || 'unknown');

    // KVKK/GDPR: location-derived data only from users with analytics consent.
    const consent = u.legalAnalyticsConsent;
    count(c('analyticsConsent'), consent === true ? 'granted' : consent === false ? 'denied' : 'unset');
    if (consent === true) {
      consented.add(uid);
      if (str(u.liveCountryCode)) count(c('liveCountry'), str(u.liveCountryCode).toUpperCase());
      if (str(u.liveCity)) count(c('liveCity'), str(u.liveCity));
    }
    count(c('marketingOptIn'), u.marketingNotificationsOptIn === true ? 'opted_in' : 'not_opted_in');

    const pro = isProUser(u, now);
    if (pro) add(rates, 'pro');
    const play = u.playSubscription;
    const playActive = play?.active === true && toMillis(play.expiresAt) > now;
    if (play) count(c('subscriptionState'), str(play.state).replace('SUBSCRIPTION_STATE_', '') || 'UNKNOWN');
    const annual = str(play?.productId).includes('annual');
    if (playActive) {
      count(c('plan'), annual ? 'annual' : 'monthly');
      if (play.autoRenewing === true) add(rates, 'autoRenewing');
      if (play.inTrial === true) add(rates, 'inTrial');
      // A free trial pays nothing yet.
      else add(revenueCounts, annual ? 'payingAnnual' : 'payingMonthly');
      add(rates, 'playActive');
    } else {
      count(c('plan'), pro ? 'admin_granted' : 'free');
    }

    // O10: Firestore docs the app's sync read yesterday (UTC), see SyncEngine / addSyncReads.
    const docsRead = syncReadsOn(u.syncReads, yesterday);
    if (docsRead !== null) {
      add(rates, 'syncReadUsers');
      add(rates, 'syncReadDocs', docsRead);
    }

    // A voided (refunded) purchase gets expiresAt = the refund time (billing/purchases.ts).
    if (play && str(play.state) === 'VOIDED' && toMillis(play.expiresAt) >= now - 30 * DAY) {
      add(revenueCounts, annual ? 'refundedAnnual30' : 'refundedMonthly30');
    }

    const bucket = vaultBucket(u, pro);
    if (bucket) count(c('vaultFill'), bucket);
    if (str(u.deletionStatus) === 'pending_deletion') add(rates, 'pendingDeletion');
    const ban = str(u.banStatus);
    if (ban === 'temporary' || ban === 'permanent') count(c('moderation'), `ban_${ban}`);
  });
  // Restrictions are a custom claim; user_moderation holds the admin copy (restricted users only).
  const moderation = await db().collection('user_moderation').get();
  reads += Math.max(1, moderation.size);
  for (const d of moderation.docs) {
    const feats = d.get('restrictedFeatures');
    if (Array.isArray(feats)) feats.forEach((f: unknown) => count(c('moderation'), `restrict_${str(f)}`));
  }

  rates.docsReadPerActiveUser = rates.syncReadUsers ? Math.round((rates.syncReadDocs ?? 0) / rates.syncReadUsers) : 0;

  // ---- trips (delta projection) ----------------------------------------------------------
  for (const [deleted, created, shared, mode, currency, , country, city] of await project('trips', tripProjection(consented))) {
    if (deleted) continue;
    add(totals, 'trips');
    const p = created ? point(created) : undefined;
    if (p) p.trips = (p.trips ?? 0) + 1;
    if (shared) add(totals, 'sharedTrips');
    count(c('transportMode'), mode.toLowerCase() || 'unknown');
    count(c('tripCurrency'), currency.toUpperCase() || 'unknown');
    // Empty unless the owner has analytics consent (scrubbed in the projection).
    if (country) count(c('destinationCountry'), country);
    if (city) count(c('destinationCity'), city);
  }

  // ---- expenses / itinerary / vault documents (delta projections) ----------------------------
  for (const [deleted, currency] of await project('expenses', fieldsProjection('currency'))) {
    if (deleted) continue;
    add(totals, 'expenses');
    count(c('expenseCurrency'), currency.toUpperCase() || 'unknown');
  }
  for (const [deleted, category] of await project('itinerary_items', fieldsProjection('category'))) {
    if (deleted) continue;
    add(totals, 'itineraryItems');
    count(c('itineraryCategory'), category.toLowerCase() || 'unknown');
  }
  for (const [deleted, category, fileType] of await project('documents', fieldsProjection('category', 'fileType'))) {
    if (deleted) continue;
    add(totals, 'documents');
    count(c('vaultCategory'), category.toLowerCase() || 'unknown');
    count(c('vaultFileType'), fileType.toLowerCase() || 'unknown');
  }

  reads += await scan('deleted_accounts_archive', ['locale', 'platform'], (a) => {
    add(totals, 'deletedAccounts');
    count(c('deletedLocale'), str(a.locale).toLowerCase() || 'unknown');
    count(c('deletedPlatform'), str(a.platform).toLowerCase() || 'unknown');
  });

  // ---- daily series: signups/trips recomputed, activity snapshots kept from earlier runs --------
  const merged: Record<string, DailyPoint> = {};
  for (const [k, v] of Object.entries(previousDaily)) {
    if (k >= firstDay) merged[k] = { dau: v.dau, wau: v.wau, mau: v.mau, pro: v.pro };
  }
  for (const [k, v] of Object.entries(daily)) merged[k] = { ...merged[k], ...v };
  merged[dayKey(now)] = { ...merged[dayKey(now)], dau: rates.dau ?? 0, wau: rates.wau ?? 0, mau: rates.mau ?? 0, pro: rates.pro ?? 0 };
  for (const p of Object.values(merged)) {
    for (const k of Object.keys(p) as (keyof DailyPoint)[]) if (p[k] === undefined) delete p[k];
  }

  return {
    version: 1,
    rc,
    totals,
    rates,
    dist: Object.fromEntries(Object.entries(dist).map(([k, v]) => [k, topN(v)])),
    revenue: estimateRevenue(revenueCounts),
    daily: merged,
    reads,
    rollup,
    durationMs: Date.now() - started,
  };
}

/**
 * Recomputes and stores `admin_stats/latest`. The nightly run reads deltas; a manual run
 * ([full], the default for an admin trigger) rebuilds every projection from scratch.
 */
export async function runStatsRollup(
  trigger: AuthContext | 'system',
  now = Date.now(),
  full = trigger !== 'system',
): Promise<{ reads: number; durationMs: number }> {
  const ref = db().collection('admin_stats').doc('latest');
  const previous = (await ref.get()).get('daily') as Record<string, DailyPoint> | undefined;
  const stats = await computeAdminStats(now, previous ?? {}, full);
  await ref.set({
    ...stats,
    trigger: trigger === 'system' ? 'schedule' : trigger.email ?? trigger.uid,
    generatedAt: FieldValue.serverTimestamp(),
  });
  logger.info('Admin stats rollup', { reads: stats.reads, durationMs: stats.durationMs, rollup: stats.rollup });
  return { reads: stats.reads as number, durationMs: stats.durationMs as number };
}

export const adminRunStatsRollup = onCall({ timeoutSeconds: 540, memory: '1GiB' }, async (req) => {
  const admin = requireAdmin(req);
  await enforceRateLimit(admin.uid, 'admin_stats_rollup', 6, 3600);
  return runStatsRollup(admin);
});

/**
 * Lifts temporary bans whose `banExpiresAt` has passed: the `banned` claim first (what the rules
 * check), then the profile, so a failed claim update is retried the next night. A temporary ban
 * without a readable expiry is left alone (never lift a ban by accident).
 */
export async function clearExpiredBans(now = Date.now()): Promise<number> {
  const snap = await db().collection('users').where('banStatus', '==', 'temporary').get();
  const expired = snap.docs.filter((d) => {
    const at = toMillis(d.get('banExpiresAt'));
    return at > 0 && at <= now;
  });
  const writer = db().bulkWriter();
  let cleared = 0;
  for (const d of expired) {
    try {
      await setBanClaim(getAuth(), d.id, false);
    } catch (err) {
      logger.warn('Ban claim cleanup failed', { uid: d.id, err });
      continue;
    }
    cleared++;
    void writer.update(d.ref, { banStatus: 'none', banExpiresAt: null, banReason: null, updatedAt: new Date(now).toISOString() });
  }
  await writer.close();
  if (cleared) logger.info('Expired temporary bans cleared', { count: cleared });
  return cleared;
}

/**
 * Bans written before the `banned` claim existed (or by an older panel) get the claim, so the
 * claim-only rule never lets them write. Banned users are few: one small query a night.
 */
export async function backfillBanClaims(now = Date.now()): Promise<number> {
  const snap = await db().collection('users').where('banStatus', 'in', ['temporary', 'permanent']).get();
  let added = 0;
  for (const d of snap.docs) {
    const at = toMillis(d.get('banExpiresAt'));
    if (d.get('banStatus') === 'temporary' && at > 0 && at <= now) continue; // clearExpiredBans
    const user = await getAuth().getUser(d.id).catch(() => null);
    if (!user || user.customClaims?.banned === true) continue;
    await setBanClaim(getAuth(), d.id, true);
    added++;
  }
  if (added) logger.info('Ban claims backfilled', { count: added });
  return added;
}

export const adminStatsNightly = onSchedule(
  { schedule: 'every day 03:30', timeZone: 'Europe/Istanbul', timeoutSeconds: 540, memory: '1GiB' },
  async () => {
    // A failed cleanup must not skip the rollup; the next night retries it.
    await clearExpiredBans().catch((err) => logger.error('Expired ban cleanup failed', err));
    await backfillBanClaims().catch((err) => logger.error('Ban claim backfill failed', err));
    await migrateRestrictionClaims().catch((err) => logger.error('Restriction claim migration failed', err));
    await runStatsRollup('system');
  },
);
