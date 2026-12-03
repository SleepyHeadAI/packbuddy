import { beforeEach, describe, expect, it, vi } from 'vitest';
import { callAdmin } from '../firebase';
import { loadPosthog, Posthog, posthogKpi, posthogRows, refreshPosthog } from './posthog';

vi.mock('../firebase', () => ({ callAdmin: vi.fn() }));

const ph: Posthog = {
  days: 2,
  configured: true,
  generatedAt: '2026-12-03T10:00:00.000Z',
  steps: [{ event: 'paywall_viewed', total: 10, persons: 8 }, { event: 'purchase_started', total: 4, persons: 4 }, { event: 'purchase_completed', total: 1, persons: 1 }],
  summary: {
    current: { users: 12, sessions: 30, avgSessionSeconds: 226, avgDailyUsers: 6 },
    previous: { users: 8, sessions: 20, avgSessionSeconds: 180, avgDailyUsers: 4 },
  },
  daily: [
    { day: '2026-11-30', users: 3, sessions: 5 }, { day: '2026-12-01', users: 5, sessions: 9 },
    { day: '2026-12-02', users: 4, sessions: 11 }, { day: '2026-12-03', users: 8, sessions: 19 },
  ],
  topEvents: [{ name: 'Application Opened', total: 41, persons: 12 }, { name: 'custom_thing', total: 2, persons: 1 }],
  topScreens: [{ name: '/', total: 40, persons: 9 }],
  retention: { cohort: 10, returned: 4 },
  failed: [],
};

describe('PostHog cards (mocked adminPaywallFunnel)', () => {
  beforeEach(() => vi.mocked(callAdmin).mockReset());

  it('splits the daily trend into the current period and the previous one', () => {
    expect(posthogRows('activity', ph, 2)).toEqual([
      { label: '2026-12-02', prevLabel: '2026-11-30', users: 4, sessions: 11, prev_users: 3, prev_sessions: 5 },
      { label: '2026-12-03', prevLabel: '2026-12-01', users: 8, sessions: 19, prev_users: 5, prev_sessions: 9 },
    ]);
  });

  it('shows events and screens under Turkish names, raw name kept for the hover hint', () => {
    expect(posthogRows('events', ph, 2)).toEqual([
      { label: 'Uygulama Açılışı', raw: 'Application Opened', group: 'Uygulama', value: 41, persons: 12 },
      { label: 'custom_thing', raw: 'custom_thing', group: '', value: 2, persons: 1 },
    ]);
    expect(posthogRows('screens', ph, 2)[0]).toMatchObject({ label: 'Ana Ekran', raw: '/', value: 40 });
  });

  it('turns the summary into KPI values with a previous-period trend', () => {
    expect(posthogKpi('users', ph, 2)).toEqual({ value: 12, of: null, trend: { current: 12, previous: 8, spark: [4, 8], average: false } });
    expect(posthogKpi('avgSessionSeconds', ph, 2).trend).toEqual({ current: 226, previous: 180, spark: [], average: true });
    expect(posthogKpi('retention', ph, 2)).toMatchObject({ value: 0.4, sub: '4 / 10 yeni kişi geri döndü' });
    expect(posthogKpi('users', { days: 2, configured: false, steps: [] }, 2)).toMatchObject({ value: null, sub: 'PostHog bağlı değil' });
    expect(posthogKpi('users', { ...ph, summary: null }, 2)).toMatchObject({ value: null, sub: 'PostHog verisi alınamadı' });
  });

  it('asks the callable once per period and forces a fresh PostHog round after refresh', async () => {
    vi.mocked(callAdmin).mockResolvedValue(ph);
    await Promise.all([loadPosthog(7), loadPosthog(7)]);
    expect(callAdmin).toHaveBeenCalledTimes(1);
    expect(callAdmin).toHaveBeenCalledWith('adminPaywallFunnel', { days: 7, forceRefresh: false });
    refreshPosthog();
    await loadPosthog(7);
    expect(callAdmin).toHaveBeenLastCalledWith('adminPaywallFunnel', { days: 7, forceRefresh: true });
    await loadPosthog(30);
    expect(callAdmin).toHaveBeenLastCalledWith('adminPaywallFunnel', { days: 30, forceRefresh: false });
  });
});
