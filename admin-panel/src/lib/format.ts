import { Timestamp } from 'firebase/firestore';

const nf = new Intl.NumberFormat('tr-TR');
const pf = new Intl.NumberFormat('tr-TR', { style: 'percent', maximumFractionDigits: 1 });
const df = new Intl.DateTimeFormat('tr-TR', { dateStyle: 'medium', timeStyle: 'short' });

export const fmtNumber = (n: number | null | undefined) => (n === null || n === undefined || Number.isNaN(n) ? '—' : nf.format(n));

export const fmtPercent = (part: number, whole: number) => (whole > 0 ? pf.format(part / whole) : '—');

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
