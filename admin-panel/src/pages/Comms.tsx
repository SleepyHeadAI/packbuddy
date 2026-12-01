import { collection, doc, orderBy, query, serverTimestamp, where, writeBatch } from 'firebase/firestore';
import { FormEvent, useState } from 'react';
import { Empty, ErrorNotice, Modal, Pager } from '../components/ui';
import { auditInBatch } from '../data/audit';
import { evalLive } from '../data/metrics';
import { auth, db } from '../firebase';
import { fmtDate, fmtNumber, str } from '../lib/format';
import { useAsync } from '../lib/reads';
import { usePager } from '../lib/usePager';

/** Same rule as functions `isMarketingBroadcast` and the app's sync engine (ETK / KVKK). */
export const isMarketing = (type: string, targetAction: string) => type !== 'announcement' || targetAction === 'paywall';

const TYPES: Record<string, string> = { announcement: 'Hizmet duyurusu', feature: 'Yeni özellik', campaign: 'Kampanya', discount: 'İndirim' };
const ACTIONS: Record<string, string> = { none: 'Yok', paywall: 'Paywall (Pro)', travel_map: 'Seyahat haritası', vault: 'Kasa', checklist: 'Bavul listesi' };
const AUDIENCES: Record<string, string> = { all: 'Herkes', free_only: 'Yalnızca ücretsiz', pro_only: 'Yalnızca Pro' };

