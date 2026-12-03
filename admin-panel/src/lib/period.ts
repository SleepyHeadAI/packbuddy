import { useSyncExternalStore } from 'react';

export type Days = 7 | 30 | 90;

/** Analytics page selection; kept for the whole session so switching pages keeps it. */
export interface Period { days: Days; compare: boolean; posthogVersion: number }

let state: Period = { days: 30, compare: true, posthogVersion: 0 };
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
