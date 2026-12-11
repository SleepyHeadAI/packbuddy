import { defineSecret } from 'firebase-functions/params';
import * as logger from 'firebase-functions/logger';
import { onCall } from 'firebase-functions/v2/https';
import { fail, requireAdmin, requireObject } from '../core/guard';

/**
 * PostHog analytics for the web admin panel (the app sends events only after analytics consent):
 * period summary vs the previous period, a bucketed trend (minutes / hours / days), top events /
 * screens, retention, the paywall funnel, the IP-based location of active users (`geoStats`) and, in
 * live mode, the latest events. The `365d` / `all` periods return only `geoStats`. Kept on this existing
 * callable on purpose: a new function would need its public Cloud Run invoker set up again (see the
 * 2026-12-02 403 incident).
 * Set up once:
 *   firebase functions:secrets:set POSTHOG_PERSONAL_API_KEY   # personal key, scope query:read
 *   POSTHOG_HOST / POSTHOG_PROJECT_ID (optional) in functions/.env.<project>; EU project 305038 by default.
 */
const POSTHOG_API_KEY = defineSecret('POSTHOG_PERSONAL_API_KEY');
const posthogHost = () => process.env.POSTHOG_HOST || 'https://eu.posthog.com';
const posthogProjectId = () => process.env.POSTHOG_PROJECT_ID || '305038';

/** Same event names as TelemetryService in the app. */
export const FUNNEL_EVENTS = ['paywall_viewed', 'purchase_started', 'purchase_completed'] as const;
/** Paywall events split by the `trigger_source` / `feature_key` the app attaches to them. */
export const BREAKDOWN_EVENTS = [...FUNNEL_EVENTS, 'paywall_dismissed', 'purchase_failed', 'purchase_cancelled'] as const;
/** Legacy request field `days` (panel before the period selector). */
export const FUNNEL_DAYS = [7, 30, 90] as const;
/** SDK bookkeeping events, not user actions. */
export const NOISE_EVENTS = ['$identify', '$set', '$set_once', '$groupidentify', '$feature_flag_called', '$create_alias', '$merge_dangerously', '$opt_in', '$snapshot'];
const MINUTE_MS = 60_000;
export type Unit = 'minute' | 'hour' | 'day';
/** Whitelisted periods: N buckets of `unit` ending now, compared with the N buckets before them. */
export const PERIODS = {
  live_30m: { unit: 'minute', n: 30, cacheMs: 45_000 },
  today_24h: { unit: 'hour', n: 24, cacheMs: 2 * MINUTE_MS },
  '7d': { unit: 'day', n: 7, cacheMs: 5 * MINUTE_MS },
  '30d': { unit: 'day', n: 30, cacheMs: 5 * MINUTE_MS },
  '90d': { unit: 'day', n: 90, cacheMs: 5 * MINUTE_MS },
  // Location module only (no trend / comparison over a year); n = 0 means no lower time bound.
  '365d': { unit: 'day', n: 365, cacheMs: 15 * MINUTE_MS, geoOnly: true },
  all: { unit: 'day', n: 0, cacheMs: 15 * MINUTE_MS, geoOnly: true },
} as const satisfies Record<string, { unit: Unit; n: number; cacheMs: number; geoOnly?: true }>;
export type PeriodKey = keyof typeof PERIODS;
/** Independent parts per load (see loadAnalytics): seven HogQL parts plus `geo`; a location-only period has just `geo`. */
export const partsOf = (period: PeriodKey) => ('geoOnly' in PERIODS[period] ? 1 : 8);
export interface Spec { unit: Unit; n: number }
const STEP_MS: Record<Unit, number> = { minute: MINUTE_MS, hour: 60 * MINUTE_MS, day: 24 * 60 * MINUTE_MS };

