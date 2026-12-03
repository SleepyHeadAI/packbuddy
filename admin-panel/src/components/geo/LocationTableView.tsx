import { useState } from 'react';
import type { GeoStats } from '../../data/posthog';
import { exportRows } from '../../lib/export';
import { fmtDate, fmtNumber } from '../../lib/format';
import { flagEmoji, fmtShare, geoExportRows, GeoSortKey, rankCountries, sortCountries } from '../../lib/geo';
import { Icon } from '../ui';

const COLS: Array<{ key: GeoSortKey | null; label: string; num?: boolean }> = [
  { key: 'rank', label: 'Sıra', num: true },
  { key: 'name', label: 'Ülke' },
  { key: null, label: 'En aktif şehirler' },
  { key: 'users', label: 'Aktif kullanıcı', num: true },
  { key: 'userSharePct', label: 'Kullanıcı payı', num: true },
  { key: 'sessions', label: 'Oturum', num: true },
  { key: 'sessionSharePct', label: 'Oturum payı', num: true },
  { key: 'lastSeenAt', label: 'Son aktivite' },
];

/** Sortable country list with CSV / JSON export; the accessible equivalent of the map. */
export function LocationTableView({ geo, file }: { geo: GeoStats; file: string }) {
  const [sort, setSort] = useState<{ key: GeoSortKey; desc: boolean }>({ key: 'rank', desc: false });
  const ranked = rankCountries(geo);
  const rows = sortCountries(ranked, sort.key, sort.desc);
  // Numbers start high → low, text and rank A → Z / 1 → n.
  const sortBy = (key: GeoSortKey) => setSort((s) => (s.key === key ? { key, desc: !s.desc } : { key, desc: key !== 'rank' && key !== 'name' }));
  return (
    <div className="stack geo-table">
      <div className="row spread">
        <h4>Ülke listesi · {fmtNumber(rows.length)} ülke</h4>
        <div className="row">
          <button className="btn sm" onClick={() => exportRows(file, geoExportRows(ranked), 'csv')}><Icon name="download" />CSV İndir</button>
          <button className="btn sm" onClick={() => exportRows(file, geoExportRows(ranked), 'json')}><Icon name="download" />JSON İndir</button>
        </div>
      </div>
      <div className="table-wrap" style={{ maxHeight: 440 }}>
        <table>
          <thead>
            <tr>
              {COLS.map((c) => {
                const active = c.key !== null && sort.key === c.key;
                return (
                  <th key={c.label} className={c.num ? 'num' : undefined} aria-sort={active ? (sort.desc ? 'descending' : 'ascending') : undefined}>
                    {c.key === null ? c.label : (
                      <button type="button" className="th-sort" onClick={() => sortBy(c.key as GeoSortKey)}>
                        {c.label}<span aria-hidden="true">{active ? (sort.desc ? ' ↓' : ' ↑') : ''}</span>
                      </button>
                    )}
                  </th>
                );
              })}
            </tr>
          </thead>
          <tbody>
            {rows.map((c) => (
              <tr key={c.code}>
                <td className="num">{c.rank}</td>
                <td title={`Kod: ${c.code} · PostHog adı: ${c.name}`}><span className="flag" aria-hidden="true">{flagEmoji(c.code)}</span> {c.trName}</td>
                <td className="muted">{c.topCities.length ? c.topCities.join(', ') : '—'}</td>
                <td className="num">{fmtNumber(c.users)}</td>
                <td className="num"><b>{fmtShare(c.userSharePct)}</b></td>
                <td className="num">{fmtNumber(c.sessions)}</td>
                <td className="num">{fmtShare(c.sessionSharePct)}</td>
                <td className="date">{fmtDate(c.lastSeenAt)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}
