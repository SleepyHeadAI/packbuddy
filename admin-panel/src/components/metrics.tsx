import { useState } from 'react';
import { Area, AreaChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { ChartDef, KpiDef, SeriesKey } from '../config/featureRegistry';
import { Bucket, chartRows, evalValue, Row } from '../data/metrics';
import { callAdmin } from '../firebase';
import { exportRows } from '../lib/export';
import { fmtBytes, fmtNumber, fmtPercent } from '../lib/format';
import { cached, useAsync } from '../lib/reads';
import { ErrorNotice, Icon, Seg } from './ui';

const SERIES_COLORS = ['var(--series-1)', 'var(--series-2)', 'var(--series-3)'];
const SERIES_NAMES: Record<SeriesKey, string> = { signups: 'Yeni kayıt', trips: 'Seyahat', dau: 'DAU', wau: 'WAU', mau: 'MAU', pro: 'Pro' };
const MAX_TICKS = 7;

function formatValue(v: number, format: KpiDef['format']) {
  if (format === 'bytes') return fmtBytes(v);
  if (format === 'decimal') return v.toLocaleString('tr-TR', { maximumFractionDigits: 1 });
  return fmtNumber(v);
}

export function KpiCard({ kpi }: { kpi: KpiDef }) {
  const { data, error, loading } = useAsync(async () => {
    const [value, of] = await Promise.all([evalValue(kpi.value), kpi.of ? evalValue(kpi.of) : Promise.resolve(null)]);
    return { value, of };
  }, [kpi.id]);
  const live = 'live' in kpi.value;
  return (
    <div className="card kpi" title={kpi.hint}>
      <div className="kpi-top">
        <span className="label">{kpi.label}</span>
        <span className={`badge source${live ? ' success dot' : ''}`}>{live ? 'Canlı' : 'Özet'}</span>
      </div>
      <div className="value">
        {loading && !data ? <span className="skeleton" /> : data?.value === null || data?.value === undefined ? '—' : formatValue(data.value, kpi.format)}
      </div>
      <div className="sub">
        {data && kpi.of && data.value !== null && data.of ? `${fmtPercent(data.value, data.of)} / ${fmtNumber(data.of)}` : error ? 'okunamadı' : ' '}
      </div>
    </div>
  );
}

// ---- time series ---------------------------------------------------------------------------
const dayFmt = new Intl.DateTimeFormat('tr-TR', { day: 'numeric', month: 'short', timeZone: 'UTC' });
const monthFmt = new Intl.DateTimeFormat('tr-TR', { month: 'short', year: 'numeric', timeZone: 'UTC' });
const compact = new Intl.NumberFormat('tr-TR', { notation: 'compact', maximumFractionDigits: 1 });

/** Series labels are 'MM-DD' (day / week start) or 'YYYY-MM' (month), see lib/series.ts. */
function prettyLabel(label: string): string {
  const month = /^(\d{4})-(\d{2})$/.exec(label);
  if (month) return monthFmt.format(Date.UTC(Number(month[1]), Number(month[2]) - 1, 1));
  const day = /^(\d{2})-(\d{2})$/.exec(label);
  if (day) return dayFmt.format(Date.UTC(2000, Number(day[1]) - 1, Number(day[2]))); // leap year: 02-29 stays valid
  return label;
}

/** At most MAX_TICKS evenly spaced x labels, first and last included. */
function pickTicks(rows: Row[]): string[] {
  if (rows.length <= MAX_TICKS) return rows.map((r) => r.label);
  const step = (rows.length - 1) / (MAX_TICKS - 1);
  return Array.from({ length: MAX_TICKS }, (_, i) => rows[Math.round(i * step)].label);
}

function Tip({ active, payload, label, bucket, keys }: {
  active?: boolean; payload?: Array<{ name?: string; value?: number; dataKey?: string | number }>; label?: string | number; bucket: Bucket; keys: string[];
}) {
  if (!active || !payload?.length) return null;
  return (
    <div className="chart-tip">
      <div className="tl">{prettyLabel(String(label))}{bucket === 'week' ? ' haftası' : ''}</div>
      {payload.map((p) => (
        <div key={p.name} className="tr">
          <span className="swatch" style={{ background: SERIES_COLORS[keys.indexOf(String(p.dataKey))] }} />{p.name}<b>{fmtNumber(p.value ?? 0)}</b>
        </div>
      ))}
    </div>
  );
}

const axis = { stroke: 'var(--axis)', tick: { fill: 'var(--chart-ink)', fontSize: 12 }, tickLine: false };

function TimeSeries({ id, rows, keys, bucket }: { id: string; rows: Row[]; keys: string[]; bucket: Bucket }) {
  const dots = rows.length <= 45;
  return (
    <ResponsiveContainer width="100%" height={280}>
      <AreaChart data={rows} margin={{ left: 0, right: 20, top: 8, bottom: 0 }}>
        <defs>
          {keys.map((k, i) => (
            <linearGradient key={k} id={`grad-${id}-${k}`} x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" style={{ stopColor: SERIES_COLORS[i], stopOpacity: keys.length > 1 ? 0.14 : 0.28 }} />
              <stop offset="100%" style={{ stopColor: SERIES_COLORS[i], stopOpacity: 0 }} />
            </linearGradient>
          ))}
        </defs>
        <CartesianGrid vertical={false} stroke="var(--grid)" />
        <XAxis dataKey="label" {...axis} ticks={pickTicks(rows)} interval={0} tickFormatter={prettyLabel} tickMargin={8} />
        <YAxis {...axis} axisLine={false} width={48} allowDecimals={false} tickFormatter={(v: number) => (v >= 10_000 ? compact.format(v) : fmtNumber(v))} />
        <Tooltip content={<Tip bucket={bucket} keys={keys} />} cursor={{ stroke: 'var(--axis)', strokeDasharray: '4 4' }} />
        {keys.map((k, i) => (
          <Area key={k} type="monotone" dataKey={k} name={SERIES_NAMES[k as SeriesKey]} stroke={SERIES_COLORS[i]} strokeWidth={2}
            fill={`url(#grad-${id}-${k})`} dot={dots ? { r: 2.5, strokeWidth: 0, fill: SERIES_COLORS[i] } : false}
            activeDot={{ r: 4.5, strokeWidth: 2, stroke: 'var(--surface)', fill: SERIES_COLORS[i] }} isAnimationActive={false} />
        ))}
      </AreaChart>
    </ResponsiveContainer>
  );
}

// ---- distributions -------------------------------------------------------------------------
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

function DataTable({ rows, keys, dates }: { rows: Row[]; keys: string[]; dates: boolean }) {
  return (
    <div className="table-wrap" style={{ maxHeight: 340 }}>
      <table>
        <thead><tr><th>{dates ? 'Tarih' : 'Kategori'}</th>{keys.map((k) => <th key={k} className="num">{SERIES_NAMES[k as SeriesKey] ?? 'Değer'}</th>)}</tr></thead>
        <tbody>{rows.map((r, i) => <tr key={`${r.label}-${i}`}><td>{dates ? prettyLabel(r.label) : r.label}</td>{keys.map((k) => <td key={k} className="num">{fmtNumber(Number(r[k]))}</td>)}</tr>)}</tbody>
      </table>
    </div>
  );
}

function Funnel() {
  const [days, setDays] = useState<'7' | '30' | '90'>('30');
  const { data, error, loading } = useAsync(
    () => cached(`funnel:${days}`, () => callAdmin<{ configured?: boolean; steps: Array<{ event: string; total: number; persons: number }> }>('adminPaywallFunnel', { days: Number(days) })),
    [days],
  );
  const names: Record<string, string> = { paywall_viewed: 'Paywall görüntüleme', purchase_started: 'Satın alma başlatma', purchase_completed: 'Satın alma tamamlama' };
  const top = data?.steps[0]?.persons || 0;
  const dashboard = import.meta.env.VITE_POSTHOG_DASHBOARD_URL;
  return (
    <div className="stack">
      <div className="row spread">
        <Seg label="Dönem" value={days} onChange={setDays} options={[['7', '7 gün'], ['30', '30 gün'], ['90', '90 gün']]} />
        {dashboard && <a href={dashboard} target="_blank" rel="noreferrer noopener" className="small">PostHog panosu ↗</a>}
      </div>
      {error ? <ErrorNotice error={error} /> : loading && !data ? <span className="skeleton" style={{ width: '100%', height: 108 }} /> : data?.configured === false ? (
        <div className="notice" role="status">PostHog API anahtarı henüz yapılandırılmadı. Huniyi açmak için <code>POSTHOG_PERSONAL_API_KEY</code> secret'ını ve <code>POSTHOG_PROJECT_ID</code> değerini ayarlayın.</div>
      ) : (
        <>
          <ul className="dist">
            {data?.steps.map((s, i) => (
              <li key={s.event}>
                <span className="lbl">{names[s.event] ?? s.event}</span>
                <span className="track"><span className="fill" style={{ width: `${top ? (s.persons / top) * 100 : 0}%`, minWidth: s.persons ? 4 : 0 }} /></span>
                <span className="val"><b>{fmtNumber(s.persons)}</b>kişi{i > 0 && ` · ${fmtPercent(s.persons, data.steps[i - 1].persons)} adım`}</span>
              </li>
            ))}
          </ul>
          {data && <p className="muted small">Toplam dönüşüm (görüntüleme → tamamlama): <b className="num">{fmtPercent(data.steps[2].persons, data.steps[0].persons)}</b></p>}
        </>
      )}
    </div>
  );
}

export function ChartCard({ chart }: { chart: ChartDef }) {
  const [bucket, setBucket] = useState<Bucket>('day');
  const [asTable, setAsTable] = useState(false);
  const isFunnel = 'funnel' in chart.source;
  const { data: rows = [], error, loading } = useAsync(() => (isFunnel ? Promise.resolve([]) : chartRows(chart.source, bucket)), [chart.id, bucket]);
  const keys = 'series' in chart.source ? [...chart.source.series] : ['value'];
  const empty = !loading && !error && rows.every((r) => keys.every((k) => !Number(r[k])));
  const dist = chart.kind === 'bar';

  let body;
  if (isFunnel) body = <Funnel />;
  else if (error) body = <ErrorNotice error={error} />;
  else if (loading && !rows.length) body = <span className="skeleton" style={{ width: '100%', height: dist ? 144 : 280 }} />;
  else if (empty) body = <p className="empty">Henüz veri yok. Özet her gece 03:30'da (TR) yenilenir; Bakım → "Özeti şimdi üret".</p>;
  else if (asTable) body = <DataTable rows={rows} keys={keys} dates={!dist} />;
  else if (dist) body = <Distribution rows={rows} />;
  else body = <TimeSeries id={chart.id} rows={rows} keys={keys} bucket={bucket} />;

  return (
    <section className={`card${chart.wide ? ' wide' : ''}`} aria-label={chart.title}>
      <div className="card-head">
        <div>
          <h3>{chart.title}</h3>
          {chart.subtitle && <p>{chart.subtitle}</p>}
        </div>
        {!isFunnel && (
          <div className="row">
            {'series' in chart.source && chart.source.bucketToggle && (
              <Seg label="Gruplama" value={bucket} onChange={setBucket} options={[['day', 'Gün'], ['week', 'Hafta'], ['month', 'Ay']]} />
            )}
            <button className="btn sm" aria-pressed={asTable} onClick={() => setAsTable(!asTable)}><Icon name="table" />Tablo</button>
            <button className="btn sm" onClick={() => exportRows(chart.id, rows, 'csv')} disabled={!rows.length}><Icon name="download" />CSV</button>
            <button className="btn sm" onClick={() => exportRows(chart.id, rows, 'json')} disabled={!rows.length}><Icon name="download" />JSON</button>
          </div>
        )}
      </div>
      {keys.length > 1 && !asTable && !isFunnel && (
        <div className="legend">
          {keys.map((k, i) => <span key={k}><i className="swatch" style={{ background: SERIES_COLORS[i] }} />{SERIES_NAMES[k as SeriesKey]}</span>)}
        </div>
      )}
      {body}
    </section>
  );
}