export interface FunnelStep { event: string; total: number; persons: number }
export interface PeriodStats { users: number; sessions: number; avgSessionSeconds: number | null; avgDailyUsers: number | null }
/** One bucket: `day` is the ISO day (day periods) or the ISO UTC start of the minute / hour. */
export interface DailyPoint { day: string; users: number; sessions: number; avgSessionSeconds: number | null }
export interface Ranked { name: string; total: number; persons: number }
export interface RecentEvent { event: string; at: string; screen: string | null }
/** One paywall event per entry point; empty properties (older app builds) come back as `unknown` / `none`. */
export interface BreakdownRow { event: string; triggerSource: string; featureKey: string; total: number; persons: number }
/** Shares are percent of the located people / sessions with one decimal; a traveller counts in every country. */
export interface GeoCountry {
  code: string; name: string; users: number; sessions: number; userSharePct: number; sessionSharePct: number;
  lastSeenAt: string | null; topCities: string[];
}
export interface GeoCity { city: string; countryCode: string; users: number; sessions: number; sharePct: number }
export interface GeoStats {
  countries: GeoCountry[];
  /** The 25 most active cities. */
  cities: GeoCity[];
  totalLocatedUsers: number;
  totalLocatedSessions: number;
  /** Activity without a resolved country, kept out of every share. */
  unlocatedUsers: number;
  unlocatedSessions: number;
}
export interface Analytics {
  period: PeriodKey;
  unit: Unit;
  /** Legacy: length of a day period, 0 for the live / today views. */
  days: number;
  configured: true;
  generatedAt: string;
  steps: FunnelStep[];
  summary: { current: PeriodStats; previous: PeriodStats } | null;
  /** 2 × n buckets, oldest first: the previous period, then the current one. */
  daily: DailyPoint[] | null;
  topEvents: Ranked[] | null;
  topScreens: Ranked[] | null;
  retention: { cohort: number; returned: number } | null;
  /** Live view only: the latest events, newest first (no person data). */
  recentEvents?: RecentEvent[] | null;
  /** IP-based (PostHog GeoIP) location of the period's active people; null when it could not be loaded. */
  geoStats: GeoStats | null;
  /** Paywall events by `trigger_source` × `feature_key`; null when it could not be loaded. */
  paywallBreakdown: BreakdownRow[] | null;
  /** Parts that could not be loaded; the rest is still returned. */
  failed: string[];
  error?: string;
  cached?: boolean;
}

/** `period` wins; the legacy `days` (7 | 30 | 90) maps to the matching day period. */
export function periodOf(data: Record<string, unknown>): PeriodKey {
  if (data.period !== undefined) {
    if (typeof data.period === 'string' && Object.keys(PERIODS).includes(data.period)) return data.period as PeriodKey;
    fail('invalid-argument', 'invalid_period');
  }
  const days = Number(data.days ?? 30);
  if (!(FUNNEL_DAYS as readonly number[]).includes(days)) fail('invalid-argument', 'invalid_days');
  return `${days}d` as PeriodKey;
}

// ---- HogQL --------------------------------------------------------------------------------------
// Buckets in the project time zone: the current period is the running bucket and the n-1 before it,
// the previous period the n buckets before that. Specs come only from the PERIODS whitelist.
const SQL_UNIT: Record<Unit, string> = { minute: 'MINUTE', hour: 'HOUR', day: 'DAY' };
const START_OF: Record<Unit, string> = { minute: 'toStartOfMinute', hour: 'toStartOfHour', day: 'toStartOfDay' };
const back = (s: Spec, buckets: number) => `${START_OF[s.unit]}(now()) - INTERVAL ${Math.trunc(buckets)} ${SQL_UNIT[s.unit]}`;
const currentStart = (s: Spec) => back(s, s.n - 1);
const previousStart = (s: Spec) => back(s, 2 * s.n - 1);
/** Days stay calendar dates; minute / hour buckets come back as epoch seconds (no time-zone guessing). */
const bucket = (s: Spec, column: string) => (s.unit === 'day' ? `toDate(${column})` : `toUnixTimestamp(${START_OF[s.unit]}(${column}))`);
const list = (names: readonly string[]) => names.map((e) => `'${e}'`).join(', ');

/** Every non-noise event of the current period; the funnel steps are taken from the same rows. */
export function eventsQuery(s: Spec): string {
  return `SELECT event, count() AS total, count(DISTINCT person_id) AS persons FROM events ` +
    `WHERE timestamp >= ${currentStart(s)} AND event NOT IN (${list(NOISE_EVENTS)}) GROUP BY event ORDER BY total DESC`;
}

export function periodsQuery(s: Spec): string {
  return `SELECT if(timestamp >= ${currentStart(s)}, 'current', 'previous') AS period, count(DISTINCT person_id) AS users, ` +
    `count(DISTINCT properties.$session_id) AS sessions, countIf(event = 'Application Opened') AS opens FROM events ` +
    `WHERE timestamp >= ${previousStart(s)} GROUP BY period`;
}

