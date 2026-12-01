import { ChartCard, KpiCard } from '../components/metrics';
import { ErrorNotice, Icon } from '../components/ui';
import { featuresIn, overviewCharts, overviewKpis, Section, SECTIONS } from '../config/featureRegistry';
import { loadStats, Stats } from '../data/metrics';
import { exportRows } from '../lib/export';
import { fmtDate, fmtNumber } from '../lib/format';
import { useAsync } from '../lib/reads';

/** Flattens the summary document into rows for the CSV/JSON report. */
function statsRows(stats: Stats): Array<Record<string, unknown>> {
  const rows: Array<Record<string, unknown>> = [];
  for (const [k, v] of Object.entries(stats.totals ?? {})) rows.push({ group: 'totals', key: k, value: v });
  for (const [k, v] of Object.entries(stats.rates ?? {})) rows.push({ group: 'rates', key: k, value: v });
  for (const [d, map] of Object.entries(stats.dist ?? {})) for (const [k, v] of Object.entries(map)) rows.push({ group: `dist.${d}`, key: k, value: v });
  for (const [day, p] of Object.entries(stats.daily ?? {}).sort()) for (const [k, v] of Object.entries(p)) rows.push({ group: `daily.${k}`, key: day, value: v });
  return rows;
}

export function StatsStatus() {
  const { data: stats, error } = useAsync(loadStats, []);
  if (error) return <ErrorNotice error={error} />;
  return (
    <div className="card status-strip">
      <div className="stack" style={{ gap: 4 }}>
        <h3>Gece özeti <code className="muted">admin_stats/latest</code></h3>
        <p className="muted small num">
          {stats ? <>Üretildi: {fmtDate(stats.generatedAt)} · {fmtNumber(stats.reads as number)} okuma · {fmtNumber(stats.durationMs as number)} ms · tetikleyen: {String(stats.trigger ?? '—')}</>
            : 'Henüz özet yok — Bakım sayfasından "Özeti şimdi üret" ile ilk özeti oluşturun.'}
        </p>
      </div>
      {stats && (
        <div className="row">
          <button className="btn sm" onClick={() => exportRows('packbuddy-admin-ozet', statsRows(stats), 'csv')}><Icon name="download" />CSV rapor</button>
          <button className="btn sm" onClick={() => exportRows('packbuddy-admin-ozet', statsRows(stats), 'json')}><Icon name="download" />JSON rapor</button>
        </div>
      )}
    </div>
  );
}

export function AnalyticsPage({ section }: { section: Section | 'overview' }) {
  if (section === 'overview') {
    return (
      <>
        <div className="section-head"><div><h1>Genel Bakış</h1><p>Büyüme ve gelir · sayılar canlı count(), grafikler gece özetinden</p></div></div>
        <div className="kpis">{overviewKpis().map((k) => <KpiCard key={k.id} kpi={k} />)}</div>
        <div className="charts">{overviewCharts().map((c) => <ChartCard key={c.id} chart={c} />)}</div>
        <StatsStatus />
      </>
    );
  }
  return (
    <>
      <div className="section-head"><div><h1>{SECTIONS[section].title}</h1><p>{SECTIONS[section].description}</p></div></div>
      {section === 'health' && <StatsStatus />}
      {featuresIn(section).map((f) => (
        <section key={f.id} className="feature" aria-labelledby={`f-${f.id}`}>
          <div className="feature-head"><h2 id={`f-${f.id}`}>{f.title}</h2></div>
          {f.kpis && <div className="kpis">{f.kpis.map((k) => <KpiCard key={k.id} kpi={k} />)}</div>}
          {f.charts && <div className="charts">{f.charts.map((c) => <ChartCard key={c.id} chart={c} />)}</div>}
        </section>
      ))}
    </>
  );
}
