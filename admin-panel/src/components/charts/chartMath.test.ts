import { describe, expect, it } from 'vitest';
import { areaPath, fmtBucket, linePath, nearestIndex, niceTicks, seriesStats, tickIndexes, valueAt } from './chartMath';

describe('chart engine maths', () => {
  it('locks the pointer onto the nearest point, clamped to the ends', () => {
    expect(nearestIndex(0, 300, 7)).toBe(0);
    expect(nearestIndex(300, 300, 7)).toBe(6);
    expect(nearestIndex(149, 300, 7)).toBe(3);
    expect(nearestIndex(74, 300, 7)).toBe(1);
    expect(nearestIndex(76, 300, 7)).toBe(2);
    expect(nearestIndex(-40, 300, 7)).toBe(0);
    expect(nearestIndex(900, 300, 7)).toBe(6);
    expect(nearestIndex(50, 300, 1)).toBe(0);
    expect(nearestIndex(50, 0, 5)).toBe(0);
  });

  it('builds round y ticks from 0 that cover the maximum; counts never get fractions', () => {
    expect(niceTicks(3)).toEqual([0, 1, 2, 3]);
    expect(niceTicks(1)).toEqual([0, 1]);
    expect(niceTicks(1234)).toEqual([0, 500, 1000, 1500]);
    expect(niceTicks(100)).toEqual([0, 25, 50, 75, 100]);
    expect(niceTicks(0)).toEqual([0, 1]);
    expect(niceTicks(0.5, 4, false)).toEqual([0, 0.2, 0.4, 0.6]);
  });

  it('picks at most 7 evenly spaced x labels, first and last included', () => {
    expect(tickIndexes(5)).toEqual([0, 1, 2, 3, 4]);
    expect(tickIndexes(30)).toEqual([0, 5, 10, 15, 19, 24, 29]);
    expect(tickIndexes(24)).toHaveLength(7);
    expect(tickIndexes(0)).toEqual([]);
  });

  it('breaks the line at missing values instead of drawing them as zero', () => {
    const x = (i: number) => i * 10;
    const y = (v: number) => 100 - v;
    expect(linePath([1, 2, null, 4], x, y)).toBe('M0.0,99.0L10.0,98.0M30.0,96.0');
    expect(areaPath([1, 2, null, 4], x, y, 100)).toBe('M0.0,100.0L0.0,99.0L10.0,98.0L10.0,100.0ZM30.0,100.0L30.0,96.0L30.0,100.0Z');
    expect(linePath([null, null], x, y)).toBe('');
    expect(valueAt({ label: 'a', v: null }, 'v')).toBeNull();
    expect(valueAt({ label: 'a', v: Number.NaN }, 'v')).toBeNull();
    expect(valueAt({ label: 'a', v: 0 }, 'v')).toBe(0);
  });

  it('summarizes a period: total, mean per bucket, first peak and low with their time', () => {
    const rows = [
      { label: '2026-11-28', value: 4 }, { label: '2026-11-29', value: 18 }, { label: '2026-11-30', value: null },
      { label: '2026-12-01', value: 2 }, { label: '2026-12-02', value: 18 },
    ];
    expect(seriesStats(rows)).toEqual({
      total: 42, avg: 10.5, max: { value: 18, label: '2026-11-29' }, min: { value: 2, label: '2026-12-01' },
    });
    expect(seriesStats([{ label: 'x', value: null }])).toEqual({ total: 0, avg: null, max: null, min: null });
  });

  it('labels day buckets as dates and minute / hour buckets as local clock times', () => {
    expect(fmtBucket('2026-11-29')).toBe('29 Kas');
    expect(fmtBucket('2026-11-29', true)).toBe('29 Kas 2026');
    const local = new Date(2026, 11, 3, 14, 0);
    expect(fmtBucket(local.toISOString())).toBe('14:00');
    expect(fmtBucket(local.toISOString(), true)).toBe('3 Ara 14:00');
    expect(fmtBucket('garbage')).toBe('garbage');
  });
});