/** Session length per bucket as sum + count, so period averages stay exact (not an average of averages). */
export function durationQuery(s: Spec): string {
  return `SELECT ${bucket(s, '$start_timestamp')} AS bucket, sum($session_duration) AS total, count() AS n ` +
    `FROM sessions WHERE $start_timestamp >= ${previousStart(s)} GROUP BY bucket`;
}

export function seriesQuery(s: Spec): string {
  return `SELECT ${bucket(s, 'timestamp')} AS day, count(DISTINCT person_id) AS users, count(DISTINCT properties.$session_id) AS sessions, ` +
    `countIf(event = 'Application Opened') AS opens FROM events WHERE timestamp >= ${previousStart(s)} GROUP BY day ORDER BY day`;
}

export function screensQuery(s: Spec): string {
  return `SELECT properties.$screen_name AS screen, count() AS total, count(DISTINCT person_id) AS persons FROM events ` +
    `WHERE event = '$screen' AND timestamp >= ${currentStart(s)} AND isNotNull(properties.$screen_name) ` +
    `GROUP BY screen ORDER BY total DESC LIMIT 50`;
}

/** People first seen in the previous period (person created then) who came back in the current one. */
export function retentionQuery(s: Spec): string {
  return `SELECT count() AS cohort, countIf(returned) AS returned FROM (SELECT person_id, max(timestamp >= ${currentStart(s)}) AS returned ` +
    `FROM events WHERE timestamp >= ${previousStart(s)} AND person.created_at >= ${previousStart(s)} ` +
    `AND person.created_at < ${currentStart(s)} GROUP BY person_id)`;
}

/** Paywall events of the current period per entry point (`trigger_source`) and highlighted feature (`feature_key`). */
export function breakdownQuery(s: Spec): string {
  return `SELECT event, ifNull(toString(properties.trigger_source), '') AS trigger_source, ifNull(toString(properties.feature_key), '') AS feature_key, ` +
    `count() AS total, count(DISTINCT person_id) AS persons FROM events WHERE timestamp >= ${currentStart(s)} AND event IN (${list(BREAKDOWN_EVENTS)}) ` +
    `GROUP BY event, trigger_source, feature_key ORDER BY total DESC LIMIT 300`;
}

/** Live view: the latest 50 user events of the last 30 minutes, without any person data. */
export function recentQuery(): string {
  return `SELECT event, toUnixTimestamp(timestamp) AS at, properties.$screen_name AS screen FROM events ` +
    `WHERE timestamp >= now() - INTERVAL 30 MINUTE AND event NOT IN (${list(NOISE_EVENTS)}) ORDER BY timestamp DESC LIMIT 50`;
}

// Location: PostHog's GeoIP enrichment ($geoip_*) of the period's user events (same window as the
// "Aktif kullanıcı" card); n = 0 (`all`) drops the time bound.
const geoWhere = (s: Spec) => `${s.n > 0 ? `timestamp >= ${currentStart(s)} AND ` : ''}event NOT IN (${list(NOISE_EVENTS)})`;
const COUNTRY = `ifNull(properties.$geoip_country_code, '')`;
const CITY = `ifNull(properties.$geoip_city_name, '')`;
const GEO_COUNTS = `count(DISTINCT person_id) AS users, count(DISTINCT properties.$session_id) AS sessions, countIf(event = 'Application Opened') AS opens`;

/** Distinct located people / sessions: the denominator of every share. */
export function geoTotalsQuery(s: Spec): string {
  return `SELECT ${GEO_COUNTS} FROM events WHERE ${geoWhere(s)} AND ${COUNTRY} != ''`;
}

/** One row per country; the row with an empty code is the unlocated activity. */
export function geoCountriesQuery(s: Spec): string {
  return `SELECT ${COUNTRY} AS code, any(properties.$geoip_country_name) AS name, ${GEO_COUNTS}, toUnixTimestamp(max(timestamp)) AS last_seen ` +
    `FROM events WHERE ${geoWhere(s)} GROUP BY code ORDER BY users DESC LIMIT 300`;
}

/**
 * Cities by activity: the top 25 overall and each country's top 3 come from the same rows.
 * shortcut: a country whose best city ranks past row 1000 shows no cities; raise the LIMIT if the panel ever shows that.
 */
