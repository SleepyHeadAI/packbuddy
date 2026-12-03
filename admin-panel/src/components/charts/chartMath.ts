import { useCallback, useState } from 'react';
import { fmtDay } from '../../lib/format';
import type { Row } from '../../lib/series';

/** Pure helpers of the SVG chart engine (no chart library: every pixel below is ours). */

/** Categorical slots in fixed order (dataviz reference palette, validated light + dark in styles.css). */
export const SERIES_COLORS = Array.from({ length: 8 }, (_, i) => `var(--series-${i + 1})`);

/** A finite number or null ("no data" breaks the line, it is not a zero). */
export const valueAt = (row: Row | undefined, key: string): number | null => {
  const v = row?.[key];
  return typeof v === 'number' && Number.isFinite(v) ? v : null;
};

/** Round y ticks from 0 up to at least `max` (about `count` steps); counts never get fractional ticks. */
export function niceTicks(max: number, count = 4, integer = true): number[] {
  if (!(max > 0)) return [0, 1];
  const raw = max / count;
  const mag = 10 ** Math.floor(Math.log10(raw));
  let step = [1, 2, 2.5, 5, 10].map((m) => m * mag).find((s) => s >= raw) ?? 10 * mag;
  if (integer) step = Math.max(1, Math.ceil(step));
  const top = Math.ceil(max / step - 1e-9) * step;
  return Array.from({ length: Math.round(top / step) + 1 }, (_, i) => Number((i * step).toFixed(6)));
}

/** Index of the point nearest to `x` when n points spread evenly over [0, width]. */
export function nearestIndex(x: number, width: number, n: number): number {
  if (n <= 1 || width <= 0) return 0;
  return Math.max(0, Math.min(n - 1, Math.round((x / width) * (n - 1))));
}

/** At most `max` evenly spaced indexes, first and last included. */
export function tickIndexes(n: number, max = 7): number[] {
  if (n <= max) return Array.from({ length: n }, (_, i) => i);
  const step = (n - 1) / (max - 1);
  return Array.from({ length: max }, (_, i) => Math.round(i * step));
}

/** Runs of consecutive non-null points as [index, value] pairs. */
function segments(values: Array<number | null>): Array<Array<[number, number]>> {
  const out: Array<Array<[number, number]>> = [];
  let run: Array<[number, number]> = [];
  values.forEach((v, i) => {
    if (v === null) {
      if (run.length) out.push(run);
      run = [];
    } else {
      run.push([i, v]);
    }
  });
  if (run.length) out.push(run);
  return out;
}

const pt = (x: number, y: number) => `${x.toFixed(1)},${y.toFixed(1)}`;

/** SVG line through the points; a null gap starts a new sub-path. */
export function linePath(values: Array<number | null>, x: (i: number) => number, y: (v: number) => number): string {
  return segments(values).map((s) => `M${s.map(([i, v]) => pt(x(i), y(v))).join('L')}`).join('');
}

/** Area between the line and `base`, closed per segment. */
export function areaPath(values: Array<number | null>, x: (i: number) => number, y: (v: number) => number, base: number): string {
  return segments(values)
    .map((s) => `M${pt(x(s[0][0]), base)}L${s.map(([i, v]) => pt(x(i), y(v))).join('L')}L${pt(x(s[s.length - 1][0]), base)}Z`)
    .join('');
}

export interface SeriesStats {
  total: number;
  avg: number | null;
  max: { value: number; label: string } | null;
  min: { value: number; label: string } | null;
}

/** Sum, mean per bucket and the first highest / lowest bucket of `key` (null buckets skipped). */
export function seriesStats(rows: Row[], key = 'value'): SeriesStats {
  const pts = rows.flatMap((r) => {
    const v = valueAt(r, key);
    return v === null ? [] : [{ value: v, label: r.label }];
  });
  if (!pts.length) return { total: 0, avg: null, max: null, min: null };
  const total = pts.reduce((s, p) => s + p.value, 0);
  const max = pts.reduce((a, b) => (b.value > a.value ? b : a));
  const min = pts.reduce((a, b) => (b.value < a.value ? b : a));
  return { total, avg: total / pts.length, max, min };
}

const dayShort = new Intl.DateTimeFormat('tr-TR', { day: 'numeric', month: 'short', timeZone: 'UTC' });
const clock = new Intl.DateTimeFormat('tr-TR', { hour: '2-digit', minute: '2-digit' });
const dayClock = new Intl.DateTimeFormat('tr-TR', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' });

/**
 * Bucket label: an ISO day ("2026-11-29") → "29 Kas" (long: "29 Kas 2026"); an ISO instant of a
 * minute / hour bucket → local "14:00" (long: "3 Ara 14:00").
 */
export function fmtBucket(label: string, long = false): string {
  if (/^\d{4}-\d{2}-\d{2}$/.test(label)) return long ? fmtDay(label) : dayShort.format(Date.parse(`${label}T00:00:00Z`));
  const ms = Date.parse(label);
  if (Number.isNaN(ms)) return label;
  return (long ? dayClock : clock).format(ms);
}

/**
 * Width of an element, kept current by a ResizeObserver (0 before the first layout). A callback ref,
 * so it also works when the element mounts after the first render (data arriving later).
 */
export function useWidth<T extends Element>() {
  const [width, setWidth] = useState(0);
  const ref = useCallback((el: T | null) => {
    if (!el) return;
    setWidth(el.getBoundingClientRect().width);
    const ro = new ResizeObserver(([e]) => setWidth(e.contentRect.width));
    ro.observe(el);
    return () => ro.disconnect();
  }, []);
  return [ref, width] as const;
}
