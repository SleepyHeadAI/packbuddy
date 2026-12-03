import { useSyncExternalStore } from 'react';

/** Same whitelist as functions/src/admin/funnel.ts `PERIODS`. */
export type PeriodKey = 'live_30m' | 'today_24h' | '7d' | '30d' | '90d';
export type Unit = 'minute' | 'hour' | 'day';

export const PERIODS: Record<PeriodKey, { label: string; unit: Unit; n: number; span: string; prev: string }> = {
  live_30m: { label: 'Canlı (30 dk)', unit: 'minute', n: 30, span: 'Son 30 dakika', prev: 'önceki 30 dakika' },
  today_24h: { label: 'Bugün (24 sa)', unit: 'hour', n: 24, span: 'Son 24 saat', prev: 'dünün aynı saatleri' },
  '7d': { label: 'Son 7 gün', unit: 'day', n: 7, span: 'Son 7 gün', prev: 'önceki 7 gün' },
  '30d': { label: 'Son 30 gün', unit: 'day', n: 30, span: 'Son 30 gün', prev: 'önceki 30 gün' },
  '90d': { label: 'Son 90 gün', unit: 'day', n: 90, span: 'Son 90 gün', prev: 'önceki 90 gün' },
};

export const UNIT_AVERAGE: Record<Unit, string> = { minute: 'Dakikalık ortalama', hour: 'Saatlik ortalama', day: 'Günlük ortalama' };

/** Length of a day period; null for the live / today views (the nightly summary has day resolution). */
export const periodDays = (p: PeriodKey): number | null => (PERIODS[p].unit === 'day' ? PERIODS[p].n : null);

/** Analytics page selection; kept for the whole session so switching pages keeps it. */
export interface Period { period: PeriodKey; compare: boolean; posthogVersion: number }

let state: Period = { period: '30d', compare: true, posthogVersion: 0 };
const listeners = new Set<() => void>();

export function setPeriod(next: Partial<Period>): void {
  state = { ...state, ...next };
  listeners.forEach((l) => l());
}

export const getPeriod = () => state;

const subscribe = (l: () => void) => {
  listeners.add(l);
  return () => {
    listeners.delete(l);
  };
};

export const usePeriod = () => useSyncExternalStore(subscribe, getPeriod);
