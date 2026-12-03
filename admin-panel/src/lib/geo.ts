import type { GeoCountry, GeoStats, PosthogPeriod } from '../data/posthog';

/** Location module periods (its own tabs; `365d` / `all` exist only here). */
export type GeoPeriod = Exclude<PosthogPeriod, '90d'>;
export const GEO_PERIODS: Record<GeoPeriod, { label: string; span: string }> = {
  live_30m: { label: 'Canlı (30 dk)', span: 'Son 30 dakika' },
  today_24h: { label: '1 Günlük', span: 'Son 24 saat' },
  '7d': { label: '1 Haftalık', span: 'Son 7 gün' },
  '30d': { label: '1 Aylık', span: 'Son 30 gün' },
  '365d': { label: '1 Yıllık', span: 'Son 365 gün' },
  all: { label: 'Tüm Zamanlar', span: 'Tüm zamanlar' },
};
export const isGeoPeriod = (p: string): p is GeoPeriod => p in GEO_PERIODS;

const ISO2 = /^[A-Z]{2}$/;
const regionNames = new Intl.DisplayNames(['tr'], { type: 'region' });

/** "TR" → 🇹🇷 (two regional indicator symbols); empty for anything that is not an ISO alpha-2 code. */
export const flagEmoji = (code: string) => (ISO2.test(code) ? String.fromCodePoint(...[...code].map((c) => 0x1f1e6 + c.charCodeAt(0) - 65)) : '');

/** ISO code → Turkish country name ("GB" → "Birleşik Krallık"); PostHog's raw name, then the code, if Intl has none. */
export function countryName(code: string, fallback?: string): string {
  try {
    const name = ISO2.test(code) ? regionNames.of(code) : undefined;
    if (name && name !== code) return name;
  } catch {
    // An invalid code throws a RangeError; fall through to PostHog's name.
  }
  return fallback || code;
}

const shareFmt = new Intl.NumberFormat('tr-TR', { style: 'percent', minimumFractionDigits: 1, maximumFractionDigits: 1 });
/** A percent value from the server (50 → "%50,0"). */
export const fmtShare = (pct: number) => shareFmt.format(pct / 100);

export type GeoSortKey = 'rank' | 'name' | 'users' | 'userSharePct' | 'sessions' | 'sessionSharePct' | 'lastSeenAt';
export interface RankedCountry extends GeoCountry { rank: number; trName: string }

/** Countries with their rank by active users (fixed, whatever the sort) and Turkish name. */
export const rankCountries = (geo: GeoStats): RankedCountry[] =>
  [...geo.countries].sort((a, b) => b.users - a.users || b.sessions - a.sessions)
    .map((c, i) => ({ ...c, rank: i + 1, trName: countryName(c.code, c.name) }));

export function sortCountries(rows: RankedCountry[], key: GeoSortKey, desc: boolean): RankedCountry[] {
  const value = (c: RankedCountry) => (key === 'lastSeenAt' ? Date.parse(c.lastSeenAt ?? '') || 0 : key === 'name' ? 0 : c[key]);
  const cmp = (a: RankedCountry, b: RankedCountry) => (key === 'name' ? a.trName.localeCompare(b.trName, 'tr') : value(a) - value(b));
  // Ties keep the rank order in both directions.
  return [...rows].sort((a, b) => (desc ? cmp(b, a) : cmp(a, b)) || a.rank - b.rank);
}

/** CSV / JSON report rows of the country list. */
export const geoExportRows = (rows: RankedCountry[]) => rows.map((c) => ({
  rank: c.rank, code: c.code, country: c.trName, topCities: c.topCities.join(', '), users: c.users, userSharePct: c.userSharePct,
  sessions: c.sessions, sessionSharePct: c.sessionSharePct, lastSeenAt: c.lastSeenAt ?? '',
}));
