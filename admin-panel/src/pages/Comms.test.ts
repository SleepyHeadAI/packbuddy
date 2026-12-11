import { describe, expect, it, vi } from 'vitest';

vi.mock('../firebase', () => ({ db: {}, auth: {}, callAdmin: vi.fn() }));

const { APP_LANGUAGES, audienceText, isExtended, reachMetric } = await import('./Comms');

const base = { targetAudience: 'all', targetLanguage: '', targetUpcomingTrip: false, targetProGate7d: false };

describe('O10: extended broadcast audiences', () => {
  it('a plain plan audience needs no consent filter', () => {
    expect(isExtended(base)).toBe(false);
    expect(reachMetric(false, base)).toEqual({ live: 'users' });
    expect(reachMetric(true, base)).toEqual({ live: 'users', where: [['marketingNotificationsOptIn', '==', true]] });
  });

  it('language / trip / Pro-gate filters count analytics-consent users only, equality filters only', () => {
    const f = { ...base, targetLanguage: 'de', targetUpcomingTrip: true };
    expect(isExtended(f)).toBe(true);
    expect(reachMetric(true, f)).toEqual({
      live: 'users',
      where: [['marketingNotificationsOptIn', '==', true], ['legalAnalyticsConsent', '==', true], ['appLanguage', '==', 'de']],
    });
    expect(reachMetric(false, { ...base, targetProGate7d: true }).where).toEqual([['legalAnalyticsConsent', '==', true]]);
    expect(reachMetric(false, f).where!.every((c) => c[1] === '==')).toBe(true);
  });

  it('describes the audience in plain Turkish and offers the 20 app languages', () => {
    expect(audienceText({ ...base, targetAudience: 'free_only', targetProGate7d: true }))
      .toBe('Yalnızca ücretsiz · son 7 günde Pro sınırına takılanlar · yalnızca analitik rızası verenler');
    expect(APP_LANGUAGES).toHaveLength(20);
    expect(new Set(APP_LANGUAGES).size).toBe(20);
  });
});
