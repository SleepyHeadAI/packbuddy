import { ChartCard, KpiCard } from '../components/metrics';
import { errorText, ErrorNotice, Icon, InfoTip, Seg } from '../components/ui';
import { featuresIn, overviewCharts, overviewKpis, Section, SECTIONS } from '../config/featureRegistry';
import { loadStats, Stats } from '../data/metrics';
import { loadPosthog, refreshPosthog } from '../data/posthog';
import { exportRows } from '../lib/export';
import { fmtDate, fmtNumber } from '../lib/format';
import { Days, setPeriod, usePeriod } from '../lib/period';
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

const trigger = (t: unknown) => (t === 'schedule' ? 'zamanlanmış (03:30)' : t ? `elle · ${String(t)}` : '—');

export function StatsStatus() {
  const { data: stats, error } = useAsync(loadStats, []);
  if (error) return <ErrorNotice error={error} />;
  return (
    <div className="card status-strip">
      <div className="stack" style={{ gap: 4 }}>
        <h3>Gece özeti<InfoTip label="Gece özeti" text="Firestore’daki tüm kullanıcı verisinden her gece 03:30’da (TR) hesaplanan özet. Dağılımlar, günlük seriler ve dönem karşılaştırmaları buradan gelir; panel bunun için yalnızca 1 okuma yapar." /></h3>
        <p className="muted small num">
          {stats ? <>Üretildi: {fmtDate(stats.generatedAt)} · {fmtNumber(stats.reads as number)} okuma · {fmtNumber(stats.durationMs as number)} ms · tetikleyen: {trigger(stats.trigger)}</>
            : 'Henüz özet yok — Bakım sayfasından “Analitik özeti üret” ile ilk özeti oluşturun.'}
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

const PART_NAMES: Record<string, string> = {
  events: 'özellik listesi ve huni', summary: 'dönem özeti', duration: 'oturum süresi', daily: 'günlük seri', screens: 'ekranlar', retention: 'tutunma oranı',
};

/** PostHog connection state and the "skip both caches" button. */
function PosthogStatus() {
  const { days, posthogVersion } = usePeriod();
  const { data, error, loading } = useAsync(() => loadPosthog(days), [days, posthogVersion]);
  let text;
  if (error) text = <>Bağlantı hatası: {errorText(error).text}</>;
  else if (!data) text = 'Yükleniyor…';
  else if (!data.configured) {
    text = <>API anahtarı henüz tanımlı değil. Yönetici bilgisayarında <code>firebase functions:secrets:set POSTHOG_PERSONAL_API_KEY --project packbuddy-1</code> komutuyla PostHog kişisel API anahtarını (yalnızca okuma) girip <code>adminPaywallFunnel</code> fonksiyonunu yeniden yayınlayın.</>;
  } else {
    text = <>Güncellendi: {fmtDate(data.generatedAt)} · {data.cached ? 'sunucu önbelleğinden (en fazla 5 dk eski)' : 'PostHog’dan taze çekildi'}</>;
  }
  const failed = data?.configured && data.failed.length ? data : null;
  return (
    <div className="card status-strip">
      <div className="stack" style={{ gap: 4 }}>
        <h3>Uygulama içi analitik · PostHog<InfoTip label="PostHog" text="PostHog, uygulamanın kullanım olaylarını (açılış, ekran, özellik kullanımı) toplayan analitik servisidir. Yalnızca analitik onayı veren kullanıcıların verisi gelir; Firestore’daki sayılar ise tüm kullanıcıları kapsar." /></h3>
        <p className="muted small num">{text}</p>
        {failed && <p className="small warning-text">Alınamayan bölümler: {failed.failed.map((p) => PART_NAMES[p] ?? p).join(', ')}{failed.error ? ` (${failed.error})` : ''}</p>}
      </div>
      <button className="btn sm" onClick={refreshPosthog} disabled={loading}><Icon name="refresh" />PostHog’dan taze veri çek</button>
    </div>
  );
}

/** Period selector shared by every analytics page; KPI badges, charts and PostHog cards follow it. */
function PeriodBar() {
  const { days, compare } = usePeriod();
  return (
    <div className="row period-bar">
      <Seg label="Dönem" value={String(days) as '7' | '30' | '90'} onChange={(v) => setPeriod({ days: Number(v) as Days })}
        options={[['7', 'Son 7 gün'], ['30', 'Son 30 gün'], ['90', 'Son 90 gün']]} />
      <label className="switch"><input type="checkbox" checked={compare} onChange={(e) => setPeriod({ compare: e.target.checked })} />Önceki dönemle karşılaştır</label>
    </div>
  );
}

export function AnalyticsPage({ section }: { section: Section | 'overview' }) {
  if (section === 'overview') {
    return (
      <>
        <div className="section-head">
          <div><h1>Genel Bakış</h1><p>Büyüme, uygulama kullanımı ve gelir · Firestore sayıları canlı, grafikler gece özetinden, uygulama içi analitik PostHog’dan</p></div>
          <PeriodBar />
        </div>
        <PosthogStatus />
        <div className="kpis">{overviewKpis().map((k) => <KpiCard key={k.id} kpi={k} />)}</div>
        <div className="charts">{overviewCharts().map((c) => <ChartCard key={c.id} chart={c} />)}</div>
        <StatsStatus />
      </>
    );
  }
  const periodic = section !== 'health';
  return (
    <>
      <div className="section-head">
        <div><h1>{SECTIONS[section].title}</h1><p>{SECTIONS[section].description}</p></div>
        {periodic && <PeriodBar />}
      </div>
      {periodic && <PosthogStatus />}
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
