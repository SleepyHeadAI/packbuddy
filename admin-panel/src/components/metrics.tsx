import { MouseEvent, useState } from 'react';
import type { ChartDef, ChartSource, KpiDef } from '../config/featureRegistry';
import { chartRows, loadKpi, Row } from '../data/metrics';
import { BreakdownBy, BreakdownRow, SOURCE_NAMES, splitFunnel } from '../data/funnel';
import { loadPosthog, Posthog, posthogRows } from '../data/posthog';
import { EVENT_GROUPS } from '../lib/eventLabels';
import { exportRows } from '../lib/export';
import { fmtBytes, fmtDelta, fmtDuration, fmtNumber, fmtPercent } from '../lib/format';
import { PeriodKey, periodDays, PERIODS, usePeriod } from '../lib/period';
import { useAsync } from '../lib/reads';
import { pctChange } from '../lib/series';
import { fmtBucket, SERIES_COLORS, valueAt } from './charts/chartMath';
import { InteractiveSparkline } from './charts/InteractiveSparkline';
import { InteractiveTrendChart } from './charts/InteractiveTrendChart';
import { MetricDetailModal } from './charts/MetricDetailModal';
import { ErrorNotice, Icon, InfoTip } from './ui';

const OTHER_COLOR = 'var(--ink-3)';
const SERIES_NAMES: Record<string, string> = {
  signups: 'Yeni kayıt', trips: 'Seyahat', dau: 'Günlük aktif (DAU)', wau: 'Haftalık aktif (WAU)', mau: 'Aylık aktif (MAU)', pro: 'Pro',
  users: 'Aktif kullanıcı', sessions: 'Oturum', value: 'Adet', persons: 'Kişi',
};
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
    case 'usd': return v.toLocaleString('tr-TR', { style: 'currency', currency: 'USD' });
    default: return fmtNumber(v);
  }
}

const kpiSource = (kpi: KpiDef) =>
  'posthog' in kpi.value ? SOURCE.posthog : 'live' in kpi.value ? `${SOURCE.live}${kpi.history ? ' · grafik: PostHog' : ''}` : SOURCE.summary;

/**
 * Headline number with the change vs the previous period. Cards with a real time series (≥ 2 points)
 * get a hoverable sparkline and open the detail chart on click; plain counters stay plain.
 */
