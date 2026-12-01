import type { SeriesKey } from '../config/featureRegistry';

export interface Row { label: string; [series: string]: string | number }

export type Bucket = 'day' | 'week' | 'month';
const STOCK: readonly SeriesKey[] = ['dau', 'wau', 'mau', 'pro'];

/** Daily summary points → rows for [days] days, grouped by [bucket]. Flows (signups, trips) are summed, stocks averaged. */
export function seriesRows(daily: Record<string, Partial<Record<SeriesKey, number>>> | undefined, keys: readonly SeriesKey[], days: number, bucket: Bucket, now = Date.now()): Row[] {
  const groups = new Map<string, { n: number; sums: Record<string, number>; seen: Record<string, number> }>();
  for (let i = days - 1; i >= 0; i--) {
    const date = new Date(now - i * 86_400_000).toISOString().slice(0, 10);
    const point = daily?.[date] ?? {};
    const d = new Date(`${date}T00:00:00Z`);
    const label = bucket === 'day' ? date.slice(5)
      : bucket === 'month' ? date.slice(0, 7)
        : new Date(d.getTime() - ((d.getUTCDay() + 6) % 7) * 86_400_000).toISOString().slice(5, 10); // week from Monday
    const g = groups.get(label) ?? { n: 0, sums: {}, seen: {} };
    g.n++;
    for (const k of keys) {
      const v = point[k];
      if (typeof v === 'number') {
        g.sums[k] = (g.sums[k] ?? 0) + v;
        g.seen[k] = (g.seen[k] ?? 0) + 1;
      }
    }
    groups.set(label, g);
  }
  return [...groups.entries()].map(([label, g]) => {
    const row: Row = { label };
    for (const k of keys) {
      if (STOCK.includes(k)) row[k] = g.seen[k] ? Math.round(g.sums[k] / g.seen[k]) : 0;
      else row[k] = g.sums[k] ?? 0;
    }
    return row;
  });
}
