import { ActiveLocations } from '../components/geo/ActiveLocations';
import { ChartCard, KpiCard, RankedBars } from '../components/metrics';
import { errorText, ErrorNotice, Icon, InfoTip, Seg } from '../components/ui';
import { featuresIn, overviewCharts, overviewKpis, Section, SECTIONS } from '../config/featureRegistry';
import { loadStats, Stats } from '../data/metrics';
import { loadPosthog, posthogRows, posthogTtl, refreshPosthog } from '../data/posthog';
import { eventLabel, screenLabel } from '../lib/eventLabels';
import { exportRows } from '../lib/export';
import { fmtDate, fmtNumber } from '../lib/format';
import { countryName, flagEmoji } from '../lib/geo';
import { PeriodKey, PERIODS, setPeriod, usePeriod } from '../lib/period';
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
  events: 'özellik listesi ve huni', summary: 'dönem özeti', duration: 'oturum süresi', daily: 'zaman serisi', screens: 'ekranlar',
  retention: 'tutunma oranı', recent: 'olay akışı',
};

const REPLAY_URL = 'https://eu.posthog.com/project/305038/replay/recent';

/** Opens the mobile app's PostHog session replays (recorded per screen) in a new tab. */
function ReplayLink() {
  return (
    <span className="row" style={{ gap: 4 }}>
      <a className="btn sm" href={REPLAY_URL} target="_blank" rel="noopener noreferrer"><Icon name="external" />Oturum Kayıtlarını İzle (PostHog)</a>
      <InfoTip label="Oturum kayıtları" text="Mobil uygulamada analitik onayı veren kullanıcıların sayfa bazlı oturum kayıtları (hangi ekranda ne yapıldığı) PostHog’da buradan izlenir. Kasa, belge ve PIN ekranları hiç kaydedilmez; tüm metinler ve görseller maskelenir." />
    </span>
  );
}

const timeFmt = new Intl.DateTimeFormat('tr-TR', { hour: '2-digit', minute: '2-digit', second: '2-digit' });

/** PostHog connection state and the "skip both caches" button. */
function PosthogStatus({ replay }: { replay: boolean }) {
  const { period, posthogVersion } = usePeriod();
  const { data, error, loading } = useAsync(() => loadPosthog(period), [period, posthogVersion]);
  let text;
  if (error) text = <>Bağlantı hatası: {errorText(error).text}</>;
  else if (!data) text = 'Yükleniyor…';
  else if (!data.configured) {
    text = <>API anahtarı henüz tanımlı değil. Yönetici bilgisayarında <code>firebase functions:secrets:set POSTHOG_PERSONAL_API_KEY --project packbuddy-1</code> komutuyla PostHog kişisel API anahtarını (yalnızca okuma) girip <code>adminPaywallFunnel</code> fonksiyonunu yeniden yayınlayın.</>;
  } else {
    text = <>Güncellendi: {fmtDate(data.generatedAt)} · {data.cached ? `sunucu önbelleğinden (en fazla ${posthogTtl(period) / 60_000} dk eski)` : 'PostHog’dan taze çekildi'}</>;
  }
  const failed = data?.configured && data.failed.length ? data : null;
  return (
    <div className="card status-strip">
      <div className="stack" style={{ gap: 4 }}>
        <h3>Uygulama içi analitik · PostHog<InfoTip label="PostHog" text="PostHog, uygulamanın kullanım olaylarını (açılış, ekran, özellik kullanımı) toplayan analitik servisidir. Yalnızca analitik onayı veren kullanıcıların verisi gelir; Firestore’daki sayılar ise tüm kullanıcıları kapsar." /></h3>
        <p className="muted small num">{text}</p>
        {failed && <p className="small warning-text">Alınamayan bölümler: {failed.failed.map((p) => PART_NAMES[p] ?? p).join(', ')}{failed.error ? ` (${failed.error})` : ''}</p>}
      </div>
      <div className="row">
        {replay && <ReplayLink />}
        <button className="btn sm" onClick={refreshPosthog} disabled={loading}><Icon name="refresh" />PostHog’dan taze veri çek</button>
      </div>
    </div>
  );
}

/**
 * "Canlı · Son 30 dakika": people active right now, the most viewed screens and the latest events
 * (Turkish names, raw name on hover). One click re-asks PostHog past both caches; no polling, so an
 * open tab never runs up PostHog's query limit.
 */