function Composer({ onSent }: { onSent: () => void }) {
  const [f, setF] = useState({ title: '', message: '', type: 'announcement', targetAction: 'none', targetAudience: 'all', discountPercent: '', actionLabel: '' });
  const [confirming, setConfirming] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const [sent, setSent] = useState('');
  const marketing = isMarketing(f.type, f.targetAction);
  const reach = useAsync(() => evalLive(marketing ? { live: 'users', where: [['marketingNotificationsOptIn', '==', true]] } : { live: 'users' }), [marketing]);
  const set = (k: keyof typeof f) => (e: { target: { value: string } }) => setF({ ...f, [k]: e.target.value });

  const send = async () => {
    setBusy(true);
    setError(null);
    try {
      const ref = doc(collection(db, 'broadcast_announcements'));
      const discount = f.type === 'discount' && f.discountPercent ? Math.min(90, Math.max(1, Number(f.discountPercent))) : null;
      const b = writeBatch(db);
      // broadcastPush (Cloud Function) sends the FCM push on create and writes `push` stats back.
      b.set(ref, {
        id: ref.id, title: f.title.trim(), message: f.message.trim(), type: f.type, targetAction: f.targetAction, targetAudience: f.targetAudience,
        discountPercent: discount, actionLabel: f.actionLabel.trim() || null, active: true, sentBy: auth.currentUser?.email ?? '',
        createdAt: serverTimestamp(), timestamp: Date.now(),
      });
      auditInBatch(b, {
        action: 'broadcast_sent', actionTitle: `Toplu duyuru gönderildi: ${f.title.trim()}`, targetUid: 'broadcast_all',
        details: { broadcastId: ref.id, type: f.type, targetAction: f.targetAction, targetAudience: f.targetAudience, marketing, discountPercent: discount },
      });
      await b.commit();
      setSent(`Gönderildi (${ref.id}). Push istatistikleri birkaç saniye içinde geçmişte görünür.`);
      setConfirming(false);
      setF({ ...f, title: '', message: '' });
      onSent();
    } catch (err) {
      setError(err);
    } finally {
      setBusy(false);
    }
  };

  const submit = (e: FormEvent) => {
    e.preventDefault();
    setConfirming(true);
  };

  return (
    <form className="card stack" onSubmit={submit}>
      <div className="card-head"><div><h3>Yeni duyuru / push</h3><p>Uygulama içi banner + FCM push (uygulama kapalıyken de)</p></div></div>
      <div className={`notice ${marketing ? 'warning' : 'success'}`}>
        {marketing
          ? <span><b>Pazarlama iletisi</b> — yalnızca pazarlama bildirimine izin veren (marketingNotificationsOptIn) kullanıcılara push gider. Tahmini erişim: <b>{reach.data !== undefined ? fmtNumber(reach.data) : '…'}</b></span>
          : <span><b>Hizmet duyurusu</b> — pazarlama izni gerekmez; paywall'a yönlendiremez. Tahmini erişim: <b>{reach.data !== undefined ? fmtNumber(reach.data) : '…'}</b> kullanıcı</span>}
      </div>
      <div className="row">
        <label className="field grow">Tür<select value={f.type} onChange={set('type')}>{Object.entries(TYPES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}</select></label>
        <label className="field grow">Hedef ekran<select value={f.targetAction} onChange={set('targetAction')}>{Object.entries(ACTIONS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}</select></label>
        <label className="field grow">Kitle<select value={f.targetAudience} onChange={set('targetAudience')}>{Object.entries(AUDIENCES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}</select></label>
      </div>
      <label className="field">Başlık<input value={f.title} onChange={set('title')} maxLength={80} required /></label>
      <label className="field">Mesaj<textarea value={f.message} onChange={set('message')} maxLength={500} required /></label>
      <div className="row">
        {f.type === 'discount' && <label className="field" style={{ width: 160 }}>İndirim %<input type="number" min={1} max={90} value={f.discountPercent} onChange={set('discountPercent')} /></label>}
        <label className="field grow">Buton metni (isteğe bağlı)<input value={f.actionLabel} onChange={set('actionLabel')} maxLength={30} /></label>
      </div>
      {sent && <div className="notice success" role="status">{sent}</div>}
      <div><button className="btn primary" type="submit">Önizle ve gönder</button></div>
      <Modal open={confirming} title="Duyuruyu gönder" onClose={() => setConfirming(false)} footer={
        <><button className="btn" type="button" onClick={() => setConfirming(false)}>Vazgeç</button><button className="btn primary" type="button" disabled={busy} onClick={send}>{busy ? 'Gönderiliyor…' : 'Gönder'}</button></>
      }>
        <dl className="kv">
          <dt>Sınıf</dt><dd>{marketing ? 'Pazarlama (izinli kullanıcılar)' : 'Hizmet duyurusu (tüm kullanıcılar)'}</dd>
          <dt>Kitle</dt><dd>{AUDIENCES[f.targetAudience]} · tahmini üst sınır {reach.data !== undefined ? fmtNumber(reach.data) : '…'}</dd>
          <dt>Başlık</dt><dd>{f.title}</dd><dt>Mesaj</dt><dd style={{ whiteSpace: 'pre-line' }}>{f.message}</dd>
        </dl>
        <ErrorNotice error={error} />
      </Modal>
    </form>
  );
}

function History({ version }: { version: number }) {
  const pager = usePager(query(collection(db, 'broadcast_announcements'), orderBy('createdAt', 'desc')), `broadcasts:${version}`);
  const [error, setError] = useState<unknown>(null);
  const act = async (fn: () => Promise<void>) => {
    setError(null);
    try {
      await fn();
      pager.reload();
    } catch (err) {
      setError(err);
    }
  };
  return (
    <div className="card">
      <div className="card-head"><h3>Duyuru geçmişi</h3></div>
      <ErrorNotice error={pager.error ?? error} />
      {!pager.docs.length && !pager.loading ? <Empty>Henüz duyuru yok.</Empty> : (
        <div className="table-wrap">
          <table>
            <thead><tr><th>Tarih</th><th>Başlık</th><th>Sınıf</th><th className="num">Alıcı</th><th className="num">Push ✓ / ✗</th><th>Durum</th><th /></tr></thead>
            <tbody>
              {pager.docs.map((d) => {
                const b = d.data();
                const push = b.push as { recipients?: number; successCount?: number; failureCount?: number } | undefined;
                return (
                  <tr key={d.id}>
                    <td className="small">{fmtDate(b.createdAt ?? b.timestamp)}</td>
                    <td><b>{str(b.title)}</b><div className="muted small">{TYPES[str(b.type)] ?? str(b.type)} · {AUDIENCES[str(b.targetAudience)] ?? ''}</div></td>
                    <td>{isMarketing(str(b.type), str(b.targetAction)) ? <span className="badge warning">Pazarlama</span> : <span className="badge success">Duyuru</span>}</td>
                    <td className="num">{push ? fmtNumber(push.recipients ?? 0) : '…'}</td>
                    <td className="num">{push ? `${fmtNumber(push.successCount ?? 0)} / ${fmtNumber(push.failureCount ?? 0)}` : '—'}</td>
                    <td>{b.active === false ? <span className="badge">Pasif</span> : <span className="badge accent">Aktif</span>}</td>
                    <td><div className="row" style={{ justifyContent: 'flex-end', flexWrap: 'nowrap' }}>
                      <button className="btn sm" onClick={() => act(async () => {
                        const batch = writeBatch(db);
                        batch.update(d.ref, { active: b.active === false, updatedAt: serverTimestamp() });
                        auditInBatch(batch, { action: 'broadcast_toggle', actionTitle: b.active === false ? 'Duyuru etkinleştirildi' : 'Duyuru durduruldu', targetUid: d.id });
                        await batch.commit();
                      })}>{b.active === false ? 'Etkinleştir' : 'Durdur'}</button>
                      <button className="btn sm" onClick={() => confirm('Duyuru silinsin mi?') && act(async () => {
                        const batch = writeBatch(db);
                        batch.delete(d.ref);
                        auditInBatch(batch, { action: 'broadcast_delete', actionTitle: `Duyuru silindi: ${str(b.title)}`, targetUid: d.id });
                        await batch.commit();
                      })}>Sil</button>
                    </div></td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
      <Pager page={pager.page} hasMore={pager.hasMore} onPrev={pager.prev} onNext={pager.next} loading={pager.loading} />
    </div>
  );
}

const MAIL_STATES = ['', 'SUCCESS', 'ERROR', 'PROCESSING', 'RETRY'];

function MailQueue() {
  const [state, setState] = useState('');
  const base = collection(db, 'mail');
  const q = state ? query(base, where('delivery.state', '==', state)) : query(base, orderBy('createdAt', 'desc'));
  const pager = usePager(q, `mail:${state}`);
  return (
    <div className="card">
      <div className="card-head">
        <div><h3>E-posta kuyruğu</h3><p>Trigger Email (mail koleksiyonu) · kullanıcı uyarıları ve inaktiflik e-postaları</p></div>
        <select value={state} onChange={(e) => setState(e.target.value)} style={{ width: 170 }} aria-label="Teslim durumu">
          {MAIL_STATES.map((s) => <option key={s} value={s}>{s || 'Tümü (yeni → eski)'}</option>)}
        </select>
      </div>
      <ErrorNotice error={pager.error} />
      {!pager.docs.length && !pager.loading ? <Empty>Kayıt yok.</Empty> : (
        <div className="table-wrap">
          <table>
            <thead><tr><th>Tarih</th><th>Alıcı</th><th>Tür / konu</th><th>Teslim</th></tr></thead>
            <tbody>
              {pager.docs.map((d) => {
                const m = d.data();
                const delivery = m.delivery as { state?: string; error?: string } | undefined;
                return (
                  <tr key={d.id}>
                    <td className="small">{fmtDate(m.createdAt)}</td>
                    <td className="small">{Array.isArray(m.to) ? m.to.join(', ') : str(m.to)}{m.targetUid && <div><a href={`#/users/${m.targetUid}`}>profil</a></div>}</td>
                    <td><span className="badge">{str(m.type)}</span><div className="small">{str(m.message?.subject)}</div></td>
                    <td>{delivery?.state === 'ERROR' ? <span className="badge danger" title={delivery.error}>Hata</span> : <span className="badge">{delivery?.state ?? 'Bekliyor'}</span>}</td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
      <Pager page={pager.page} hasMore={pager.hasMore} onPrev={pager.prev} onNext={pager.next} loading={pager.loading} />
    </div>
  );
}

export function CommsPage() {
  const [version, setVersion] = useState(0);
  return (
    <>
      <div className="section-head"><h1>Duyuru, Push & E-posta</h1><p>Kullanıcıya özel uyarılar kullanıcı detay sayfasından gönderilir.</p></div>
      <Composer onSent={() => setVersion((v) => v + 1)} />
      <History version={version} />
      <MailQueue />
    </>
  );
}