export function KpiCard({ kpi }: { kpi: KpiDef }) {
  const { period, compare, posthogVersion } = usePeriod();
  const p = PERIODS[period];
  const { data, error, loading } = useAsync(() => loadKpi(kpi, period), [kpi.id, period, posthogVersion]);
  const [open, setOpen] = useState(false);
  const t = data?.trend;
  const change = t ? pctChange(t.current, t.previous) : null;
  const trendFormat: Format = kpi.format ?? (t?.average ? 'decimal' : 'number');
  const fmt = (v: number) => formatValue(v, kpi.format);
  const share = data && kpi.of && data.value !== null && data.of ? `Oran: ${fmtPercent(data.value, data.of)} (toplam ${fmtNumber(data.of)})` : '';
  const explain = t && t.current !== null && t.previous !== null
    ? `${p.span}: ${formatValue(t.current, trendFormat)} · ${p.prev}: ${formatValue(t.previous, trendFormat)} (${t.average ? 'ortalama' : 'toplam'})`
    : undefined;
  const series = data?.series && data.series.filter((r) => valueAt(r, 'value') !== null).length >= 2 ? data.series : null;
  // The whole card opens the detail chart; its own buttons (i, expand) and the open window do not.
  const onCard = (e: MouseEvent) => !(e.target as Element).closest('button, .infotip, dialog') && setOpen(true);
  return (
    <div className={`card kpi${series ? ' clickable' : ''}`} onClick={series ? onCard : undefined}>
      <div className="kpi-top">
        <span className="label">{kpi.label}{kpi.hint && <InfoTip text={kpi.hint} label={kpi.label} />}</span>
        {series && (
          <button className="btn ghost xs icon expand" onClick={() => setOpen(true)} aria-label={`${kpi.label}: ayrıntılı grafiği aç`} data-tip="Ayrıntılı grafik">
            <Icon name="expand" />
          </button>
        )}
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
          ? `Önceki dönem${t.average ? ' (ort.)' : ''}: ${formatValue(t.previous, trendFormat)}`
          : data?.sub ?? share}
      </div>
      {compare && t && t.previous !== null && (data?.sub || share) && <div className="sub">{data?.sub ?? share}</div>}
      <div className="src">{kpiSource(kpi)}</div>
      {series && <InteractiveSparkline rows={series} format={fmt} noun={data?.noun} />}
      {series && (
        <MetricDetailModal onClose={() => setOpen(false)} detail={open ? {
          title: kpi.label, rows: series, period, compare, format: fmt, integer: (kpi.format ?? 'number') === 'number', total: data?.total,
          source: 'posthog' in kpi.value || kpi.history ? SOURCE.posthog : SOURCE.summary, file: `packbuddy-${kpi.id}-${period}`,
        } : null} />
      )}
    </div>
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
export function RankedBars({ rows, grouped }: { rows: Row[]; grouped: boolean }) {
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
  const cell = (r: Row, k: string) => {
    const v = valueAt(r, k);
    return v === null ? '—' : fmtNumber(v);
  };
  const cols = dates && compare ? keys.flatMap((k) => [k, `prev_${k}`]) : keys;
  const name = (k: string) => (k.startsWith('prev_') ? `${SERIES_NAMES[k.slice(5)] ?? k} (önceki dönem)` : SERIES_NAMES[k] ?? 'Değer');
  return (
    <div className="table-wrap" style={{ maxHeight: 340 }}>
      <table>
        <thead><tr><th>{dates ? 'Tarih' : 'Ad'}</th>{cols.map((k) => <th key={k} className="num">{name(k)}</th>)}</tr></thead>
        <tbody>
          {rows.map((r, i) => (
            <tr key={`${r.label}-${i}`}>
              <td title={r.raw ? `Teknik ad: ${r.raw}` : undefined}>{dates ? fmtBucket(r.label, true) : r.label}</td>
              {cols.map((k) => <td key={k} className="num">{cell(r, k)}</td>)}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

const STEP_NAMES: Record<string, string> = { paywall_viewed: 'Pro ekranını gördü', purchase_started: 'Satın almayı başlattı', purchase_completed: 'Satın almayı tamamladı' };

const SPLIT_COLUMNS = [
  ['viewed', 'Gördü'], ['started', 'Başlattı'], ['completed', 'Tamamladı'], ['dismissed', 'Kapattı'], ['failed', 'Hata'], ['cancelled', 'Vazgeçti'],
] as const;

/** K8: the funnel per entry point (`trigger_source`) or highlighted feature (`feature_key`). */
function FunnelBreakdown({ rows }: { rows: BreakdownRow[] }) {
  const [by, setBy] = useState<BreakdownBy>('triggerSource');
  const split = splitFunnel(rows, by);
  return (
    <div className="stack">
      <div className="row spread">
        <p className="muted small">Kırılım (tekil kişi; bir kişi birden çok girişte sayılabilir)</p>
        <div className="row" role="group" aria-label="Kırılım">
          <button className="btn sm" aria-pressed={by === 'triggerSource'} onClick={() => setBy('triggerSource')}>Giriş noktası</button>
          <button className="btn sm" aria-pressed={by === 'featureKey'} onClick={() => setBy('featureKey')}>Özellik</button>
        </div>
      </div>
      <div className="table-wrap" style={{ maxHeight: 340 }}>
        <table>
          <thead>
            <tr>
              <th>{by === 'triggerSource' ? 'Giriş noktası' : 'Özellik'}</th>
              {SPLIT_COLUMNS.map(([, name]) => <th key={name} className="num">{name}</th>)}
              <th className="num">Dönüşüm</th>
            </tr>
          </thead>
          <tbody>
            {split.map((s) => (
              <tr key={s.key}>
                <td title={`Teknik ad: ${s.key}`}>{SOURCE_NAMES[s.key] ?? s.key}</td>
                {SPLIT_COLUMNS.map(([k]) => <td key={k} className="num">{fmtNumber(s[k])}</td>)}
                <td className="num">{s.conversionPct === null ? '—' : `%${s.conversionPct.toLocaleString('tr-TR')}`}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}

function Funnel({ steps, breakdown }: { steps: Array<{ event: string; persons: number }>; breakdown?: BreakdownRow[] | null }) {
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
      {breakdown?.length ? <FunnelBreakdown rows={breakdown} /> : null}
    </div>
  );
}

// ---- chart card --------------------------------------------------------------------------------
interface ChartData { rows: Row[]; ph?: Posthog }

async function loadChart(source: ChartSource, period: PeriodKey): Promise<ChartData> {
  if ('posthog' in source || 'funnel' in source) {
    const ph = await loadPosthog(period);
    return { ph, rows: 'posthog' in source ? posthogRows(source.posthog, ph) : [] };
  }
  return { rows: await chartRows(source, periodDays(period)) };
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
  const { period, compare, posthogVersion } = usePeriod();
  const p = PERIODS[period];
  const [asTable, setAsTable] = useState(false);
  const src = chart.source;
  const isPh = 'posthog' in src || 'funnel' in src;
  const { data, error, loading } = useAsync(() => loadChart(src, period), [chart.id, period, isPh ? posthogVersion : 0]);
  const dayOnly = 'series' in src && periodDays(period) === null;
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
  else if (dayOnly) body = <p className="empty">Bu grafik gece özetinin gün bazlı verisinden gelir; saatlik / dakikalık kırılımı yok. Son 7, 30 veya 90 günü seçin.</p>;
  else if (ph?.failed.includes(part)) body = <p className="empty">Bu veri PostHog’dan alınamadı. “PostHog’dan taze veri çek” ile yeniden deneyin.</p>;
  else if ('funnel' in src) body = ph?.steps.length ? <Funnel steps={ph.steps} breakdown={ph.configured ? ph.paywallBreakdown : null} /> : <p className="empty">Huni verisi yok.</p>;
  else if (empty) body = <p className="empty">{isPh ? `${p.span} içinde PostHog’a bu türde veri gelmemiş.` : 'Henüz veri yok. Özet her gece 03:30’da (TR) yenilenir; Bakım → “Analitik özeti üret”.'}</p>;
  else if (asTable) body = <DataTable rows={rows} keys={keys} dates={timeline} compare={compare} />;
  else if (ranked) body = <RankedBars rows={rows} grouped={src.posthog === 'events'} />;
  else if (!timeline) body = <Distribution rows={rows} />;
  else body = <InteractiveTrendChart rows={rows} keys={keys} names={SERIES_NAMES} compare={compare} label={chart.title} />;

  return (
    <section className={`card chart${chart.wide ? ' wide' : ''}`} aria-label={chart.title}>
      <div className="card-head">
        <div>
          <h3>{chart.title}{chart.hint && <InfoTip text={chart.hint} label={chart.title} />}</h3>
          {(chart.subtitle || timeline) && <p>{[chart.subtitle, timeline && !dayOnly ? p.span : ''].filter(Boolean).join(' · ')}</p>}
        </div>
        {tableable && !dayOnly && (
          <div className="row">
            <button className="btn sm" aria-pressed={asTable} onClick={() => setAsTable(!asTable)}><Icon name="table" />Tablo</button>
            <button className="btn sm" onClick={() => exportRows(`${chart.id}-${period}`, rows, 'csv')} disabled={!rows.length}><Icon name="download" />CSV</button>
            <button className="btn sm" onClick={() => exportRows(`${chart.id}-${period}`, rows, 'json')} disabled={!rows.length}><Icon name="download" />JSON</button>
          </div>
        )}
      </div>
      {timeline && !asTable && !dayOnly && (keys.length > 1 || compare) && (
        <div className="legend">
          {keys.map((k, i) => <span key={k}><i className="swatch" style={{ background: SERIES_COLORS[i] }} />{SERIES_NAMES[k] ?? k}</span>)}
          {compare && <span><i className="swatch dashed" />Önceki dönem ({p.prev}, kesikli)</span>}
        </div>
      )}
      {body}
      <p className="src">{chartSource(chart)}</p>
    </section>
  );
}
