import { Timestamp } from 'firebase/firestore';

const nf = new Intl.NumberFormat('tr-TR');
const pf = new Intl.NumberFormat('tr-TR', { style: 'percent', maximumFractionDigits: 1 });
const df = new Intl.DateTimeFormat('tr-TR', { dateStyle: 'medium', timeStyle: 'short' });

export const fmtNumber = (n: number | null | undefined) => (n === null || n === undefined || Number.isNaN(n) ? '—' : nf.format(n));

export const fmtPercent = (part: number, whole: number) => (whole > 0 ? pf.format(part / whole) : '—');

const deltaFmt = new Intl.NumberFormat('tr-TR', { style: 'percent', signDisplay: 'exceptZero', minimumFractionDigits: 1, maximumFractionDigits: 1 });
/** Period-over-period change as a signed Turkish percent: 0.25 → "+%25,0". */
export const fmtDelta = (ratio: number) => deltaFmt.format(ratio);

/** Seconds as "3 dk 46 sn" / "1 sa 5 dk". */
export function fmtDuration(seconds: number): string {
  const s = Math.round(seconds);
  if (s < 60) return `${s} sn`;
  if (s < 3600) return `${Math.floor(s / 60)} dk ${s % 60} sn`;
  return `${Math.floor(s / 3600)} sa ${Math.floor((s % 3600) / 60)} dk`;
}

const dayFmt = new Intl.DateTimeFormat('tr-TR', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'UTC' });
/** ISO day "2026-12-02" → "2 Ara 2026". */
export const fmtDay = (iso: string) => {
  const ms = Date.parse(`${iso.slice(0, 10)}T00:00:00Z`);
  return Number.isNaN(ms) ? iso : dayFmt.format(ms);
};

export function fmtBytes(bytes: number): string {
  if (!bytes) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  const i = Math.min(units.length - 1, Math.floor(Math.log(bytes) / Math.log(1024)));
  return `${(bytes / 1024 ** i).toLocaleString('tr-TR', { maximumFractionDigits: 1 })} ${units[i]}`;
}

/** App fields are ISO strings, epoch millis or Timestamps depending on the writer. */
export function toMillis(v: unknown): number {
  if (v instanceof Timestamp) return v.toMillis();
  if (typeof v === 'number') return v;
  if (typeof v === 'string') return Date.parse(v) || 0;
  if (v && typeof v === 'object' && 'seconds' in v) return Number((v as { seconds: number }).seconds) * 1000;
  return 0;
}

export const fmtDate = (v: unknown) => {
  const ms = toMillis(v);
  return ms ? df.format(ms) : '—';
};

export const str = (v: unknown) => (typeof v === 'string' ? v : v === null || v === undefined ? '' : String(v));

/** ISO cutoff N days ago (users.lastActiveAt / createdAt are ISO-8601 strings). */
export const isoDaysAgo = (days: number, now = Date.now()) => new Date(now - days * 86_400_000).toISOString();
