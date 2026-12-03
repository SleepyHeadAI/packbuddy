import type { SeriesKey } from '../config/featureRegistry';

export interface Row { label: string; [series: string]: string | number }

/** A metric over the selected period next to the same-length period before it. */
export interface Trend {
  current: number | null;
  previous: number | null;
  /** Daily values of the current period, oldest first (KPI sparkline). */
  spark: number[];
  /** Stocks and averages compare means; flows compare totals. */
  average: boolean;
}

export interface KpiData { value: number | null; of: number | null; trend: Trend | null; sub?: string }

type Daily = Record<string, Partial<Record<string, number>>> | undefined;

const DAY_MS = 86_400_000;
const STOCK: readonly SeriesKey[] = ['dau', 'wau', 'mau', 'pro'];
const isoDay = (ms: number) => new Date(ms).toISOString().slice(0, 10);

/**
 * Nightly summary points → one row per day of the current period (label = ISO day) with the value
 * of the same day one period earlier under `prev_<key>` (prevLabel = that day).
 */
export function compareRows(daily: Daily, keys: readonly string[], days: number, now = Date.now()): Row[] {
  return Array.from({ length: days }, (_, i) => {
    const cur = now - (days - 1 - i) * DAY_MS;
    const prev = cur - days * DAY_MS;
    const row: Row = { label: isoDay(cur), prevLabel: isoDay(prev) };
    for (const k of keys) {
      row[k] = daily?.[isoDay(cur)]?.[k] ?? 0;
      row[`prev_${k}`] = daily?.[isoDay(prev)]?.[k] ?? 0;
    }
    return row;
  });
}

/** Current vs previous period of a summary series: flows (signups, trips) summed, stocks averaged over the days that have a value. */
export function periodCompare(daily: Daily, key: SeriesKey, days: number, now = Date.now()): Trend {
  const average = STOCK.includes(key);
  const values = (offset: number) => Array.from({ length: days }, (_, i) => daily?.[isoDay(now - (offset + days - 1 - i) * DAY_MS)]?.[key]);
  const total = (xs: Array<number | undefined>): number | null => {
    if (!average) return xs.reduce<number>((s, v) => s + (v ?? 0), 0);
    const seen = xs.filter((v): v is number => typeof v === 'number');
    return seen.length ? seen.reduce((s, v) => s + v, 0) / seen.length : null;
  };
  const current = values(0);
  return {
    current: total(current),
    previous: total(values(days)),
    spark: average ? current.filter((v): v is number => typeof v === 'number') : current.map((v) => v ?? 0),
    average,
  };
}

/** Relative change; null when there is nothing to compare against. */
export function pctChange(current: number | null, previous: number | null): number | null {
  if (current === null || previous === null) return null;
  if (previous === 0) return current === 0 ? 0 : null;
  return (current - previous) / previous;
}
