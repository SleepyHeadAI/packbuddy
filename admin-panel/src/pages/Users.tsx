import { FormEvent, useState } from 'react';
import { Empty, ErrorNotice, Icon, Pager } from '../components/ui';
import { proStatus, searchUsers, USER_FILTERS, UserFilter, UserRow, usersQuery } from '../data/users';
import { exportRows } from '../lib/export';
import { fmtDate } from '../lib/format';
import { useAsync } from '../lib/reads';
import { navigate } from '../lib/route';
import { usePager } from '../lib/usePager';

export function UserBadges({ u }: { u: UserRow }) {
  const pro = proStatus(u);
  return (
    <span className="row" style={{ gap: 4 }}>
      {pro.pro && <span className="badge accent">Pro</span>}
      {(u.banStatus === 'temporary' || u.banStatus === 'permanent') && <span className="badge danger">{u.banStatus === 'permanent' ? 'Kalıcı ban' : 'Geçici ban'}</span>}
      {Array.isArray(u.restrictedFeatures) && u.restrictedFeatures.length > 0 && <span className="badge warning">Kısıtlı</span>}
      {u.deletionStatus === 'pending_deletion' && <span className="badge warning">Silme bekliyor</span>}
    </span>
  );
}

function UserTable({ rows }: { rows: UserRow[] }) {
  if (!rows.length) return <Empty>Kullanıcı bulunamadı.</Empty>;
  return (
    <div className="table-wrap">
      <table>
        <thead><tr><th>Kullanıcı</th><th className="hide-sm">Platform / sürüm</th><th>Durum</th><th className="hide-sm">Son aktiflik</th></tr></thead>
        <tbody>
          {rows.map((u) => (
            <tr key={u.id} className="clickable" onClick={() => navigate(`/users/${u.id}`)} tabIndex={0}
              onKeyDown={(e) => e.key === 'Enter' && navigate(`/users/${u.id}`)}>
              <td>
                <b>{u.displayName || '—'}</b>{u.username && <span className="muted"> @{u.username}</span>}
                <div className="muted small">{u.email || u.id}</div>
              </td>
              <td className="hide-sm">{u.appPlatform ?? '—'} {u.appVersion && <span className="muted small">{u.appVersion} ({u.appBuild})</span>}</td>
              <td><UserBadges u={u} /></td>
              <td className="hide-sm small">{fmtDate(u.lastActiveAt ?? u.lastLoginAt)}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

export function UsersPage() {
  const [filter, setFilter] = useState<UserFilter>('all');
  const [term, setTerm] = useState('');
  const [search, setSearch] = useState('');
  const list = usePager(search ? null : usersQuery(filter), `users:${filter}`);
  const found = useAsync(() => (search ? searchUsers(search) : Promise.resolve([])), [search]);
  const rows: UserRow[] = search ? found.data ?? [] : list.docs.map((d) => ({ id: d.id, ...d.data() }));

  const submit = (e: FormEvent) => {
    e.preventDefault();
    setSearch(term.trim());
  };

  return (
    <>
      <div className="section-head"><h1>Kullanıcılar</h1><p>E-posta, UID veya @kullanıcıadı ile arama · sayfalı liste</p></div>
      <form className="row" onSubmit={submit} role="search">
        <input className="grow" style={{ maxWidth: 460 }} value={term} onChange={(e) => setTerm(e.target.value)} placeholder="ornek@mail.com, @kullanici veya UID" aria-label="Kullanıcı ara" />
        <button className="btn primary" type="submit"><Icon name="search" />Ara</button>
        {search && <button className="btn" type="button" onClick={() => { setSearch(''); setTerm(''); }}>Temizle</button>}
      </form>
      {!search && (
        <div className="row">
          {(Object.keys(USER_FILTERS) as UserFilter[]).map((f) => (
            <button key={f} className="chip" aria-pressed={f === filter} style={f === filter ? { borderColor: 'var(--accent)', color: 'var(--accent)' } : undefined} onClick={() => setFilter(f)}>
              {USER_FILTERS[f]}
            </button>
          ))}
        </div>
      )}
      <div className="card">
        <div className="card-head">
          <h3>{search ? `“${search}” için sonuçlar` : USER_FILTERS[filter]}</h3>
          <div className="row">
            <button className="btn sm" disabled={!rows.length} onClick={() => exportRows('kullanicilar', rows.map(exportUser), 'csv')}>CSV</button>
            <button className="btn sm" disabled={!rows.length} onClick={() => exportRows('kullanicilar', rows.map(exportUser), 'json')}>JSON</button>
          </div>
        </div>
        <ErrorNotice error={search ? found.error : list.error} />
        {(search ? found.loading : list.loading) && !rows.length ? <span className="skeleton" style={{ width: '100%', height: 120 }} /> : <UserTable rows={rows} />}
        {!search && <Pager page={list.page} hasMore={list.hasMore} onPrev={list.prev} onNext={list.next} loading={list.loading} />}
      </div>
    </>
  );
}

/** Export keeps support-relevant fields only (no tokens, no live location). */
function exportUser(u: UserRow) {
  const pro = proStatus(u);
  return {
    uid: u.id, email: u.email ?? '', displayName: u.displayName ?? '', username: u.username ?? '', platform: u.appPlatform ?? '',
    appVersion: u.appVersion ?? '', appBuild: u.appBuild ?? '', language: u.appLanguage ?? '', pro: pro.pro, proSource: pro.source,
    banStatus: u.banStatus ?? 'none', deletionStatus: u.deletionStatus ?? 'none', analyticsConsent: u.legalAnalyticsConsent ?? '',
    marketingOptIn: u.marketingNotificationsOptIn === true, createdAt: u.createdAt ?? '', lastActiveAt: u.lastActiveAt ?? '',
  };
}
