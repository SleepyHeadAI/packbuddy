import { callAdmin } from '../firebase';
import { eventLabel, screenLabel } from '../lib/eventLabels';
import { fmtNumber } from '../lib/format';
import { Days, getPeriod, setPeriod } from '../lib/period';
import { cached, invalidate } from '../lib/reads';
import type { KpiData, Row } from '../lib/series';

/** Response of the `adminPaywallFunnel` callable (functions/src/admin/funnel.ts). */
export interface PeriodStats { users: number; sessions: number; avgSessionSeconds: number | null; avgDailyUsers: number | null }
export interface Ranked { name: string; total: number; persons: number }
export type Posthog = { days: number; configured: false; steps: [] } | {
  days: number;
  configured: true;
  generatedAt: string;
  cached?: boolean;
  steps: Array<{ event: string; total: number; persons: number }>;
  summary: { current: PeriodStats; previous: PeriodStats } | null;
  /** 2 × days points: the previous period, then the current one. */
  daily: Array<{ day: string; users: number; sessions: number }> | null;
  topEvents: Ranked[] | null;
  topScreens: Ranked[] | null;
  retention: { cohort: number; returned: number } | null;
  failed: string[];
  error?: string;
};

export type PosthogMetric = keyof PeriodStats | 'retention';

let force = false;

/** One callable round per period for every PostHog card (the function also caches 5 minutes). */
export function loadPosthog(days: Days): Promise<Posthog> {
  return cached(`ph:${days}`, () => {
    const forceRefresh = force;
    force = false;
    return callAdmin<Posthog>('adminPaywallFunnel', { days, forceRefresh });
  }, 5 * 60_000);
}

/** "PostHog'dan taze veri çek": skips both caches and reloads every PostHog card. */
export function refreshPosthog(): void {
  invalidate('ph:');
  force = true;
  setPeriod({ posthogVersion: getPeriod().posthogVersion + 1 });
}

/** Chart rows: the daily trend with the previous period as `prev_<key>`, or ranked events / screens with Turkish names. */
export function posthogRows(kind: 'activity' | 'events' | 'screens', ph: Posthog, days: number): Row[] {
  if (!ph.configured) return [];
  if (kind === 'activity') {
    const d = ph.daily ?? [];
    return d.slice(days).map((p, i) => ({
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

export function posthogKpi(metric: PosthogMetric, ph: Posthog, days: number): KpiData {
  if (!ph.configured) return { value: null, of: null, trend: null, sub: 'PostHog bağlı değil' };
  if (metric === 'retention') {
    const r = ph.retention;
    if (!r) return { value: null, of: null, trend: null, sub: 'PostHog verisi alınamadı' };
    return { value: r.cohort ? r.returned / r.cohort : null, of: null, trend: null, sub: `${fmtNumber(r.returned)} / ${fmtNumber(r.cohort)} yeni kişi geri döndü` };
  }
  const s = ph.summary;
  if (!s) return { value: null, of: null, trend: null, sub: 'PostHog verisi alınamadı' };
  const daily = ph.daily?.slice(days) ?? [];
  const spark = metric === 'sessions' ? daily.map((p) => p.sessions) : metric === 'avgSessionSeconds' ? [] : daily.map((p) => p.users);
  return {
    value: s.current[metric],
    of: null,
    trend: { current: s.current[metric], previous: s.previous[metric], spark, average: metric === 'avgDailyUsers' || metric === 'avgSessionSeconds' },
  };
}
