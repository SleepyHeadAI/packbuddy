import { FormEvent, useState } from 'react';
import { Avatar, Empty, ErrorNotice, Icon, Pager } from '../components/ui';
import { loadUser, proStatus, searchUsers, USER_FILTERS, UserFilter, UserRow, usersQuery } from '../data/users';
import { exportRows } from '../lib/export';
import { fmtDate } from '../lib/format';
import { useAsync } from '../lib/reads';
import { navigate } from '../lib/route';
import { usePager } from '../lib/usePager';

export const PLATFORMS: Record<string, string> = { android: 'Android', ios: 'iOS', web: 'Web' };

export function UserBadges({ u }: { u: UserRow }) {
  const pro = proStatus(u);
  const banned = u.banStatus === 'temporary' || u.banStatus === 'permanent';
  const deleting = u.deletionStatus === 'pending_deletion';
  return (
    <span className="badges">
      {banned && <span className="badge danger dot">{u.banStatus === 'permanent' ? 'Kalıcı engel' : 'Geçici engel'}</span>}
      {deleting && <span className="badge warning dot">Silme bekliyor</span>}
      {!banned && !deleting && <span className="badge success dot">Aktif</span>}
      {pro.pro && <span className="badge accent">Pro</span>}
      {Array.isArray(u.restrictedFeatures) && u.restrictedFeatures.length > 0 && <span className="badge warning">Kısıtlı</span>}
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
                <div className="cell-user">
                  <Avatar text={u.displayName || u.email} size="md" />
                  <div style={{ minWidth: 0 }}>
                    <b>{u.displayName || '—'}</b>{u.username && <span className="muted"> @{u.username}</span>}
                    <div className="sub-line">{u.email || u.id}</div>
                  </div>
                </div>
              </td>
              <td className="hide-sm">{PLATFORMS[u.appPlatform] ?? u.appPlatform ?? '—'}{u.appVersion && <div className="sub-line">{u.appVersion} (derleme {u.appBuild})</div>}</td>
              <td><UserBadges u={u} /></td>
              <td className="hide-sm date">{fmtDate(u.lastActiveAt ?? u.lastLoginAt)}</td>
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
  // The restricted filter pages user_moderation; each row is joined with its profile (if any is left).
  const restrictedIds = filter === 'restricted' && !search ? list.docs.map((d) => d.id) : [];
  const restricted = useAsync(() => Promise.all(restrictedIds.map(async (id, i) => (await loadUser(id)) ?? { id, ...list.docs[i].data() })),
    [restrictedIds.join()]);
  const rows: UserRow[] = search ? found.data ?? []
    : filter === 'restricted' ? restricted.data ?? []
    : list.docs.map((d) => ({ id: d.id, ...d.data() }));

  const submit = (e: FormEvent) => {
    e.preventDefault();
    setSearch(term.trim());
  };

  return (
    <>
      <div className="section-head"><div><h1>Kullanıcılar</h1><p>E-posta, kullanıcı kimliği (UID) veya @kullanıcıadı ile arama · sayfa başına 25 kayıt</p></div></div>
      <div className="card stack">
        <form className="toolbar" onSubmit={submit} role="search">
          <div className="search">
            <Icon name="search" />
            <input value={term} onChange={(e) => setTerm(e.target.value)} placeholder="ornek@mail.com, @kullanici veya kullanıcı kimliği" aria-label="Kullanıcı ara" />
          </div>
          <button className="btn primary" type="submit">Ara</button>
          {search && <button className="btn" type="button" onClick={() => { setSearch(''); setTerm(''); }}>Temizle</button>}
        </form>
        {!search && (
          <div className="row" role="group" aria-label="Filtre">
            {(Object.keys(USER_FILTERS) as UserFilter[]).map((f) => (
              <button key={f} className="chip" aria-pressed={f === filter} onClick={() => setFilter(f)}>{USER_FILTERS[f]}</button>
            ))}
          </div>
        )}
      </div>
      <div className="card">
        <div className="card-head">
          <h3>{search ? `“${search}” için sonuçlar` : USER_FILTERS[filter]}</h3>
          <div className="row">
            <button className="btn sm" disabled={!rows.length} onClick={() => exportRows('kullanicilar', rows.map(exportUser), 'csv')}><Icon name="download" />CSV</button>
            <button className="btn sm" disabled={!rows.length} onClick={() => exportRows('kullanicilar', rows.map(exportUser), 'json')}><Icon name="download" />JSON</button>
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
