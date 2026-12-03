import { lazy, Suspense, useState } from 'react';
import type { ChartDef } from '../../config/featureRegistry';
import { loadPosthog, refreshPosthog } from '../../data/posthog';
import { fmtNumber } from '../../lib/format';
import { GEO_PERIODS, GeoPeriod, isGeoPeriod } from '../../lib/geo';
import { getPeriod, usePeriod } from '../../lib/period';
import { useAsync } from '../../lib/reads';
import { SOURCE } from '../metrics';
import { ErrorNotice, Icon, InfoTip, Seg } from '../ui';
import { LocationBarChart } from './LocationBarChart';
import { LocationTableView } from './LocationTableView';

// The outlines (~80 KB) load only when a map is on screen.
const WorldLocationMap = lazy(() => import('./WorldLocationMap'));

type View = 'map' | 'bars' | 'table' | 'all';
const VIEWS: Array<[View, string]> = [['map', 'Dünya haritası'], ['bars', 'Grafik'], ['table', 'Liste'], ['all', 'Tümünü göster']];
const timeFmt = new Intl.DateTimeFormat('tr-TR', { hour: '2-digit', minute: '2-digit' });

/**
 * "Aktif Konum İstatistikleri": where active people connect from (PostHog GeoIP), with its own
 * period tabs (incl. 1 year / all time) and map, bar and list views. Data: `geoStats` of the
 * `adminPaywallFunnel` answer, so no Firestore read; a period shared with the page reuses its answer.
 */
export function ActiveLocations({ chart }: { chart: ChartDef }) {
  const { posthogVersion } = usePeriod();
  const [period, setPeriod] = useState<GeoPeriod>(() => {
    const page = getPeriod().period;
    return isGeoPeriod(page) ? page : '30d';
  });
  const [view, setView] = useState<View>('map');
  const { data, error, loading } = useAsync(() => loadPosthog(period), [period, posthogVersion]);
  const ph = data?.configured ? data : null;
  const geo = ph?.geoStats ?? null;
  const span = GEO_PERIODS[period].span;
  const live = period === 'live_30m';

  let body;
  if (error) body = <ErrorNotice error={error} />;
  else if (!data) body = <span className="skeleton" style={{ width: '100%', height: 320 }} />;
  else if (!ph) body = <p className="empty">PostHog bağlı değil. Kurulum adımı sayfanın üstündeki PostHog kutusunda.</p>;
  else if (!geo) body = <p className="empty">Konum verisi PostHog’dan alınamadı{ph.error ? ` (${ph.error})` : ''}. “Yenile” ile yeniden deneyin.</p>;
  else if (!geo.countries.length) body = <p className="empty">{span} içinde konumu çözümlenen etkinlik yok.</p>;
  else {
    const map = view === 'map' || view === 'all';
    body = (
      <div className="geo-views">
        <p className="geo-summary num">
          <span><b>{fmtNumber(geo.totalLocatedUsers)}</b> aktif kullanıcı</span>
          <span><b>{fmtNumber(geo.totalLocatedSessions)}</b> oturum</span>
          <span><b>{fmtNumber(geo.countries.length)}</b> ülke</span>
          {geo.unlocatedUsers > 0 && <span className="muted">Konumu çözümlenemeyen: {fmtNumber(geo.unlocatedUsers)} kişi (paylara katılmaz)</span>}
        </p>
        {map && (
          <Suspense fallback={<span className="skeleton" style={{ width: '100%', height: 320 }} />}>
            <WorldLocationMap geo={geo} live={live} />
          </Suspense>
        )}
        {(view === 'bars' || view === 'all') && <LocationBarChart geo={geo} />}
        {(view === 'table' || view === 'all') && <LocationTableView geo={geo} file={`packbuddy-aktif-konum-${period}`} />}
        <p className="muted small">Paylar, konumu çözümlenen tekil kişilere göredir. Dönem içinde birden çok ülkeden bağlanan kişi her ülkede sayılır; bu yüzden paylar toplamı %100’ü geçebilir.</p>
      </div>
    );
  }

  return (
    <section className={`card chart wide geo${live ? ' live' : ''}`} aria-label={chart.title} aria-busy={loading}>
      <div className="card-head">
        <div>
          <h3>{live && <span className="pulse" aria-hidden="true" />}{chart.title}{chart.hint && <InfoTip text={chart.hint} label={chart.title} />}</h3>
          <p className="num">
            {span}
            {loading ? ' · yükleniyor…' : ph ? ` · güncellendi ${timeFmt.format(Date.parse(ph.generatedAt))}${ph.cached ? ' (sunucu önbelleği)' : ''}` : ''}
          </p>
        </div>
        <button className="btn sm" onClick={refreshPosthog} disabled={loading}><Icon name="refresh" />Yenile</button>
      </div>
      <div className="row geo-controls">
        <Seg<GeoPeriod> label="Konum dönemi" value={period} onChange={setPeriod}
          options={(Object.keys(GEO_PERIODS) as GeoPeriod[]).map((k) => [k, k === 'live_30m' ? <><span className="pulse sm" aria-hidden="true" />{GEO_PERIODS[k].label}</> : GEO_PERIODS[k].label])} />
        <Seg<View> label="Görünüm" value={view} onChange={setView} options={VIEWS} />
      </div>
      {body}
      <p className="src">{SOURCE.posthog}</p>
    </section>
  );
}
