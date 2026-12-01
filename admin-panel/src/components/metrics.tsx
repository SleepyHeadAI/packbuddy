import { useState } from 'react';
import {
  Area, AreaChart, Bar, BarChart, CartesianGrid, Line, LineChart, ResponsiveContainer, Tooltip, XAxis, YAxis,
} from 'recharts';
import type { ChartDef, KpiDef, SeriesKey } from '../config/featureRegistry';
import { Bucket, chartRows, evalValue, Row } from '../data/metrics';
import { callAdmin } from '../firebase';
import { exportRows } from '../lib/export';
import { fmtBytes, fmtNumber, fmtPercent } from '../lib/format';
import { cached, useAsync } from '../lib/reads';
import { ErrorNotice, Icon, Seg } from './ui';

const SERIES_COLORS = ['var(--series-1)', 'var(--series-2)', 'var(--series-3)'];
const SERIES_NAMES: Record<SeriesKey, string> = { signups: 'Yeni kayıt', trips: 'Seyahat', dau: 'DAU', wau: 'WAU', mau: 'MAU', pro: 'Pro' };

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
      <div className="label">{kpi.label}</div>
      <div className="value num">
        {loading && !data ? <span className="skeleton" /> : data?.value === null || data?.value === undefined ? '—' : formatValue(data.value, kpi.format)}
      </div>
      <div className="sub row spread">
        <span>{data && kpi.of && data.value !== null && data.of ? `${fmtPercent(data.value, data.of)} / ${fmtNumber(data.of)}` : error ? 'okunamadı' : ' '}</span>
        <span className="source">{live ? 'canlı' : 'özet'}</span>
      </div>
    </div>
  );
}

function Tip({ active, payload, label }: { active?: boolean; payload?: Array<{ name?: string; value?: number; color?: string }>; label?: string }) {
  if (!active || !payload?.length) return null;
  return (
    <div className="chart-tip">
      <div className="tl">{label}</div>
      {payload.map((p) => (
        <div key={p.name} className="num"><i style={{ display: 'inline-block', width: 8, height: 8, borderRadius: 2, background: p.color, marginRight: 6 }} />{p.name}: <b>{fmtNumber(p.value ?? 0)}</b></div>
      ))}
    </div>
  );
}

const axis = { stroke: 'var(--axis)', tick: { fill: 'var(--chart-ink)', fontSize: 12 }, tickLine: false };

function DataTable({ rows, keys }: { rows: Row[]; keys: string[] }) {
  return (
    <div className="table-wrap" style={{ maxHeight: 320 }}>
      <table>
        <thead><tr><th>Etiket</th>{keys.map((k) => <th key={k} className="num">{SERIES_NAMES[k as SeriesKey] ?? 'Değer'}</th>)}</tr></thead>
        <tbody>{rows.map((r) => <tr key={String(r.label)}><td>{r.label}</td>{keys.map((k) => <td key={k} className="num">{fmtNumber(Number(r[k]))}</td>)}</tr>)}</tbody>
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
      {error ? <ErrorNotice error={error} /> : loading && !data ? <span className="skeleton" style={{ width: '100%', height: 90 }} /> : data?.configured === false ? (
        <div className="notice" role="status">PostHog API anahtarı henüz yapılandırılmadı. Huniyi açmak için <code>POSTHOG_PERSONAL_API_KEY</code> secret'ını ve <code>POSTHOG_PROJECT_ID</code> değerini ayarlayın.</div>
      ) : (
        <div className="funnel" role="list">
          {data?.steps.map((s, i) => (
            <div className="step" role="listitem" key={s.event}>
              <span>{names[s.event] ?? s.event}</span>
              <div className="bar-wrap"><div className="bar" style={{ width: `${top ? Math.max(1, (s.persons / top) * 100) : 0}%` }} /></div>
              <span className="num drop">
                <b>{fmtNumber(s.persons)}</b> kişi{i > 0 && <><br />{fmtPercent(s.persons, data.steps[i - 1].persons)} adım</>}
              </span>
            </div>
          ))}
          {data && <p className="muted small">Toplam dönüşüm (görüntüleme → tamamlama): <b>{fmtPercent(data.steps[2].persons, data.steps[0].persons)}</b></p>}
        </div>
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

  let body;
  if (isFunnel) body = <Funnel />;
  else if (error) body = <ErrorNotice error={error} />;
  else if (loading && !rows.length) body = <span className="skeleton" style={{ width: '100%', height: 220 }} />;
  else if (empty) body = <p className="muted small">Henüz veri yok. Özet her gece 03:30'da (TR) yenilenir; Bakım → "Özeti şimdi üret".</p>;
  else if (asTable) body = <DataTable rows={rows} keys={keys} />;
  else if (chart.kind === 'bar') {
    const height = Math.max(160, rows.length * 30 + 30);
    body = (
      <ResponsiveContainer width="100%" height={height}>
        <BarChart data={rows} layout="vertical" margin={{ left: 8, right: 24, top: 4, bottom: 4 }} barCategoryGap={6}>
          <CartesianGrid horizontal={false} stroke="var(--grid)" />
          <XAxis type="number" {...axis} allowDecimals={false} />
          <YAxis type="category" dataKey="label" {...axis} width={130} interval={0} />
          <Tooltip content={<Tip />} cursor={{ fill: 'var(--surface-2)' }} />
          <Bar dataKey="value" name={chart.title} fill="var(--series-1)" radius={[0, 4, 4, 0]} isAnimationActive={false} />
        </BarChart>
      </ResponsiveContainer>
    );
  } else {
    const Chart = chart.kind === 'area' ? AreaChart : LineChart;
    body = (
      <ResponsiveContainer width="100%" height={260}>
        <Chart data={rows} margin={{ left: 0, right: 12, top: 8, bottom: 0 }}>
          <CartesianGrid vertical={false} stroke="var(--grid)" />
          <XAxis dataKey="label" {...axis} minTickGap={24} />
          <YAxis {...axis} width={48} allowDecimals={false} />
          <Tooltip content={<Tip />} cursor={{ stroke: 'var(--axis)' }} />
          {keys.map((k, i) => chart.kind === 'area'
            ? <Area key={k} type="monotone" dataKey={k} name={SERIES_NAMES[k as SeriesKey]} stroke={SERIES_COLORS[i]} strokeWidth={2} fill={SERIES_COLORS[i]} fillOpacity={0.12} isAnimationActive={false} />
            : <Line key={k} type="monotone" dataKey={k} name={SERIES_NAMES[k as SeriesKey]} stroke={SERIES_COLORS[i]} strokeWidth={2} dot={false} isAnimationActive={false} />)}
        </Chart>
      </ResponsiveContainer>
    );
  }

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
            <button className="btn ghost sm" aria-pressed={asTable} onClick={() => setAsTable(!asTable)} title="Tablo görünümü"><Icon name="table" /></button>
            <button className="btn ghost sm" onClick={() => exportRows(chart.id, rows, 'csv')} title="CSV indir" disabled={!rows.length}><Icon name="download" /></button>
          </div>
        )}
      </div>
      {keys.length > 1 && !asTable && !isFunnel && (
        <div className="legend" style={{ marginBottom: 8 }}>
          {keys.map((k, i) => <span key={k}><i style={{ background: SERIES_COLORS[i] }} />{SERIES_NAMES[k as SeriesKey]}</span>)}
        </div>
      )}
      {body}
    </section>
  );
}