export function geoCitiesQuery(s: Spec): string {
  return `SELECT ${COUNTRY} AS code, ${CITY} AS city, ${GEO_COUNTS} FROM events ` +
    `WHERE ${geoWhere(s)} AND ${COUNTRY} != '' AND ${CITY} != '' GROUP BY code, city ORDER BY users DESC, sessions DESC LIMIT 1000`;
}

// ---- parsing ------------------------------------------------------------------------------------
const num = (v: unknown) => Number(v ?? 0) || 0;

export function parseFunnel(rows: unknown[][]): FunnelStep[] {
  const byEvent = new Map(rows.map((r) => [String(r[0]), r]));
  return FUNNEL_EVENTS.map((event) => {
    const r = byEvent.get(event);
    return { event, total: num(r?.[1]), persons: num(r?.[2]) };
  });
}

export const parseBreakdown = (rows: unknown[][]): BreakdownRow[] =>
  rows.filter((r) => (BREAKDOWN_EVENTS as readonly string[]).includes(String(r[0]))).map((r) => ({
    event: String(r[0]),
    triggerSource: String(r[1] ?? '').trim() || 'unknown',
    featureKey: String(r[2] ?? '').trim() || 'none',
    total: num(r[3]),
    persons: num(r[4]),
  }));

export const parseRanked = (rows: unknown[][]): Ranked[] =>
  rows.filter((r) => r[0] !== null && r[0] !== undefined && String(r[0]) !== '').map((r) => ({ name: String(r[0]), total: num(r[1]), persons: num(r[2]) }));

/** A bucket value from PostHog → its key (ISO day, or ISO UTC instant for minutes / hours). */
export function bucketKey(v: unknown, unit: Unit): string | null {
  if (unit === 'day') {
    const day = String(v).slice(0, 10);
    return /^\d{4}-\d{2}-\d{2}$/.test(day) ? day : null;
  }
  const seconds = Number(v);
  return Number.isFinite(seconds) && seconds > 0 ? new Date(seconds * 1000).toISOString() : null;
}

/**
 * The 2 × n bucket keys, oldest first. The project time zone may already be on the next calendar
 * day (or the server clock a little behind): the timeline ends on the newest bucket PostHog returned.
 */
export function timeline(s: Spec, seen: Iterable<string>, now: number): string[] {
  const step = STEP_MS[s.unit];
  const key = (ms: number) => (s.unit === 'day' ? new Date(ms).toISOString().slice(0, 10) : new Date(ms).toISOString());
  const last = [key(Math.floor(now / step) * step), ...seen].sort().pop() as string;
  const end = Date.parse(s.unit === 'day' ? `${last}T00:00:00Z` : last);
  return Array.from({ length: 2 * s.n }, (_, i) => key(end - (2 * s.n - 1 - i) * step));
}

type Activity = Map<string, { users: number; sessions: number }>;
type Durations = Map<string, { total: number; n: number }>;

export function parseActivity(rows: unknown[][], unit: Unit): Activity {
  const out: Activity = new Map();
  for (const r of rows) {
    const k = bucketKey(r[0], unit);
    // Sessions need `$session_id` on the events; without it the app-open count stands in.
    if (k) out.set(k, { users: num(r[1]), sessions: num(r[2]) || num(r[3]) });
  }
  return out;
}

export function parseDurations(rows: unknown[][], unit: Unit): Durations {
  const out: Durations = new Map();
  for (const r of rows) {
    const k = bucketKey(r[0], unit);
    if (k && num(r[2]) > 0) out.set(k, { total: num(r[1]), n: num(r[2]) });
  }
  return out;
}

const avgOf = (keys: string[], d: Durations) => {
  let total = 0;
  let n = 0;
  for (const k of keys) {
    total += d.get(k)?.total ?? 0;
    n += d.get(k)?.n ?? 0;
  }
  return n ? total / n : null;
};

/** Buckets without events become zero points, so both periods always have n points. */
export function buildSeries(keys: string[], activity: Activity, durations: Durations | null): DailyPoint[] {
  return keys.map((day) => ({
    day,
    users: activity.get(day)?.users ?? 0,
    sessions: activity.get(day)?.sessions ?? 0,
    avgSessionSeconds: durations ? avgOf([day], durations) : null,
  }));
}

