import { defineSecret } from 'firebase-functions/params';
import * as logger from 'firebase-functions/logger';
import { onCall } from 'firebase-functions/v2/https';
import { fail, requireAdmin, requireObject } from '../core/guard';

/**
 * PostHog analytics for the web admin panel (the app sends events only after analytics consent):
 * period summary vs the previous period, daily trend, top events / screens, retention and the
 * paywall funnel. Kept on this existing callable on purpose: a new function would need its public
 * Cloud Run invoker set up again (see the 2026-12-02 403 incident).
 * Set up once:
 *   firebase functions:secrets:set POSTHOG_PERSONAL_API_KEY   # personal key, scope query:read
 *   POSTHOG_HOST / POSTHOG_PROJECT_ID (optional) in functions/.env.<project>; EU project 305038 by default.
 */
const POSTHOG_API_KEY = defineSecret('POSTHOG_PERSONAL_API_KEY');
const posthogHost = () => process.env.POSTHOG_HOST || 'https://eu.posthog.com';
const posthogProjectId = () => process.env.POSTHOG_PROJECT_ID || '305038';

/** Same event names as TelemetryService in the app. */
export const FUNNEL_EVENTS = ['paywall_viewed', 'purchase_started', 'purchase_completed'] as const;
export const FUNNEL_DAYS = [7, 30, 90] as const;
/** SDK bookkeeping events, not user actions. */
export const NOISE_EVENTS = ['$identify', '$set', '$set_once', '$groupidentify', '$feature_flag_called', '$create_alias', '$merge_dangerously', '$opt_in', '$snapshot'];
const CACHE_MS = 5 * 60_000;
/** Independent HogQL queries per load (see loadAnalytics). */
const PARTS = 6;
const DAY_MS = 86_400_000;

export interface FunnelStep { event: string; total: number; persons: number }
export interface PeriodStats { users: number; sessions: number; avgSessionSeconds: number | null; avgDailyUsers: number | null }
export interface DailyPoint { day: string; users: number; sessions: number }
export interface Ranked { name: string; total: number; persons: number }
export interface Analytics {
  days: number;
  configured: true;
  generatedAt: string;
  steps: FunnelStep[];
  summary: { current: PeriodStats; previous: PeriodStats } | null;
  /** 2 × days points, oldest first: the previous period, then the current one. */
  daily: DailyPoint[] | null;
  topEvents: Ranked[] | null;
  topScreens: Ranked[] | null;
  retention: { cohort: number; returned: number } | null;
  /** Parts that could not be loaded; the rest is still returned. */
  failed: string[];
  error?: string;
  cached?: boolean;
}

// ---- HogQL --------------------------------------------------------------------------------------
// Calendar days in the project time zone: the current period is today and the N-1 days before it,
// the previous period the N days before that. `days` is whitelisted (FUNNEL_DAYS) before it gets here.
const currentStart = (days: number) => `toStartOfDay(now()) - INTERVAL ${Math.trunc(days) - 1} DAY`;
const previousStart = (days: number) => `toStartOfDay(now()) - INTERVAL ${2 * Math.trunc(days) - 1} DAY`;
const list = (names: readonly string[]) => names.map((e) => `'${e}'`).join(', ');

/** Every non-noise event of the current period; the funnel steps are taken from the same rows. */
export function eventsQuery(days: number): string {
  return `SELECT event, count() AS total, count(DISTINCT person_id) AS persons FROM events ` +
    `WHERE timestamp >= ${currentStart(days)} AND event NOT IN (${list(NOISE_EVENTS)}) GROUP BY event ORDER BY total DESC`;
}

export function periodsQuery(days: number): string {
  return `SELECT if(timestamp >= ${currentStart(days)}, 'current', 'previous') AS period, count(DISTINCT person_id) AS users, ` +
    `count(DISTINCT properties.$session_id) AS sessions, countIf(event = 'Application Opened') AS opens FROM events ` +
    `WHERE timestamp >= ${previousStart(days)} GROUP BY period`;
}

export function durationQuery(days: number): string {
  return `SELECT if($start_timestamp >= ${currentStart(days)}, 'current', 'previous') AS period, avg($session_duration) AS seconds ` +
    `FROM sessions WHERE $start_timestamp >= ${previousStart(days)} GROUP BY period`;
}

export function dailyQuery(days: number): string {
  return `SELECT toDate(timestamp) AS day, count(DISTINCT person_id) AS users, count(DISTINCT properties.$session_id) AS sessions, ` +
    `countIf(event = 'Application Opened') AS opens FROM events WHERE timestamp >= ${previousStart(days)} GROUP BY day ORDER BY day`;
}

export function screensQuery(days: number): string {
  return `SELECT properties.$screen_name AS screen, count() AS total, count(DISTINCT person_id) AS persons FROM events ` +
    `WHERE event = '$screen' AND timestamp >= ${currentStart(days)} AND isNotNull(properties.$screen_name) ` +
    `GROUP BY screen ORDER BY total DESC LIMIT 50`;
}

