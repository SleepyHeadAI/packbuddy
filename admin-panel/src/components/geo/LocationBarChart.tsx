import { useState } from 'react';
import type { GeoStats } from '../../data/posthog';
import { fmtNumber } from '../../lib/format';
import { countryName, flagEmoji, fmtShare, rankCountries } from '../../lib/geo';
import { Seg } from '../ui';

const MAX_COUNTRIES = 20;
type By = 'users' | 'sessions';

/** Countries as horizontal bars (by people or sessions), then the most active cities. */
export function LocationBarChart({ geo }: { geo: GeoStats }) {
  const [by, setBy] = useState<By>('users');
  const all = rankCountries(geo).sort((a, b) => b[by] - a[by] || a.rank - b.rank);
  const rows = all.slice(0, MAX_COUNTRIES);
  const max = Math.max(1, ...rows.map((c) => c[by]));
  const cityMax = Math.max(1, ...geo.cities.map((c) => c.users));
  return (
    <div className="geo-bars">
      <div className="row spread">
        <h4>Ülkeler</h4>
        <Seg<By> label="Sıralama ölçütü" value={by} onChange={setBy} options={[['users', 'Kullanıcıya göre'], ['sessions', 'Oturuma göre']]} />
      </div>
      <ul className="dist geo-dist">
        {rows.map((c) => {
          const share = by === 'users' ? c.userSharePct : c.sessionSharePct;
          return (
            <li key={c.code} title={`${c.trName}: ${fmtNumber(c.users)} aktif kullanıcı (${fmtShare(c.userSharePct)}) · ${fmtNumber(c.sessions)} oturum (${fmtShare(c.sessionSharePct)})${c.topCities.length ? ` · ${c.topCities.join(', ')}` : ''}`}>
              <span className="lbl"><span className="flag" aria-hidden="true">{flagEmoji(c.code)}</span> {c.trName}</span>
              <span className="track"><span className="fill" style={{ width: `${(c[by] / max) * 100}%`, minWidth: c[by] ? 4 : 0 }} /></span>
              <span className="val">{fmtNumber(c.users)} kişi · {fmtNumber(c.sessions)} oturum<b className="share">{fmtShare(share)}</b></span>
            </li>
          );
        })}
      </ul>
      {all.length > rows.length && <p className="muted small">İlk {MAX_COUNTRIES} ülke gösteriliyor · toplam {fmtNumber(all.length)} ülke (tamamı Liste görünümünde).</p>}
      <h4>En aktif şehirler</h4>
      {geo.cities.length ? (
        <ul className="dist geo-dist">
          {geo.cities.map((c) => (
            <li key={`${c.countryCode}-${c.city}`} title={`${c.city}, ${countryName(c.countryCode)}: ${fmtNumber(c.users)} aktif kullanıcı · ${fmtNumber(c.sessions)} oturum`}>
              <span className="lbl"><span className="flag" aria-hidden="true">{flagEmoji(c.countryCode)}</span> {c.city}</span>
              <span className="track"><span className="fill alt" style={{ width: `${(c.users / cityMax) * 100}%`, minWidth: c.users ? 4 : 0 }} /></span>
              <span className="val">{fmtNumber(c.users)} kişi · {fmtNumber(c.sessions)} oturum<b className="share">{fmtShare(c.sharePct)}</b></span>
            </li>
          ))}
        </ul>
      ) : <p className="empty">Bu dönemde şehir bilgisi çözümlenmedi.</p>}
    </div>
  );
}