export function parsePeriods(totals: unknown[][], keys: string[], s: Spec, activity: Activity | null, durations: Durations | null) {
  const pick = (period: 'current' | 'previous'): PeriodStats => {
    const r = totals.find((row) => row[0] === period);
    const span = period === 'current' ? keys.slice(s.n) : keys.slice(0, s.n);
    return {
      users: num(r?.[1]),
      sessions: num(r?.[2]) || num(r?.[3]),
      avgSessionSeconds: durations ? avgOf(span, durations) : null,
      // A daily average only means something for day periods.
      avgDailyUsers: activity && s.unit === 'day' ? span.reduce((sum, k) => sum + (activity.get(k)?.users ?? 0), 0) / s.n : null,
    };
  };
  return { current: pick('current'), previous: pick('previous') };
}

export const parseRecent = (rows: unknown[][]): RecentEvent[] =>
  rows.filter((r) => r[0] !== null && r[0] !== undefined && num(r[1]) > 0).map((r) => ({
    event: String(r[0]),
    at: new Date(num(r[1]) * 1000).toISOString(),
    screen: r[2] === null || r[2] === undefined || r[2] === '' ? null : String(r[2]),
  }));

/** Percent with one decimal (1 of 3 → 33.3); 0 without a total. */
export const pct1 = (part: number, whole: number) => (whole > 0 ? Math.round((part / whole) * 1000) / 10 : 0);
const ISO2 = /^[A-Z]{2}$/;
const countryCode = (v: unknown) => String(v ?? '').trim().toUpperCase();
/** Same fallback as the activity series: app opens stand in when events carry no `$session_id`. */
const geoSessions = (r: unknown[] | undefined, at: number) => num(r?.[at]) || num(r?.[at + 1]);

/** Rows of geoTotalsQuery / geoCountriesQuery / geoCitiesQuery → GeoStats. */
export function parseGeo(totals: unknown[][], countryRows: unknown[][], cityRows: unknown[][]): GeoStats {
  const [t] = totals;
  const totalLocatedUsers = num(t?.[0]);
  const totalLocatedSessions = geoSessions(t, 1);
  const topCities = new Map<string, string[]>();
  const cities: GeoCity[] = [];
  for (const r of [...cityRows].sort((a, b) => num(b[2]) - num(a[2]))) {
    const code = countryCode(r[0]);
    const city = String(r[1] ?? '').trim();
    if (!ISO2.test(code) || !city) continue;
    const top = topCities.get(code) ?? [];
    if (top.length < 3) topCities.set(code, [...top, city]);
    if (cities.length < 25) cities.push({ city, countryCode: code, users: num(r[2]), sessions: geoSessions(r, 3), sharePct: pct1(num(r[2]), totalLocatedUsers) });
  }
  const countries: GeoCountry[] = [];
  let unlocatedUsers = 0;
  let unlocatedSessions = 0;
  for (const r of countryRows) {
    const code = countryCode(r[0]);
    const users = num(r[2]);
    const sessions = geoSessions(r, 3);
    if (!ISO2.test(code)) {
      unlocatedUsers += users;
      unlocatedSessions += sessions;
      continue;
    }
    countries.push({
      code,
      name: r[1] ? String(r[1]) : code,
      users,
      sessions,
      userSharePct: pct1(users, totalLocatedUsers),
      sessionSharePct: pct1(sessions, totalLocatedSessions),
      lastSeenAt: num(r[5]) > 0 ? new Date(num(r[5]) * 1000).toISOString() : null,
      topCities: topCities.get(code) ?? [],
    });
  }
  countries.sort((a, b) => b.users - a.users || b.sessions - a.sessions);
  return { countries, cities, totalLocatedUsers, totalLocatedSessions, unlocatedUsers, unlocatedSessions };
}

// ---- PostHog client -----------------------------------------------------------------------------
/** Injection point; tests replace it. */
export const funnelDeps = {
  async hogql(query: string): Promise<unknown[][]> {
    const res = await fetch(`${posthogHost()}/api/projects/${encodeURIComponent(posthogProjectId())}/query/`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${POSTHOG_API_KEY.value()}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ query: { kind: 'HogQLQuery', query } }),
      signal: AbortSignal.timeout(25_000),
    });
    if (!res.ok) fail('unavailable', 'posthog_error', `PostHog ${res.status}`);
    const body = await res.json() as { results?: unknown[][] };
    return Array.isArray(body.results) ? body.results : [];
  },
  configured: () => isConfigured(posthogProjectId(), POSTHOG_API_KEY.value()),
  now: () => Date.now(),
};

