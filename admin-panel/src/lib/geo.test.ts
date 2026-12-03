import { describe, expect, it } from 'vitest';
import type { GeoStats } from '../data/posthog';
import { countryName, flagEmoji, fmtShare, GEO_PERIODS, geoExportRows, isGeoPeriod, rankCountries, sortCountries } from './geo';

const geo: GeoStats = {
  countries: [
    { code: 'GB', name: 'United Kingdom', users: 2, sessions: 9, userSharePct: 33.3, sessionSharePct: 60, lastSeenAt: '2026-12-03T10:00:00.000Z', topCities: ['London'] },
    { code: 'TR', name: 'Turkey', users: 3, sessions: 5, userSharePct: 50, sessionSharePct: 33.3, lastSeenAt: '2026-12-02T10:00:00.000Z', topCities: ['Istanbul', 'Ankara'] },
    { code: 'JP', name: 'Japan', users: 2, sessions: 1, userSharePct: 33.3, sessionSharePct: 6.7, lastSeenAt: null, topCities: [] },
  ],
  cities: [],
  totalLocatedUsers: 6,
  totalLocatedSessions: 15,
  unlocatedUsers: 1,
  unlocatedSessions: 1,
};

describe('active locations helpers', () => {
  it('names ISO country codes in Turkish, with PostHog’s name as the fallback', () => {
    expect(countryName('TR')).toBe('Türkiye');
    expect(countryName('GB')).toBe('Birleşik Krallık');
    expect(countryName('JP')).toBe('Japonya');
    expect(countryName('DE', 'Germany')).toBe('Almanya');
    expect(countryName('X1', 'Somewhere')).toBe('Somewhere');
    expect(countryName('', 'Unknown')).toBe('Unknown');
  });

  it('builds flag emoji only from alpha-2 codes', () => {
    expect(flagEmoji('TR')).toBe('🇹🇷');
    expect(flagEmoji('GB')).toBe('🇬🇧');
    expect(flagEmoji('tr')).toBe('');
    expect(flagEmoji('TUR')).toBe('');
  });

  it('formats server percents the Turkish way with one decimal', () => {
    expect(fmtShare(50)).toBe('%50,0');
    expect(fmtShare(33.3)).toBe('%33,3');
    expect(fmtShare(0)).toBe('%0,0');
  });

  it('offers the six location periods, 1 year and all time included, but not the page-only 90 days', () => {
    expect(Object.keys(GEO_PERIODS)).toEqual(['live_30m', 'today_24h', '7d', '30d', '365d', 'all']);
    expect(GEO_PERIODS['365d'].label).toBe('1 Yıllık');
    expect(GEO_PERIODS.all.label).toBe('Tüm Zamanlar');
    expect(isGeoPeriod('all')).toBe(true);
    expect(isGeoPeriod('90d')).toBe(false);
  });

  it('ranks by active users and sorts any column without losing the rank', () => {
    const ranked = rankCountries(geo);
    expect(ranked.map((c) => [c.rank, c.code, c.trName])).toEqual([[1, 'TR', 'Türkiye'], [2, 'GB', 'Birleşik Krallık'], [3, 'JP', 'Japonya']]);
    expect(sortCountries(ranked, 'sessions', true).map((c) => c.code)).toEqual(['GB', 'TR', 'JP']);
    expect(sortCountries(ranked, 'name', false).map((c) => c.trName)).toEqual(['Birleşik Krallık', 'Japonya', 'Türkiye']);
    expect(sortCountries(ranked, 'lastSeenAt', true).map((c) => c.code)).toEqual(['GB', 'TR', 'JP']);
    // Equal user counts keep the rank order in both directions.
    expect(sortCountries(ranked, 'users', true).map((c) => c.code)).toEqual(['TR', 'GB', 'JP']);
    expect(sortCountries(ranked, 'users', false).map((c) => c.code)).toEqual(['GB', 'JP', 'TR']);
  });

  it('exports one flat row per country', () => {
    expect(geoExportRows(rankCountries(geo))[0]).toEqual({
      rank: 1, code: 'TR', country: 'Türkiye', topCities: 'Istanbul, Ankara', users: 3, userSharePct: 50,
      sessions: 5, sessionSharePct: 33.3, lastSeenAt: '2026-12-02T10:00:00.000Z',
    });
  });
});
