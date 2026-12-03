import { beforeEach, describe, expect, it, vi } from 'vitest';
import { callAdmin } from '../firebase';
import { invalidate } from '../lib/reads';
import { loadPosthog, Posthog, posthogKpi, posthogRows, posthogSeries, posthogTtl, refreshPosthog } from './posthog';

vi.mock('../firebase', () => ({ callAdmin: vi.fn() }));

const ph: Posthog = {
  period: '7d',
  unit: 'day',
  days: 2,
  configured: true,
  generatedAt: '2026-12-03T10:00:00.000Z',
  steps: [{ event: 'paywall_viewed', total: 10, persons: 8 }, { event: 'purchase_started', total: 4, persons: 4 }, { event: 'purchase_completed', total: 1, persons: 1 }],
  summary: {
    current: { users: 12, sessions: 30, avgSessionSeconds: 226, avgDailyUsers: 6 },
    previous: { users: 8, sessions: 20, avgSessionSeconds: 180, avgDailyUsers: 4 },
  },
  daily: [
    { day: '2026-11-30', users: 3, sessions: 5, avgSessionSeconds: 100 }, { day: '2026-12-01', users: 5, sessions: 9, avgSessionSeconds: null },
    { day: '2026-12-02', users: 4, sessions: 11, avgSessionSeconds: 200 }, { day: '2026-12-03', users: 8, sessions: 19, avgSessionSeconds: 250 },
  ],
  topEvents: [{ name: 'Application Opened', total: 41, persons: 12 }, { name: 'custom_thing', total: 2, persons: 1 }],
  topScreens: [{ name: '/', total: 40, persons: 9 }],
  retention: { cohort: 10, returned: 4 },
  failed: [],
};

/** The today view: 2 × 24 hourly buckets (ISO UTC instants). */
const hourly: Posthog = {
  ...ph,
  period: 'today_24h',
  unit: 'hour',
  days: 0,
  summary: { current: { ...ph.summary!.current, avgDailyUsers: null }, previous: { ...ph.summary!.previous, avgDailyUsers: null } },
  daily: Array.from({ length: 48 }, (_, i) => ({
    day: new Date(Date.parse('2026-12-02T11:00:00Z') + i * 3_600_000).toISOString(), users: i, sessions: 2 * i, avgSessionSeconds: null,
  })),
};

describe('PostHog cards (mocked adminPaywallFunnel)', () => {
  beforeEach(() => {
    vi.mocked(callAdmin).mockReset();
    invalidate('ph:');
  });

  it('splits the trend into the current period and the previous one', () => {
    expect(posthogRows('activity', ph)).toEqual([
      { label: '2026-12-02', prevLabel: '2026-11-30', users: 4, sessions: 11, prev_users: 3, prev_sessions: 5 },
      { label: '2026-12-03', prevLabel: '2026-12-01', users: 8, sessions: 19, prev_users: 5, prev_sessions: 9 },
    ]);
    expect(posthogSeries('avgSessionSeconds', ph)).toEqual([
      { label: '2026-12-02', prevLabel: '2026-11-30', value: 200, prev_value: 100 },
      { label: '2026-12-03', prevLabel: '2026-12-01', value: 250, prev_value: null },
    ]);
  });

  it('puts every hour of today next to the same hour of yesterday', () => {
    const rows = posthogSeries('sessions', hourly);
    expect(rows).toHaveLength(24);
    expect(rows[0]).toEqual({ label: '2026-12-03T11:00:00.000Z', prevLabel: '2026-12-02T11:00:00.000Z', value: 48, prev_value: 0 });
    expect(rows[23]).toMatchObject({ label: '2026-12-04T10:00:00.000Z', prevLabel: '2026-12-03T10:00:00.000Z' });
    expect(posthogKpi('avgDailyUsers', hourly)).toEqual({ value: null, of: null, trend: null, sub: 'Günlük ortalama yalnızca gün bazlı dönemlerde' });
    expect(posthogKpi('users', hourly).series).toHaveLength(24);
  });

  it('shows events and screens under Turkish names, raw name kept for the hover hint', () => {
    expect(posthogRows('events', ph)).toEqual([
      { label: 'Uygulama Açıldı', raw: 'Application Opened', group: 'Uygulama', value: 41, persons: 12 },
      { label: 'Custom Thing', raw: 'custom_thing', group: '', value: 2, persons: 1 },
    ]);
    expect(posthogRows('screens', ph)[0]).toMatchObject({ label: 'Ana Kök Ekran (Eski Sürüm)', raw: '/', value: 40 });
  });

  it('turns the summary into KPI values, a real series and the detail headline', () => {
    const users = posthogKpi('users', ph);
    expect(users).toMatchObject({ value: 12, of: null, trend: { current: 12, previous: 8, average: false }, noun: 'kişi' });
    expect(users.series!.map((r) => r.value)).toEqual([4, 8]);
    // Unique people of the period, not 4 + 8.
    expect(users.total).toEqual({ label: 'Dönem toplamı (tekil kişi)', value: 12 });
    expect(posthogKpi('sessions', ph).total).toEqual({ label: 'Dönem toplamı', value: 30 });
    expect(posthogKpi('avgSessionSeconds', ph)).toMatchObject({ trend: { current: 226, previous: 180, average: true }, total: { label: 'Dönem ortalaması', value: 226 } });
    expect(posthogKpi('retention', ph)).toMatchObject({ value: 0.4, sub: '4 / 10 yeni kişi geri döndü' });
    expect(posthogKpi('retention', { ...ph, period: 'live_30m', retention: null }).sub).toBe('30 dakikalık görünümde hesaplanmaz');
    expect(posthogKpi('users', { period: '7d', days: 7, configured: false, steps: [] })).toMatchObject({ value: null, sub: 'PostHog bağlı değil' });
    expect(posthogKpi('users', { ...ph, summary: null })).toMatchObject({ value: null, sub: 'PostHog verisi alınamadı' });
  });

  it('asks the callable once per period, forces a fresh round after refresh, keeps live for 45 s only', async () => {
    vi.mocked(callAdmin).mockResolvedValue(ph);
    await Promise.all([loadPosthog('7d'), loadPosthog('7d')]);
    expect(callAdmin).toHaveBeenCalledTimes(1);
    expect(callAdmin).toHaveBeenCalledWith('adminPaywallFunnel', { period: '7d', forceRefresh: false });
    refreshPosthog();
    await loadPosthog('7d');
    expect(callAdmin).toHaveBeenLastCalledWith('adminPaywallFunnel', { period: '7d', forceRefresh: true });
    await loadPosthog('live_30m');
    expect(callAdmin).toHaveBeenLastCalledWith('adminPaywallFunnel', { period: 'live_30m', forceRefresh: false });
    expect(posthogTtl('live_30m')).toBe(45_000);
    expect(posthogTtl('today_24h')).toBe(120_000);
    expect(posthogTtl('7d')).toBe(300_000);
    expect(posthogTtl('30d')).toBe(300_000);
    expect(posthogTtl('365d')).toBe(900_000);
    expect(posthogTtl('all')).toBe(900_000);
    await loadPosthog('all');
    expect(callAdmin).toHaveBeenLastCalledWith('adminPaywallFunnel', { period: 'all', forceRefresh: false });
  });
});