/** The secret holds the placeholder `unset` until a real PostHog key is stored. */
export function isConfigured(projectId: string, apiKey: string): boolean {
  const key = apiKey.trim();
  return projectId.trim() !== '' && key !== '' && key !== 'unset';
}

/** Per-instance cache per period (PERIODS.cacheMs): the panel's cards and page switches share one PostHog round. */
export const analyticsCache = new Map<PeriodKey, { at: number; value: Analytics }>();

async function loadGeo(s: Spec): Promise<GeoStats> {
  const [totals, countries, cities] = await Promise.all([geoTotalsQuery(s), geoCountriesQuery(s), geoCitiesQuery(s)].map((q) => funnelDeps.hogql(q)));
  return parseGeo(totals, countries, cities);
}

export async function loadAnalytics(period: PeriodKey): Promise<Analytics> {
  const spec = PERIODS[period];
  const live = period === 'live_30m';
  const geoOnly = 'geoOnly' in spec;
  const failed: string[] = [];
  let error: string | undefined;
  // Each part fails on its own (PostHog queues anything past 3 concurrent queries).
  const guarded = async <T>(name: string, load: () => Promise<T>): Promise<T | null> => {
    try {
      return await load();
    } catch (err) {
      failed.push(name);
      error ??= err instanceof Error ? err.message : String(err);
      logger.warn(`PostHog ${name} query failed`, err);
      return null;
    }
  };
  const skip = Promise.resolve(null);
  const part = (name: string, query: string) => (geoOnly ? skip : guarded(name, () => funnelDeps.hogql(query)));
  const [events, totals, durationRows, activityRows, screens, retention, recent, breakdown, geoStats] = await Promise.all([
    part('events', eventsQuery(spec)),
    part('summary', periodsQuery(spec)),
    part('duration', durationQuery(spec)),
    part('daily', seriesQuery(spec)),
    part('screens', screensQuery(spec)),
    // A 30-minute "came back" rate says nothing; the live view shows the event stream instead.
    live ? skip : part('retention', retentionQuery(spec)),
    live ? part('recent', recentQuery()) : skip,
    part('breakdown', breakdownQuery(spec)),
    guarded('geo', () => loadGeo(spec)),
  ]);
  const activity = activityRows ? parseActivity(activityRows, spec.unit) : null;
  const durations = durationRows ? parseDurations(durationRows, spec.unit) : null;
  const keys = timeline(spec, [...(activity?.keys() ?? []), ...(durations?.keys() ?? [])], funnelDeps.now());
  const [r] = retention ?? [];
  return {
    period,
    unit: spec.unit,
    days: spec.unit === 'day' ? spec.n : 0,
    configured: true,
    generatedAt: new Date(funnelDeps.now()).toISOString(),
    steps: events ? parseFunnel(events) : [],
    summary: totals ? parsePeriods(totals, keys, spec, activity, durations) : null,
    daily: activity ? buildSeries(keys, activity, durations) : null,
    topEvents: events ? parseRanked(events) : null,
    topScreens: screens ? parseRanked(screens) : null,
    retention: retention ? { cohort: num(r?.[0]), returned: num(r?.[1]) } : null,
    ...(live ? { recentEvents: recent ? parseRecent(recent) : null } : {}),
    geoStats,
    paywallBreakdown: breakdown ? parseBreakdown(breakdown) : null,
    failed,
    ...(error ? { error } : {}),
  };
}

export const adminPaywallFunnel = onCall({ secrets: [POSTHOG_API_KEY] }, async (req) => {
  requireAdmin(req);
  const data = requireObject(req.data);
  const period = periodOf(data);
  const spec = PERIODS[period];
  const days = spec.unit === 'day' ? spec.n : 0;
  if (!funnelDeps.configured()) return { period, days, configured: false, steps: [] };
  const hit = analyticsCache.get(period);
  if (data.forceRefresh !== true && hit && funnelDeps.now() - hit.at < spec.cacheMs) return { ...hit.value, cached: true };
  const value = await loadAnalytics(period);
  // A partial answer is cached too (one broken query must not disable the cache); a total failure is not.
  if (value.failed.length < partsOf(period)) analyticsCache.set(period, { at: funnelDeps.now(), value });
  return value;
});