/** People first seen in the previous period (person created then) who came back in the current one. */
export function retentionQuery(days: number): string {
  return `SELECT count() AS cohort, countIf(returned) AS returned FROM (SELECT person_id, max(timestamp >= ${currentStart(days)}) AS returned ` +
    `FROM events WHERE timestamp >= ${previousStart(days)} AND person.created_at >= ${previousStart(days)} ` +
    `AND person.created_at < ${currentStart(days)} GROUP BY person_id)`;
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

export const parseRanked = (rows: unknown[][]): Ranked[] =>
  rows.filter((r) => r[0] !== null && r[0] !== undefined && String(r[0]) !== '').map((r) => ({ name: String(r[0]), total: num(r[1]), persons: num(r[2]) }));

/** Days without events become zero points, so both periods always have [days] points. */
export function parseDaily(rows: unknown[][], days: number, now: number): DailyPoint[] {
  const byDay = new Map<string, DailyPoint>();
  for (const r of rows) {
    const day = String(r[0]).slice(0, 10);
    // Sessions need `$session_id` on the events; without it the app-open count stands in.
    if (/^\d{4}-\d{2}-\d{2}$/.test(day)) byDay.set(day, { day, users: num(r[1]), sessions: num(r[2]) || num(r[3]) });
  }
  // The project time zone may already be on the next calendar day: end on the newest day PostHog returned.
  const today = new Date(now).toISOString().slice(0, 10);
  const last = [today, ...byDay.keys()].sort().pop() as string;
  const end = Date.parse(`${last}T00:00:00Z`);
  return Array.from({ length: 2 * days }, (_, i) => {
    const day = new Date(end - (2 * days - 1 - i) * DAY_MS).toISOString().slice(0, 10);
    return byDay.get(day) ?? { day, users: 0, sessions: 0 };
  });
}

export function parsePeriods(totals: unknown[][], durations: Record<string, number> | null, daily: DailyPoint[] | null, days: number) {
  const pick = (period: 'current' | 'previous'): PeriodStats => {
    const r = totals.find((row) => row[0] === period);
    const points = daily ? (period === 'current' ? daily.slice(days) : daily.slice(0, days)) : null;
    return {
      users: num(r?.[1]),
      sessions: num(r?.[2]) || num(r?.[3]),
      avgSessionSeconds: durations?.[period] ?? null,
      avgDailyUsers: points ? points.reduce((s, p) => s + p.users, 0) / days : null,
    };
  };
  return { current: pick('current'), previous: pick('previous') };
}

const parseDurations = (rows: unknown[][]): Record<string, number> =>
  Object.fromEntries(rows.filter((r) => r[1] !== null && Number.isFinite(Number(r[1]))).map((r) => [String(r[0]), Number(r[1])]));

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

/** Per-instance cache (5 min) per period: the panel's cards and page switches share one PostHog round. */
export const analyticsCache = new Map<number, { at: number; value: Analytics }>();

export async function loadAnalytics(days: number): Promise<Analytics> {
  const failed: string[] = [];
  let error: string | undefined;
  // Each part fails on its own (PostHog queues anything past 3 concurrent queries).
  const part = async <T>(name: string, run: () => Promise<T>): Promise<T | null> => {
    try {
      return await run();
    } catch (err) {
      failed.push(name);
      error ??= err instanceof Error ? err.message : String(err);
      logger.warn(`PostHog ${name} query failed`, err);
      return null;
    }
  };
  const q = funnelDeps.hogql;
  const [events, totals, durations, daily, topScreens, retention] = await Promise.all([
    part('events', async () => q(eventsQuery(days))),
    part('summary', async () => q(periodsQuery(days))),
    part('duration', async () => parseDurations(await q(durationQuery(days)))),
    part('daily', async () => parseDaily(await q(dailyQuery(days)), days, funnelDeps.now())),
    part('screens', async () => parseRanked(await q(screensQuery(days)))),
    part('retention', async () => {
      const [r] = await q(retentionQuery(days));
      return { cohort: num(r?.[0]), returned: num(r?.[1]) };
    }),
  ]);
  return {
    days,
    configured: true,
    generatedAt: new Date(funnelDeps.now()).toISOString(),
    steps: events ? parseFunnel(events) : [],
    summary: totals ? parsePeriods(totals, durations, daily, days) : null,
    daily,
    topEvents: events ? parseRanked(events) : null,
    topScreens,
    retention,
    failed,
    ...(error ? { error } : {}),
  };
}

export const adminPaywallFunnel = onCall({ secrets: [POSTHOG_API_KEY] }, async (req) => {
  requireAdmin(req);
  const data = requireObject(req.data);
  const days = Number(data.days ?? 30);
  if (!(FUNNEL_DAYS as readonly number[]).includes(days)) fail('invalid-argument', 'invalid_days');
  if (!funnelDeps.configured()) return { days, configured: false, steps: [] };
  const hit = analyticsCache.get(days);
  if (data.forceRefresh !== true && hit && funnelDeps.now() - hit.at < CACHE_MS) return { ...hit.value, cached: true };
  const value = await loadAnalytics(days);
  // A partial answer is cached too (one broken query must not disable the cache); a total failure is not.
  if (value.failed.length < PARTS) analyticsCache.set(days, { at: funnelDeps.now(), value });
  return value;
});
