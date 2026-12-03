import { collection, doc, DocumentData, query, Query, Timestamp, where } from 'firebase/firestore';
import type { ChartSource, Clause, Dyn, FirestoreValue, KpiDef, Labels, LiveMetric, SeriesKey } from '../config/featureRegistry';
import { db } from '../firebase';
import { isoDaysAgo } from '../lib/format';
import type { Days } from '../lib/period';
import { aggregateOf, cached, countOf, getOne } from '../lib/reads';
import { compareRows, KpiData, periodCompare, Row } from '../lib/series';
import { loadPosthog, posthogKpi } from './posthog';

export type { Row };

export type Stats = DocumentData & {
  totals?: Record<string, number>;
  rates?: Record<string, number>;
  dist?: Record<string, Record<string, number>>;
  daily?: Record<string, Partial<Record<SeriesKey, number>>>;
};

/** Nightly summary (functions/src/admin/stats.ts): one read for every distribution and series. */
export const loadStats = () => cached('stats:latest', async () => (await getOne(doc(db, 'admin_stats', 'latest'))).data() as Stats | undefined);

function resolve(v: Clause[2]): unknown {
  if (typeof v !== 'object') return v;
  const d = v as Dyn;
  if ('isoDaysAgo' in d) return isoDaysAgo(d.isoDaysAgo);
  if ('tsDaysAgo' in d) return Timestamp.fromMillis(Date.now() - d.tsDaysAgo * 86_400_000);
  return new Date().toISOString();
}

export function liveQuery(m: LiveMetric): Query {
  return query(collection(db, m.live), ...(m.where ?? []).map(([f, op, v]) => where(f, op, resolve(v))));
}

export function evalLive(m: LiveMetric): Promise<number> {
  return cached(`live:${JSON.stringify(m)}`, async () => {
    if (m.sum) return (await aggregateOf(liveQuery(m), 'sum', m.sum)).value;
    if (m.avg) return (await aggregateOf(liveQuery(m), 'avg', m.avg)).value;
    return countOf(liveQuery(m));
  });
}

export function statAt(stats: Stats | undefined, path: string): number | null {
  let cur: unknown = stats;
  for (const part of path.split('.')) {
    if (!cur || typeof cur !== 'object') return null;
    cur = (cur as Record<string, unknown>)[part];
  }
  return typeof cur === 'number' ? cur : cur === undefined && stats ? 0 : null;
}

export async function evalValue(spec: FirestoreValue): Promise<number | null> {
  if ('live' in spec) return evalLive(spec);
  const stats = await loadStats();
  if (!stats) return null;
  if ('stat' in spec) return statAt(stats, spec.stat);
  const map = statMap(stats, spec.statSum);
  return Object.values(map).reduce((s, v) => s + v, 0);
}

/** A KPI card's number, share and period trend. Changing the period re-reads nothing from Firestore (all cached). */
export async function loadKpi(kpi: KpiDef, days: Days): Promise<KpiData> {
  const v = kpi.value;
  if ('posthog' in v) return posthogKpi(v.posthog, await loadPosthog(days), days);
  if ('period' in v) {
    const trend = periodCompare((await loadStats())?.daily, v.period, days);
    return { value: trend.current, of: null, trend };
  }
  const [value, of, stats] = await Promise.all([
    evalValue(v),
    kpi.of ? evalValue(kpi.of) : Promise.resolve(null),
    kpi.trend ? loadStats() : Promise.resolve(undefined),
  ]);
  return { value, of, trend: kpi.trend && stats ? periodCompare(stats.daily, kpi.trend, days) : null };
}

function statMap(stats: Stats | undefined, path: string): Record<string, number> {
  let cur: unknown = stats;
  for (const part of path.split('.')) cur = cur && typeof cur === 'object' ? (cur as Record<string, unknown>)[part] : undefined;
  return cur && typeof cur === 'object' ? (cur as Record<string, number>) : {};
}

// ---- chart data ------------------------------------------------------------------------------
const languageNames = new Intl.DisplayNames(['tr'], { type: 'language' });
const regionNames = new Intl.DisplayNames(['tr'], { type: 'region' });
const COMMON: Record<string, string> = { other: 'Diğer', unknown: 'Bilinmiyor' };

export function labelFor(key: string, labels?: Labels): string {
  if (COMMON[key]) return COMMON[key];
  try {
    if (labels === 'language') return languageNames.of(key) ?? key;
    if (labels === 'region') return /^[A-Z]{2}$/.test(key) ? regionNames.of(key) ?? key : key;
  } catch {
    return key;
  }
  return (labels && typeof labels === 'object' && labels[key]) || key;
}

/** Firestore chart rows; series follow the selected period (with the previous period as `prev_<key>`). */
export async function chartRows(source: ChartSource, days: Days): Promise<Row[]> {
  if ('dist' in source) {
    const stats = await loadStats();
    const map = statMap(stats, `dist.${source.dist}`);
    return Object.entries(map)
      .sort((a, b) => (a[0] === 'other' ? 1 : b[0] === 'other' ? -1 : b[1] - a[1]))
      .slice(0, source.top ?? 30)
      .map(([k, v]) => ({ label: labelFor(k, source.labels), value: v }));
  }
  if ('series' in source) {
    const stats = await loadStats();
    return compareRows(stats?.daily, source.series, days);
  }
  if ('buckets' in source) {
    const values = await Promise.all(source.buckets.map((b) => evalLive(b.value)));
    return source.buckets.map((b, i) => ({ label: b.label, value: values[i] }));
  }
  return [];
}
