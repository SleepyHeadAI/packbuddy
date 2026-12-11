import { describe, expect, it } from 'vitest';
import { BreakdownRow, splitFunnel } from './funnel';

const row = (event: string, triggerSource: string, featureKey: string, persons: number): BreakdownRow => ({ event, triggerSource, featureKey, total: persons, persons });

describe('paywall funnel split (K8)', () => {
  const rows = [
    row('paywall_viewed', 'trip_limit', 'trip_limit', 10),
    row('purchase_started', 'trip_limit', 'trip_limit', 4),
    row('purchase_completed', 'trip_limit', 'trip_limit', 2),
    row('paywall_dismissed', 'trip_limit', 'trip_limit', 6),
    row('paywall_viewed', 'settings', 'none', 20),
    row('purchase_failed', 'settings', 'none', 1),
    row('purchase_cancelled', 'settings', 'none', 3),
    row('paywall_viewed', 'settings', 'trip_limit', 5),
    row('pro_gate_hit', 'settings', 'none', 99),
  ];

  it('groups by entry point, most viewed first, with the conversion rate', () => {
    expect(splitFunnel(rows, 'triggerSource')).toEqual([
      { key: 'settings', viewed: 25, started: 0, completed: 0, dismissed: 0, failed: 1, cancelled: 3, conversionPct: 0 },
      { key: 'trip_limit', viewed: 10, started: 4, completed: 2, dismissed: 6, failed: 0, cancelled: 0, conversionPct: 20 },
    ]);
  });

  it('groups by highlighted feature and ignores non-paywall events', () => {
    const byFeature = splitFunnel(rows, 'featureKey');
    expect(byFeature.map((s) => [s.key, s.viewed, s.completed])).toEqual([['none', 20, 0], ['trip_limit', 15, 2]]);
    expect(splitFunnel([row('purchase_failed', 'x', 'y', 1)], 'triggerSource')[0].conversionPct).toBeNull();
  });
});
