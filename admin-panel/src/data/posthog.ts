import { callAdmin } from '../firebase';
import { eventLabel, screenLabel } from '../lib/eventLabels';
import { fmtNumber } from '../lib/format';
import { getPeriod, PeriodKey, setPeriod, Unit } from '../lib/period';
import { cached, invalidate } from '../lib/reads';
import type { KpiData, Row } from '../lib/series';
import type { BreakdownRow } from './funnel';

/** Response of the `adminPaywallFunnel` callable (functions/src/admin/funnel.ts). */
export interface PeriodStats { users: number; sessions: number; avgSessionSeconds: number | null; avgDailyUsers: number | null }
export interface Ranked { name: string; total: number; persons: number }
/** One bucket: `day` is the ISO day, or the ISO UTC start of the minute / hour in the live / today views. */
export interface Bucket { day: string; users: number; sessions: number; avgSessionSeconds: number | null }
export interface RecentEvent { event: string; at: string; screen: string | null }
/** Shares: percent of the located people / sessions, one decimal; a traveller counts in every country. */
export interface GeoCountry {
  code: string; name: string; users: number; sessions: number; userSharePct: number; sessionSharePct: number;
  lastSeenAt: string | null; topCities: string[];
}
export interface GeoCity { city: string; countryCode: string; users: number; sessions: number; sharePct: number }
export interface GeoStats {
  countries: GeoCountry[];
  cities: GeoCity[];
  totalLocatedUsers: number;
  totalLocatedSessions: number;
  unlocatedUsers: number;
  unlocatedSessions: number;
}
/** The page periods plus the location-only `365d` / `all` (their answer carries just `geoStats`). */
export type PosthogPeriod = PeriodKey | '365d' | 'all';
export type Posthog = { period: PosthogPeriod; days: number; configured: false; steps: [] } | {
  period: PosthogPeriod;
  unit: Unit;
  days: number;
  configured: true;
  generatedAt: string;
  cached?: boolean;
  steps: Array<{ event: string; total: number; persons: number }>;
  summary: { current: PeriodStats; previous: PeriodStats } | null;
  /** 2 × n buckets: the previous period, then the current one. */
  daily: Bucket[] | null;
  topEvents: Ranked[] | null;
  topScreens: Ranked[] | null;
  retention: { cohort: number; returned: number } | null;
  /** Live view only, newest first. */
  recentEvents?: RecentEvent[] | null;
  /** IP-based location of the period's active people; null when PostHog could not answer it. */
  geoStats?: GeoStats | null;
  /** Paywall events per `trigger_source` × `feature_key` (see data/funnel.ts); null when PostHog could not answer it. */
  paywallBreakdown?: BreakdownRow[] | null;
  failed: string[];
  error?: string;
};

export type PosthogMetric = keyof PeriodStats | 'retention';
export type PosthogSeries = 'users' | 'sessions' | 'avgSessionSeconds';

/** Client cache = server cache (functions/src/admin/funnel.ts PERIODS.cacheMs). */
const TTL_MS: Partial<Record<PosthogPeriod, number>> = { live_30m: 45_000, today_24h: 2 * 60_000, '365d': 15 * 60_000, all: 15 * 60_000 };
export const posthogTtl = (period: PosthogPeriod) => TTL_MS[period] ?? 5 * 60_000;

let force = false;

/** One callable round per period for every PostHog card. */
export function loadPosthog(period: PosthogPeriod): Promise<Posthog> {
  return cached(`ph:${period}`, () => {
    const forceRefresh = force;
    force = false;
    return callAdmin<Posthog>('adminPaywallFunnel', { period, forceRefresh });
  }, posthogTtl(period));
}

/** "PostHog'dan taze veri çek" / live "Yenile": skips both caches and reloads every PostHog card. */
export function refreshPosthog(): void {
  invalidate('ph:');
  force = true;
  setPeriod({ posthogVersion: getPeriod().posthogVersion + 1 });
}

/** The current period's buckets as `value`, each next to the bucket one period earlier (`prev_value`). */
export function posthogSeries(metric: PosthogSeries, ph: Posthog): Row[] {
  const d = ph.configured ? ph.daily ?? [] : [];
  const n = d.length / 2;
  return d.slice(n).map((p, i) => ({ label: p.day, prevLabel: d[i].day, value: p[metric], prev_value: d[i][metric] }));
}

/** Chart rows: the trend with the previous period as `prev_<key>`, or ranked events / screens with Turkish names. */
export function posthogRows(kind: 'activity' | 'events' | 'screens', ph: Posthog): Row[] {
  if (!ph.configured) return [];
  if (kind === 'activity') {
    const d = ph.daily ?? [];
    const n = d.length / 2;
    return d.slice(n).map((p, i) => ({
      label: p.day, prevLabel: d[i].day, users: p.users, sessions: p.sessions, prev_users: d[i].users, prev_sessions: d[i].sessions,
    }));
  }
  if (kind === 'events') {
    return (ph.topEvents ?? []).map((e) => {
      const { label, group } = eventLabel(e.name);
      return { label, raw: e.name, group: group ?? '', value: e.total, persons: e.persons };
    });
  }
  return (ph.topScreens ?? []).map((s) => ({ label: screenLabel(s.name), raw: s.name, group: '', value: s.total, persons: s.persons }));
}

const SERIES_OF: Partial<Record<PosthogMetric, PosthogSeries>> = { users: 'users', avgDailyUsers: 'users', sessions: 'sessions', avgSessionSeconds: 'avgSessionSeconds' };
const NOUN: Record<PosthogSeries, string | undefined> = { users: 'kişi', sessions: 'oturum', avgSessionSeconds: undefined };

/** Detail-view headline of a PostHog series: unique people of the whole period, not a sum of buckets. */
export function posthogTotal(series: PosthogSeries, ph: Posthog): KpiData['total'] {
  const cur = ph.configured ? ph.summary?.current : undefined;
  if (series === 'avgSessionSeconds') return { label: 'Dönem ortalaması', value: cur?.avgSessionSeconds ?? null };
  return { label: series === 'users' ? 'Dönem toplamı (tekil kişi)' : 'Dönem toplamı', value: cur?.[series] ?? null };
}

export function posthogKpi(metric: PosthogMetric, ph: Posthog): KpiData {
  if (!ph.configured) return { value: null, of: null, trend: null, sub: 'PostHog bağlı değil' };
  if (metric === 'retention') {
    const r = ph.retention;
    if (!r) return { value: null, of: null, trend: null, sub: ph.period === 'live_30m' ? '30 dakikalık görünümde hesaplanmaz' : 'PostHog verisi alınamadı' };
    return { value: r.cohort ? r.returned / r.cohort : null, of: null, trend: null, sub: `${fmtNumber(r.returned)} / ${fmtNumber(r.cohort)} yeni kişi geri döndü` };
  }
  const s = ph.summary;
  if (!s) return { value: null, of: null, trend: null, sub: 'PostHog verisi alınamadı' };
  if (s.current[metric] === null && metric === 'avgDailyUsers') return { value: null, of: null, trend: null, sub: 'Günlük ortalama yalnızca gün bazlı dönemlerde' };
  const series = SERIES_OF[metric]!;
  return {
    value: s.current[metric],
    of: null,
    trend: { current: s.current[metric], previous: s.previous[metric], average: metric === 'avgDailyUsers' || metric === 'avgSessionSeconds' },
    ...(ph.daily ? { series: posthogSeries(series, ph) } : {}),
    total: posthogTotal(series, ph),
    noun: NOUN[series],
  };
}
