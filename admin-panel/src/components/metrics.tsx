import { Fragment, useState } from 'react';
import { Area, AreaChart, CartesianGrid, ComposedChart, Line, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { ChartDef, ChartSource, KpiDef } from '../config/featureRegistry';
import { chartRows, loadKpi, Row } from '../data/metrics';
import { loadPosthog, Posthog, posthogRows } from '../data/posthog';
import { EVENT_GROUPS } from '../lib/eventLabels';
import { exportRows } from '../lib/export';
import { fmtBytes, fmtDay, fmtDelta, fmtDuration, fmtNumber, fmtPercent } from '../lib/format';
import { Days, usePeriod } from '../lib/period';
import { useAsync } from '../lib/reads';
import { pctChange } from '../lib/series';
import { ErrorNotice, Icon, InfoTip } from './ui';

/** Categorical slots in fixed order (dataviz reference palette, validated light + dark in styles.css). */
const SERIES_COLORS = Array.from({ length: 8 }, (_, i) => `var(--series-${i + 1})`);
const OTHER_COLOR = 'var(--ink-3)';
const SERIES_NAMES: Record<string, string> = {
  signups: 'Yeni kayıt', trips: 'Seyahat', dau: 'Günlük aktif (DAU)', wau: 'Haftalık aktif (WAU)', mau: 'Aylık aktif (MAU)', pro: 'Pro',
  users: 'Aktif kullanıcı', sessions: 'Oturum', value: 'Adet', persons: 'Kişi',
};
const MAX_TICKS = 7;
const MAX_RANKED = 12;

export const SOURCE = {
  live: 'Kaynak: Firestore (Tüm kullanıcıların %100 kesin verisi)',
  summary: 'Kaynak: Firestore gece özeti (Tüm kullanıcıların %100 kesin verisi · her gece 03:30’da güncellenir)',
  consent: 'Kaynak: Firestore gece özeti (yalnızca analitik onayı veren kullanıcılar)',
  posthog: 'Kaynak: PostHog (Analitik onayı veren kullanıcılar)',
};

type Format = NonNullable<KpiDef['format']>;

function formatValue(v: number, format: Format = 'number') {
  switch (format) {
    case 'bytes': return fmtBytes(v);
    case 'decimal': return v.toLocaleString('tr-TR', { maximumFractionDigits: 1 });
    case 'duration': return fmtDuration(v);
    case 'percent': return fmtPercent(v, 1);
    default: return fmtNumber(v);
  }
}

const kpiSource = (kpi: KpiDef) =>
  'posthog' in kpi.value ? SOURCE.posthog : 'live' in kpi.value ? SOURCE.live : SOURCE.summary;

/** Smooth trend line along the card's bottom edge. */
function Spark({ id, values }: { id: string; values: number[] }) {
  if (values.length < 2) return null;
  return (
    <div className="spark" aria-hidden="true">
      <ResponsiveContainer width="100%" height={40}>
        <AreaChart data={values.map((v, i) => ({ i, v }))} margin={{ top: 4, right: 0, bottom: 0, left: 0 }}>
          <defs>
            <linearGradient id={`spark-${id}`} x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" style={{ stopColor: 'var(--series-1)', stopOpacity: 0.22 }} />
              <stop offset="100%" style={{ stopColor: 'var(--series-1)', stopOpacity: 0 }} />
            </linearGradient>
          </defs>
          <YAxis hide domain={['dataMin', 'dataMax']} />
          <Area type="monotone" dataKey="v" stroke="var(--series-1)" strokeWidth={1.5} fill={`url(#spark-${id})`} dot={false} isAnimationActive={false} />
        </AreaChart>
      </ResponsiveContainer>
    </div>
  );
}

export function KpiCard({ kpi }: { kpi: KpiDef }) {
  const { days, compare, posthogVersion } = usePeriod();
  const { data, error, loading } = useAsync(() => loadKpi(kpi, days), [kpi.id, days, posthogVersion]);
  const t = data?.trend;
  const change = t ? pctChange(t.current, t.previous) : null;
  const trendFormat: Format = kpi.format ?? (t?.average ? 'decimal' : 'number');
  const share = data && kpi.of && data.value !== null && data.of ? `Oran: ${fmtPercent(data.value, data.of)} (toplam ${fmtNumber(data.of)})` : '';
  const explain = t && t.current !== null && t.previous !== null
    ? `Son ${days} gün: ${formatValue(t.current, trendFormat)} · önceki ${days} gün: ${formatValue(t.previous, trendFormat)} (${t.average ? 'günlük ortalama' : 'toplam'})`
    : undefined;
  return (
    <div className="card kpi">
      <div className="kpi-top">
        <span className="label">{kpi.label}{kpi.hint && <InfoTip text={kpi.hint} label={kpi.label} />}</span>
      </div>
      <div className="kpi-main">
        <span className="value">
          {loading && !data ? <span className="skeleton" /> : data?.value === null || data?.value === undefined ? '—' : formatValue(data.value, kpi.format)}
        </span>
        {compare && change !== null && (
          <span className={`delta${change > 0 ? ' up' : change < 0 ? ' down' : ''}`} title={explain} aria-label={`Önceki döneme göre ${fmtDelta(change)}`}>{fmtDelta(change)}</span>
        )}
      </div>
      <div className="sub" title={explain}>
        {error ? 'Okunamadı' : compare && t && t.previous !== null
          ? `Önceki ${days} güne göre${t.average ? ' (ort.)' : ''}: ${formatValue(t.previous, trendFormat)}`
          : data?.sub ?? share}
      </div>
      {compare && t && t.previous !== null && (data?.sub || share) && <div className="sub">{data?.sub ?? share}</div>}
      <div className="src">{kpiSource(kpi)}</div>
      {t && <Spark id={kpi.id} values={t.spark} />}
    </div>
  );
}

// ---- time series ---------------------------------------------------------------------------
const shortFmt = new Intl.DateTimeFormat('tr-TR', { day: 'numeric', month: 'short', timeZone: 'UTC' });
const compact = new Intl.NumberFormat('tr-TR', { notation: 'compact', maximumFractionDigits: 1 });
const shortDay = (iso: string) => {
  const ms = Date.parse(`${iso}T00:00:00Z`);
  return Number.isNaN(ms) ? iso : shortFmt.format(ms);
};

/** At most MAX_TICKS evenly spaced x labels, first and last included. */
function pickTicks(rows: Row[]): string[] {
  if (rows.length <= MAX_TICKS) return rows.map((r) => r.label);
  const step = (rows.length - 1) / (MAX_TICKS - 1);
  return Array.from({ length: MAX_TICKS }, (_, i) => rows[Math.round(i * step)].label);
}

/** Hover: every series on that day and, when comparing, the same day of the previous period. */
function Tip({ active, payload, keys, compare }: { active?: boolean; payload?: ReadonlyArray<{ payload?: Row }>; keys: string[]; compare: boolean }) {
  const row = payload?.[0]?.payload;
  if (!active || !row) return null;
  return (
    <div className="chart-tip">
      <div className="tl">{fmtDay(row.label)}</div>
      {keys.map((k, i) => (
        <Fragment key={k}>
          <div className="tr"><span className="swatch" style={{ background: SERIES_COLORS[i] }} />{SERIES_NAMES[k] ?? k}<b>{fmtNumber(Number(row[k]))}</b></div>
          {compare && (
            <div className="tr prev">
              <span className="swatch dashed" style={{ borderColor: SERIES_COLORS[i] }} />Önceki · {fmtDay(String(row.prevLabel))}<b>{fmtNumber(Number(row[`prev_${k}`]))}</b>
            </div>
          )}
        </Fragment>
      ))}
    </div>
  );
}

const axis = { stroke: 'var(--axis)', tick: { fill: 'var(--chart-ink)', fontSize: 12 }, tickLine: false };

function TimeSeries({ id, rows, keys, compare }: { id: string; rows: Row[]; keys: string[]; compare: boolean }) {
  const dots = rows.length <= 31;
  return (
    <ResponsiveContainer width="100%" height={280}>
      <ComposedChart data={rows} margin={{ left: 0, right: 20, top: 8, bottom: 0 }}>
        <defs>
          {keys.map((k, i) => (
            <linearGradient key={k} id={`grad-${id}-${k}`} x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" style={{ stopColor: SERIES_COLORS[i], stopOpacity: keys.length > 1 ? 0.12 : 0.26 }} />
              <stop offset="100%" style={{ stopColor: SERIES_COLORS[i], stopOpacity: 0 }} />
            </linearGradient>
          ))}
        </defs>
        <CartesianGrid vertical={false} stroke="var(--grid)" />
        <XAxis dataKey="label" {...axis} ticks={pickTicks(rows)} interval={0} tickFormatter={shortDay} tickMargin={8} />
        <YAxis {...axis} axisLine={false} width={48} allowDecimals={false} tickFormatter={(v: number) => (v >= 10_000 ? compact.format(v) : fmtNumber(v))} />
        <Tooltip content={<Tip keys={keys} compare={compare} />} cursor={{ stroke: 'var(--axis)', strokeDasharray: '4 4' }} />
        {compare && keys.map((k, i) => (
          <Line key={`prev_${k}`} type="monotone" dataKey={`prev_${k}`} stroke={SERIES_COLORS[i]} strokeOpacity={0.5} strokeWidth={1.5}
            strokeDasharray="5 4" dot={false} activeDot={false} isAnimationActive={false} />
        ))}
        {keys.map((k, i) => (
          <Area key={k} type="monotone" dataKey={k} stroke={SERIES_COLORS[i]} strokeWidth={2.5} fill={`url(#grad-${id}-${k})`}
            dot={dots ? { r: 2.5, strokeWidth: 0, fill: SERIES_COLORS[i] } : false}
            activeDot={{ r: 4.5, strokeWidth: 2, stroke: 'var(--surface)', fill: SERIES_COLORS[i] }} isAnimationActive={false} />
        ))}
      </ComposedChart>
    </ResponsiveContainer>
  );
}

// ---- bars ------------------------------------------------------------------------------------
/** Category rows as label · bar · count (share of the listed total). */
function Distribution({ rows }: { rows: Row[] }) {
  const total = rows.reduce((s, r) => s + Number(r.value), 0);
  return (
    <ul className="dist">
      {rows.map((r, i) => {
        const v = Number(r.value);
        return (
          <li key={`${r.label}-${i}`}>
            <span className="lbl" title={r.label}>{r.label}</span>
            <span className="track"><span className="fill" style={{ width: `${total ? (v / total) * 100 : 0}%`, minWidth: v ? 4 : 0 }} /></span>
            <span className="val"><b>{fmtNumber(v)}</b>({fmtPercent(v, total)})</span>
          </li>
        );
      })}
    </ul>
  );
}

const groupColor = (group: unknown) => {
  const i = EVENT_GROUPS.indexOf(group as (typeof EVENT_GROUPS)[number]);
  return i < 0 ? OTHER_COLOR : SERIES_COLORS[i];
};

/** PostHog-style "most used" list: Turkish name, bar coloured by feature area, exact count and share. */
function RankedBars({ rows, grouped }: { rows: Row[]; grouped: boolean }) {
  const shown = rows.slice(0, MAX_RANKED);
  const total = rows.reduce((s, r) => s + Number(r.value), 0);
  const max = Math.max(1, ...shown.map((r) => Number(r.value)));
  const groups = grouped ? EVENT_GROUPS.filter((g) => shown.some((r) => r.group === g)) : [];
  return (
    <>
      {groups.length > 0 && (
        <div className="legend">
          {groups.map((g) => <span key={g}><i className="swatch" style={{ background: groupColor(g) }} />{g}</span>)}
          {shown.some((r) => !r.group) && <span><i className="swatch" style={{ background: OTHER_COLOR }} />Diğer</span>}
        </div>
      )}
      <ul className="dist ranked">
        {shown.map((r) => {
          const v = Number(r.value);
          return (
            <li key={String(r.raw)}>
              <span className="lbl" title={`Teknik ad: ${r.raw}`}>{r.label}</span>
              <span className="track"><span className="fill" style={{ width: `${(v / max) * 100}%`, minWidth: v ? 4 : 0, background: grouped ? groupColor(r.group) : undefined }} /></span>
              <span className="val"><b>{fmtNumber(v)}</b>({fmtPercent(v, total)})</span>
            </li>
          );
        })}
      </ul>
      {rows.length > shown.length && <p className="muted small">İlk {MAX_RANKED} gösteriliyor · toplam {fmtNumber(rows.length)} farklı kayıt (tamamı Tablo görünümünde).</p>}
    </>
  );
}

function DataTable({ rows, keys, dates, compare }: { rows: Row[]; keys: string[]; dates: boolean; compare: boolean }) {
  const cols = dates && compare ? keys.flatMap((k) => [k, `prev_${k}`]) : keys;
  const name = (k: string) => (k.startsWith('prev_') ? `${SERIES_NAMES[k.slice(5)] ?? k} (önceki dönem)` : SERIES_NAMES[k] ?? 'Değer');
  return (
    <div className="table-wrap" style={{ maxHeight: 340 }}>
      <table>
        <thead><tr><th>{dates ? 'Tarih' : 'Ad'}</th>{cols.map((k) => <th key={k} className="num">{name(k)}</th>)}</tr></thead>
        <tbody>
          {rows.map((r, i) => (
            <tr key={`${r.label}-${i}`}>
              <td title={r.raw ? `Teknik ad: ${r.raw}` : undefined}>{dates ? fmtDay(r.label) : r.label}</td>
              {cols.map((k) => <td key={k} className="num">{fmtNumber(Number(r[k]))}</td>)}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

const STEP_NAMES: Record<string, string> = { paywall_viewed: 'Pro ekranını gördü', purchase_started: 'Satın almayı başlattı', purchase_completed: 'Satın almayı tamamladı' };

function Funnel({ steps }: { steps: Array<{ event: string; persons: number }> }) {
  const top = steps[0]?.persons || 0;
  const dashboard = import.meta.env.VITE_POSTHOG_DASHBOARD_URL;
  return (
    <div className="stack">
      <ul className="dist funnel">
        {steps.map((s, i) => (
          <li key={s.event}>
            <span className="lbl" title={`Teknik ad: ${s.event}`}>{i + 1}. {STEP_NAMES[s.event] ?? s.event}</span>
            <span className="track"><span className="fill" style={{ width: `${top ? (s.persons / top) * 100 : 0}%`, minWidth: s.persons ? 4 : 0 }} /></span>
            <span className="val"><b>{fmtNumber(s.persons)}</b>kişi{i > 0 && ` · önceki adımın ${fmtPercent(s.persons, steps[i - 1].persons)}`}</span>
          </li>
        ))}
      </ul>
      <div className="row spread">
        <p className="muted small">Toplam dönüşüm (Pro ekranını görme → satın alma): <b className="num">{fmtPercent(steps[2]?.persons ?? 0, top)}</b></p>
        {dashboard && <a href={dashboard} target="_blank" rel="noreferrer noopener" className="small">PostHog panosunda aç ↗</a>}
      </div>
    </div>
  );
}

// ---- chart card --------------------------------------------------------------------------------
interface ChartData { rows: Row[]; ph?: Posthog }

async function loadChart(source: ChartSource, days: Days): Promise<ChartData> {
  if ('posthog' in source || 'funnel' in source) {
    const ph = await loadPosthog(days);
    return { ph, rows: 'posthog' in source ? posthogRows(source.posthog, ph, days) : [] };
  }
  return { rows: await chartRows(source, days) };
}

function chartSource(chart: ChartDef) {
  const s = chart.source;
  if ('posthog' in s || 'funnel' in s) return SOURCE.posthog;
  if ('buckets' in s) return SOURCE.live;
  return chart.consentOnly ? SOURCE.consent : SOURCE.summary;
}

/** PostHog parts that feed each chart (`failed` in the callable answer). */
const PH_PART: Record<string, string> = { activity: 'daily', events: 'events', screens: 'screens', funnel: 'events' };

export function ChartCard({ chart }: { chart: ChartDef }) {
  const { days, compare, posthogVersion } = usePeriod();
  const [asTable, setAsTable] = useState(false);
  const src = chart.source;
  const isPh = 'posthog' in src || 'funnel' in src;
  const { data, error, loading } = useAsync(() => loadChart(src, days), [chart.id, days, isPh ? posthogVersion : 0]);
  const rows = data?.rows ?? [];
  const timeline = 'series' in src || ('posthog' in src && src.posthog === 'activity');
  const ranked = 'posthog' in src && src.posthog !== 'activity';
  const keys = 'series' in src ? [...src.series] : timeline ? ['users', 'sessions'] : ranked ? ['value', 'persons'] : ['value'];
  const valueKeys = timeline && compare ? keys.flatMap((k) => [k, `prev_${k}`]) : keys;
  const empty = rows.every((r) => valueKeys.every((k) => !Number(r[k])));
  const ph = data?.ph;
  const part = 'posthog' in src ? PH_PART[src.posthog] : 'funnel' in src ? PH_PART.funnel : '';
  const tableable = !('funnel' in src);

  let body;
  if (error) body = <ErrorNotice error={error} />;
  else if (loading && !data) body = <span className="skeleton" style={{ width: '100%', height: timeline ? 280 : 144 }} />;
  else if (ph && !ph.configured) body = <p className="empty">PostHog bağlı değil. Kurulum adımı sayfanın üstündeki PostHog kutusunda.</p>;
  else if (ph?.failed.includes(part)) body = <p className="empty">Bu veri PostHog’dan alınamadı. “PostHog’dan taze veri çek” ile yeniden deneyin.</p>;
  else if ('funnel' in src) body = ph?.steps.length ? <Funnel steps={ph.steps} /> : <p className="empty">Huni verisi yok.</p>;
  else if (empty) body = <p className="empty">{isPh ? `Son ${days} günde PostHog’a bu türde veri gelmemiş.` : 'Henüz veri yok. Özet her gece 03:30’da (TR) yenilenir; Bakım → “Analitik özeti üret”.'}</p>;
  else if (asTable) body = <DataTable rows={rows} keys={keys} dates={timeline} compare={compare} />;
  else if (ranked) body = <RankedBars rows={rows} grouped={src.posthog === 'events'} />;
  else if (!timeline) body = <Distribution rows={rows} />;
  else body = <TimeSeries id={chart.id} rows={rows} keys={keys} compare={compare} />;

  return (
    <section className={`card chart${chart.wide ? ' wide' : ''}`} aria-label={chart.title}>
      <div className="card-head">
        <div>
          <h3>{chart.title}{chart.hint && <InfoTip text={chart.hint} label={chart.title} />}</h3>
          {(chart.subtitle || timeline) && <p>{[chart.subtitle, timeline ? `Son ${days} gün` : ''].filter(Boolean).join(' · ')}</p>}
        </div>
        {tableable && (
          <div className="row">
            <button className="btn sm" aria-pressed={asTable} onClick={() => setAsTable(!asTable)}><Icon name="table" />Tablo</button>
            <button className="btn sm" onClick={() => exportRows(chart.id, rows, 'csv')} disabled={!rows.length}><Icon name="download" />CSV</button>
            <button className="btn sm" onClick={() => exportRows(chart.id, rows, 'json')} disabled={!rows.length}><Icon name="download" />JSON</button>
          </div>
        )}
      </div>
      {timeline && !asTable && (keys.length > 1 || compare) && (
        <div className="legend">
          {keys.map((k, i) => <span key={k}><i className="swatch" style={{ background: SERIES_COLORS[i] }} />{SERIES_NAMES[k] ?? k}</span>)}
          {compare && <span><i className="swatch dashed" />Önceki {days} gün (kesikli)</span>}
        </div>
      )}
      {body}
      <p className="src">{chartSource(chart)}</p>
    </section>
  );
}
