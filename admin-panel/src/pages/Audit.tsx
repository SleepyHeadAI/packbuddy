import { collection, orderBy, query, QueryConstraint, Timestamp, where } from 'firebase/firestore';
import { FormEvent, useState } from 'react';
import { Empty, ErrorNotice, Icon, Modal, Pager } from '../components/ui';
import { db } from '../firebase';
import { exportRows } from '../lib/export';
import { fmtDate, str, toMillis } from '../lib/format';
import { usePager } from '../lib/usePager';

const ACTIONS = [
  'view_vault_document', 'delete_document', 'pro_grant', 'pro_revoke', 'ban_user', 'unban_user', 'restrict_feature', 'send_warning',
  'cancel_deletion', 'purge_user', 'remove_friendship', 'broadcast_sent', 'broadcast_toggle', 'broadcast_delete', 'feedback_status',
  'feedback_delete', 'remote_config_publish', 'inactivity_scan', 'consent_residue_cleanup',
];

/** Badge tone per audit action: destructive red, restoring green, vault access amber. */
function tone(action: string): string {
  if (/^(unban|cancel|pro_grant)/.test(action)) return 'success';
  if (/delete|purge|ban_user|revoke|restrict/.test(action)) return 'danger';
  return action === 'view_vault_document' ? 'warning' : '';
}

interface Filters { field: '' | 'action' | 'adminEmail' | 'targetUid'; value: string; from: string; to: string }

/** One equality filter + optional date range, newest first (composite indexes in firestore.indexes.json). */
function auditQuery(f: Filters) {
  const c: QueryConstraint[] = [];
  if (f.field && f.value.trim()) c.push(where(f.field, '==', f.value.trim()));
  if (f.from) c.push(where('createdAt', '>=', Timestamp.fromDate(new Date(`${f.from}T00:00:00`))));
  if (f.to) c.push(where('createdAt', '<', Timestamp.fromMillis(new Date(`${f.to}T00:00:00`).getTime() + 86_400_000)));
  return query(collection(db, 'admin_audit_logs'), ...c, orderBy('createdAt', 'desc'));
}

export function AuditPage() {
  const [draft, setDraft] = useState<Filters>({ field: '', value: '', from: '', to: '' });
  const [filters, setFilters] = useState(draft);
  const pager = usePager(auditQuery(filters), `audit:${JSON.stringify(filters)}`);
  const [detail, setDetail] = useState<Record<string, unknown> | null>(null);
  const rows = pager.docs.map((d) => ({ id: d.id, ...d.data() }) as Record<string, unknown> & { id: string });

  const apply = (e: FormEvent) => {
    e.preventDefault();
    setFilters(draft);
  };
  const exportable = rows.map((r) => ({
    id: r.id, createdAt: new Date(toMillis(r.createdAt ?? r.timestamp)).toISOString(), action: r.action, actionTitle: r.actionTitle,
    adminEmail: r.adminEmail, targetUid: r.targetUid, targetUserEmail: r.targetUserEmail ?? '', source: r.source ?? 'mobile', details: r.details,
  }));

  return (
    <>
      <div className="section-head"><div><h1>Denetim kayıtları</h1><p>admin_audit_logs · ekleme-yalnızca, sunucu zaman damgalı</p></div></div>
      <form className="card toolbar" onSubmit={apply}>
        <label className="field" style={{ width: 170 }}>Filtre
          <select value={draft.field} onChange={(e) => setDraft({ ...draft, field: e.target.value as Filters['field'], value: '' })}>
            <option value="">Yok</option><option value="action">İşlem</option><option value="adminEmail">Yönetici e-postası</option><option value="targetUid">Hedef UID</option>
          </select>
        </label>
        {draft.field === 'action' ? (
          <label className="field" style={{ width: 230 }}>İşlem<select value={draft.value} onChange={(e) => setDraft({ ...draft, value: e.target.value })}>
            <option value="" />{ACTIONS.map((a) => <option key={a} value={a}>{a}</option>)}</select></label>
        ) : draft.field ? (
          <label className="field grow" style={{ maxWidth: 300 }}>Değer<input value={draft.value} onChange={(e) => setDraft({ ...draft, value: e.target.value })} /></label>
        ) : null}
        <label className="field" style={{ width: 160 }}>Başlangıç<input type="date" value={draft.from} onChange={(e) => setDraft({ ...draft, from: e.target.value })} /></label>
        <label className="field" style={{ width: 160 }}>Bitiş<input type="date" value={draft.to} onChange={(e) => setDraft({ ...draft, to: e.target.value })} /></label>
        <button className="btn primary" type="submit">Uygula</button>
        <button className="btn" type="button" onClick={() => { const empty: Filters = { field: '', value: '', from: '', to: '' }; setDraft(empty); setFilters(empty); }}>Sıfırla</button>
      </form>
      <div className="card">
        <div className="card-head">
          <h3>Kayıtlar</h3>
          <div className="row">
            <button className="btn sm" disabled={!rows.length} onClick={() => exportRows('denetim', exportable, 'csv')}><Icon name="download" />CSV</button>
            <button className="btn sm" disabled={!rows.length} onClick={() => exportRows('denetim', exportable, 'json')}><Icon name="download" />JSON</button>
          </div>
        </div>
        <ErrorNotice error={pager.error} />
        {!rows.length && !pager.loading ? <Empty>Kayıt yok.</Empty> : (
          <div className="table-wrap">
            <table>
              <thead><tr><th>Zaman</th><th>İşlem</th><th className="hide-sm">Yönetici</th><th>Hedef</th></tr></thead>
              <tbody>
                {rows.map((r) => (
                  <tr key={r.id} className="clickable" tabIndex={0} onClick={() => setDetail(r)} onKeyDown={(e) => e.key === 'Enter' && setDetail(r)}>
                    <td className="date">{fmtDate(r.createdAt ?? r.timestamp)}</td>
                    <td><span className={`badge ${tone(str(r.action))}`}>{str(r.action)}</span><div className="sub-line">{str(r.actionTitle)}</div></td>
                    <td className="hide-sm muted">{str(r.adminEmail)}</td>
                    <td>{str(r.targetUserEmail) || <code>{str(r.targetUid)}</code>}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
        <Pager page={pager.page} hasMore={pager.hasMore} onPrev={pager.prev} onNext={pager.next} loading={pager.loading} />
      </div>
      <Modal open={!!detail} title={str(detail?.actionTitle) || 'Kayıt'} onClose={() => setDetail(null)}>
        {detail && (
          <>
            <dl className="kv">
              <dt>Zaman</dt><dd>{fmtDate(detail.createdAt ?? detail.timestamp)}</dd>
              <dt>İşlem</dt><dd>{str(detail.action)}</dd>
              <dt>Yönetici</dt><dd>{str(detail.adminEmail)}</dd>
              <dt>Hedef</dt><dd>{str(detail.targetUid)} {str(detail.targetUserEmail)} {typeof detail.targetUid === 'string' && !detail.targetUid.includes('_') && <a href={`#/users/${detail.targetUid}`}>profil</a>}</dd>
              <dt>Kaynak</dt><dd>{str(detail.source) || 'mobil (eski)'}</dd>
            </dl>
            <pre className="mono code-block">{JSON.stringify(detail.details ?? {}, null, 2)}</pre>
          </>
        )}
      </Modal>
    </>
  );
}