function LiveBoard({ replay }: { replay: boolean }) {
  const { posthogVersion } = usePeriod();
  const { data, error, loading } = useAsync(() => loadPosthog('live_30m'), [posthogVersion]);
  const ph = data?.configured ? data : null;
  const cur = ph?.summary?.current;
  const geo = ph?.geoStats;
  let body;
  if (error) body = <ErrorNotice error={error} />;
  else if (!data) body = <span className="skeleton" style={{ width: '100%', height: 160 }} />;
  else if (!ph) body = <p className="empty">PostHog bağlı değil. <code>POSTHOG_PERSONAL_API_KEY</code> tanımlanıp <code>adminPaywallFunnel</code> yeniden yayınlanınca canlı görünüm açılır.</p>;
  else {
    const screens = posthogRows('screens', ph);
    body = (
      <div className="live-grid">
        <div className="live-stat">
          <span className="label">Şu an aktif kullanıcı</span>
          <b className="num">{cur ? fmtNumber(cur.users) : '—'}</b>
          <span className="muted small num">son 30 dakikada tekil kişi{cur ? ` · ${fmtNumber(cur.sessions)} oturum` : ''}</span>
          {geo && geo.countries.length > 0 && (
            <div className="badges geo-now" aria-label="Şu an aktif konumlar">
              {geo.countries.slice(0, 3).map((c) => (
                <span key={c.code} className="badge" title={`${countryName(c.code, c.name)}: ${fmtNumber(c.users)} aktif kişi${c.topCities.length ? ` · ${c.topCities.join(', ')}` : ''}`}>
                  <span aria-hidden="true">{flagEmoji(c.code)}</span>{countryName(c.code, c.name)} · {fmtNumber(c.users)}
                </span>
              ))}
              {geo.countries.length > 3 && <span className="badge">+{fmtNumber(geo.countries.length - 3)} ülke</span>}
              {geo.cities[0] && <span className="badge accent" title="Son 30 dakikada en çok aktif kişinin bağlandığı şehir">En aktif şehir: {geo.cities[0].city}</span>}
            </div>
          )}
          {ph.failed.length > 0 && <span className="small warning-text">Alınamayan: {ph.failed.map((p) => PART_NAMES[p] ?? p).join(', ')}</span>}
        </div>
        <div className="live-col">
          <h4>En çok görüntülenen ekranlar</h4>
          {screens.length ? <RankedBars rows={screens} grouped={false} /> : <p className="empty">Son 30 dakikada ekran görüntüleme yok.</p>}
        </div>
        <div className="live-col">
          <h4>Son olaylar</h4>
          {ph.recentEvents?.length ? (
            <ol className="stream">
              {ph.recentEvents.map((e, i) => (
                <li key={`${e.at}-${i}`}>
                  <time dateTime={e.at} className="num">{timeFmt.format(Date.parse(e.at))}</time>
                  <span className="ev" title={`Teknik ad: ${e.event}`}>{eventLabel(e.event).label}</span>
                  {e.screen && <span className="scr" title={`Teknik ad: ${e.screen}`}>{screenLabel(e.screen)}</span>}
                </li>
              ))}
            </ol>
          ) : <p className="empty">{ph.recentEvents === null ? 'Olay akışı alınamadı.' : 'Son 30 dakikada olay yok.'}</p>}
        </div>
      </div>
    );
  }
  return (
    <section className="card live" aria-label="Canlı görünüm">
      <div className="card-head">
        <div>
          <h3><span className="pulse" aria-hidden="true" />Canlı · Son 30 dakika</h3>
          <p className="num">
            {ph ? <>Güncellendi: {timeFmt.format(Date.parse(ph.generatedAt))} · {ph.cached ? 'sunucu önbelleğinden (en fazla 45 sn eski)' : 'PostHog’dan taze çekildi'}</> : 'PostHog · analitik onayı veren kullanıcılar'}
          </p>
        </div>
        <div className="row">
          {replay && <ReplayLink />}
          <button className="btn sm" onClick={refreshPosthog} disabled={loading}><Icon name="refresh" />{loading ? 'Yenileniyor…' : 'Yenile'}</button>
        </div>
      </div>
      {body}
    </section>
  );
}

/** Period selector shared by every analytics page; KPI badges, charts and PostHog cards follow it. */
function PeriodBar() {
  const { period, compare } = usePeriod();
  return (
    <div className="row period-bar">
      <Seg<PeriodKey> label="Dönem" value={period} onChange={(v) => setPeriod({ period: v })}
        options={(Object.keys(PERIODS) as PeriodKey[]).map((k) => [k, k === 'live_30m' ? <><span className="pulse sm" aria-hidden="true" />{PERIODS[k].label}</> : PERIODS[k].label])} />
      <label className="switch"><input type="checkbox" checked={compare} onChange={(e) => setPeriod({ compare: e.target.checked })} />Önceki dönemle karşılaştır</label>
    </div>
  );
}

/** Live view: the live board; otherwise the PostHog connection strip. `replay` adds the session replay link. */
function PosthogHead({ replay = false }: { replay?: boolean }) {
  const { period } = usePeriod();
  return period === 'live_30m' ? <LiveBoard replay={replay} /> : <PosthogStatus replay={replay} />;
}

export function AnalyticsPage({ section }: { section: Section | 'overview' }) {
  if (section === 'overview') {
    return (
      <>
        <div className="section-head">
          <div><h1>Genel Bakış</h1><p>Büyüme, uygulama kullanımı ve gelir · Firestore sayıları canlı, grafikler gece özetinden, uygulama içi analitik PostHog’dan</p></div>
          <PeriodBar />
        </div>
        <PosthogHead replay />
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
      {periodic && <PosthogHead replay={section === 'usage'} />}
      {section === 'health' && <StatsStatus />}
      {featuresIn(section).map((f) => (
        <section key={f.id} className="feature" aria-labelledby={`f-${f.id}`}>
          <div className="feature-head"><h2 id={`f-${f.id}`}>{f.title}</h2></div>
          {f.kpis && <div className="kpis">{f.kpis.map((k) => <KpiCard key={k.id} kpi={k} />)}</div>}
          {f.charts && <div className="charts">{f.charts.map((c) => ('geo' in c.source ? <ActiveLocations key={c.id} chart={c} /> : <ChartCard key={c.id} chart={c} />))}</div>}
        </section>
      ))}
    </>
  );
}
