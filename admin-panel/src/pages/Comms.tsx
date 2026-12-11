import { collection, doc, orderBy, query, serverTimestamp, where, writeBatch } from 'firebase/firestore';
import { FormEvent, useState } from 'react';
import { Empty, ErrorNotice, Icon, Modal, Pager } from '../components/ui';
import { auditInBatch } from '../data/audit';
import { evalLive, labelFor } from '../data/metrics';
import type { Clause, LiveMetric } from '../config/featureRegistry';
import { auth, db } from '../firebase';
import { fmtDate, fmtNumber, str } from '../lib/format';
import { useAsync } from '../lib/reads';
import { usePager } from '../lib/usePager';

/** Same rule as functions `isMarketingBroadcast` and the app's sync engine (ETK / KVKK). */
export const isMarketing = (type: string, targetAction: string) => type !== 'announcement' || targetAction === 'paywall';

const TYPES: Record<string, string> = { announcement: 'Hizmet duyurusu', feature: 'Yeni özellik', campaign: 'Kampanya', discount: 'İndirim' };
const ACTIONS: Record<string, string> = { none: 'Yok', paywall: 'Pro satın alma ekranı (paywall)', travel_map: 'Seyahat haritası', vault: 'Kasa', checklist: 'Bavul listesi' };
const AUDIENCES: Record<string, string> = { all: 'Herkes', free_only: 'Yalnızca ücretsiz', pro_only: 'Yalnızca Pro' };
/** The app's 20 languages (lib/l10n). */
export const APP_LANGUAGES = ['tr', 'en', 'de', 'fr', 'es', 'it', 'pt', 'ru', 'zh', 'ja', 'ko', 'ar', 'hi', 'nl', 'el', 'sv', 'pl', 'id', 'th', 'vi'] as const;

export interface AudienceForm { targetAudience: string; targetLanguage: string; targetUpcomingTrip: boolean; targetProGate7d: boolean }

/** O10: extended filters reach analytics-consent users only (functions `matchesAudience`, app `BroadcastAudience`). */
export const isExtended = (f: AudienceForm) => f.targetLanguage !== '' || f.targetUpcomingTrip || f.targetProGate7d;

/**
 * Reach upper bound as one count() aggregation: equality filters only (consent, marketing,
 * language), so no composite index; trip / Pro-gate dates are checked when the push is sent.
 */
export function reachMetric(marketing: boolean, f: AudienceForm): LiveMetric {
  const where: Clause[] = [];
  if (marketing) where.push(['marketingNotificationsOptIn', '==', true]);
  if (isExtended(f)) where.push(['legalAnalyticsConsent', '==', true]);
  if (f.targetLanguage) where.push(['appLanguage', '==', f.targetLanguage]);
  return where.length ? { live: 'users', where } : { live: 'users' };
}

export function audienceText(f: AudienceForm): string {
  return [
    AUDIENCES[f.targetAudience] ?? f.targetAudience,
    f.targetLanguage && `dil: ${labelFor(f.targetLanguage, 'language')}`,
    f.targetUpcomingTrip && 'yaklaşan seyahati olanlar',
    f.targetProGate7d && 'son 7 günde Pro sınırına takılanlar',
    isExtended(f) && 'yalnızca analitik rızası verenler',
  ].filter(Boolean).join(' · ');
}
/** Trigger Email `delivery.state` → label and badge tone (no state yet = waiting for the extension). */
const MAIL_TYPES: Record<string, string> = {
  admin_custom_warning: 'Yönetici bildirimi', admin_warning: 'Yönetici uyarısı', inactivity_warning_5th_month: 'İnaktiflik uyarısı',
  inactivity_purged_6_months: 'İnaktiflik nedeniyle silindi', vault_pin_reset_code: 'Kasa PIN sıfırlama kodu',
};
const DELIVERY: Record<string, [string, string]> = {
  SUCCESS: ['Gönderildi', 'success'], ERROR: ['Hata', 'danger'], PROCESSING: ['İşleniyor', 'info'], RETRY: ['Yeniden deneniyor', 'warning'], PENDING: ['Bekliyor', ''],
};

function Composer({ onSent }: { onSent: () => void }) {
  const [f, setF] = useState({
    title: '', message: '', type: 'announcement', targetAction: 'none', targetAudience: 'all', discountPercent: '', actionLabel: '',
    targetLanguage: '', targetUpcomingTrip: false, targetProGate7d: false,
  });
  const [confirming, setConfirming] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const [sent, setSent] = useState('');
  const marketing = isMarketing(f.type, f.targetAction);
  const extended = isExtended(f);
  const reach = useAsync(() => evalLive(reachMetric(marketing, f)), [marketing, extended, f.targetLanguage]);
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
        targetLanguage: f.targetLanguage || null, targetUpcomingTrip: f.targetUpcomingTrip, targetProGate7d: f.targetProGate7d,
        discountPercent: discount, actionLabel: f.actionLabel.trim() || null, active: true, sentBy: auth.currentUser?.email ?? '',
        createdAt: serverTimestamp(), timestamp: Date.now(),
      });
      auditInBatch(b, {
        action: 'broadcast_sent', actionTitle: `Toplu duyuru gönderildi: ${f.title.trim()}`, targetUid: 'broadcast_all',
        details: {
          broadcastId: ref.id, type: f.type, targetAction: f.targetAction, targetAudience: f.targetAudience, marketing, discountPercent: discount,
          targetLanguage: f.targetLanguage || null, targetUpcomingTrip: f.targetUpcomingTrip, targetProGate7d: f.targetProGate7d,
        },
      });
      await b.commit();
      setSent(`Gönderildi (${ref.id}). Bildirim istatistikleri birkaç saniye içinde geçmişte görünür.`);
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
      <div className="card-head"><div><h3>Yeni duyuru / anlık bildirim</h3><p>Uygulama içi duyuru şeridi + telefona anlık bildirim (push, uygulama kapalıyken de gelir)</p></div></div>
      <div className={`notice ${marketing ? 'warning' : 'success'}`}>
        {marketing
          ? <span><b>Pazarlama iletisi</b> — anlık bildirim yalnızca pazarlama bildirimine izin veren kullanıcılara gider (ETK / KVKK). Tahmini erişim: <b>{reach.data !== undefined ? fmtNumber(reach.data) : '…'}</b></span>
          : <span><b>Hizmet duyurusu</b> — pazarlama izni gerekmez; Pro satın alma ekranına yönlendiremez. Tahmini erişim: <b>{reach.data !== undefined ? fmtNumber(reach.data) : '…'}</b> kullanıcı</span>}
      </div>
      <div className="form-grid">
        <label className="field">Tür<select value={f.type} onChange={set('type')}>{Object.entries(TYPES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}</select></label>
        <label className="field">Hedef ekran<select value={f.targetAction} onChange={set('targetAction')}>{Object.entries(ACTIONS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}</select></label>
        <label className="field">Kitle<select value={f.targetAudience} onChange={set('targetAudience')}>{Object.entries(AUDIENCES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}</select></label>
        <label className="field">Dil<select value={f.targetLanguage} onChange={set('targetLanguage')}>
          <option value="">Tüm diller</option>
          {APP_LANGUAGES.map((k) => <option key={k} value={k}>{labelFor(k, 'language')}</option>)}
        </select></label>
      </div>
      <div className="row" style={{ flexWrap: 'wrap', gap: 16 }}>
        <label className="check"><input type="checkbox" checked={f.targetUpcomingTrip} onChange={(e) => setF({ ...f, targetUpcomingTrip: e.target.checked })} />Yaklaşan seyahati olanlar</label>
        <label className="check"><input type="checkbox" checked={f.targetProGate7d} onChange={(e) => setF({ ...f, targetProGate7d: e.target.checked })} />Son 7 günde Pro sınırına takılanlar</label>
      </div>
      {extended && <div className="notice" role="note">Dil, seyahat ve Pro sınırı filtreleri yalnızca <b>analitik rızası veren</b> kullanıcılara ulaşır (KVKK / GDPR). Tahmini erişim bir üst sınırdır; tarih koşulları gönderimde uygulanır.</div>}
      <label className="field">Başlık<input value={f.title} onChange={set('title')} maxLength={80} required /></label>
      <label className="field">Mesaj<textarea value={f.message} onChange={set('message')} maxLength={500} required /></label>
      <div className="form-grid">
        {f.type === 'discount' && <label className="field">İndirim %<input type="number" min={1} max={90} value={f.discountPercent} onChange={set('discountPercent')} /></label>}
        <label className="field">Buton metni (isteğe bağlı)<input value={f.actionLabel} onChange={set('actionLabel')} maxLength={30} /></label>
      </div>
      {sent && <div className="notice success" role="status">{sent}</div>}
      <div className="row" style={{ justifyContent: 'flex-end' }}><button className="btn primary" type="submit"><Icon name="comms" />Önizle ve gönder</button></div>
      <Modal open={confirming} title="Duyuruyu gönder" onClose={() => setConfirming(false)} footer={
        <><button className="btn" type="button" onClick={() => setConfirming(false)}>Vazgeç</button><button className="btn primary" type="button" disabled={busy} onClick={send}>{busy ? 'Gönderiliyor…' : 'Gönder'}</button></>
      }>
        <dl className="kv">
          <dt>Sınıf</dt><dd>{marketing ? 'Pazarlama (izinli kullanıcılar)' : 'Hizmet duyurusu (tüm kullanıcılar)'}</dd>
          <dt>Kitle</dt><dd>{audienceText(f)} · tahmini üst sınır {reach.data !== undefined ? fmtNumber(reach.data) : '…'}</dd>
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
      <div className="card-head"><div><h3>Duyuru geçmişi</h3><p>Anlık bildirim istatistikleri gönderimden birkaç saniye sonra görünür</p></div></div>
      <ErrorNotice error={pager.error ?? error} />
      {!pager.docs.length && !pager.loading ? <Empty>Henüz duyuru yok.</Empty> : (
        <div className="table-wrap">
          <table>
            <thead><tr><th>Tarih</th><th>Başlık</th><th>Sınıf</th><th className="num">Alıcı</th><th className="num" title="Anlık bildirim: teslim edilen / başarısız">Bildirim ✓ / ✗</th><th>Durum</th><th><span className="hide-sm">İşlem</span></th></tr></thead>
            <tbody>
              {pager.docs.map((d) => {
                const b = d.data();
                const push = b.push as { recipients?: number; successCount?: number; failureCount?: number } | undefined;
                return (
                  <tr key={d.id}>
                    <td className="date">{fmtDate(b.createdAt ?? b.timestamp)}</td>
                    <td><b>{str(b.title)}</b><div className="sub-line">{TYPES[str(b.type)] ?? str(b.type)} · {audienceText({
                      targetAudience: str(b.targetAudience) || 'all', targetLanguage: str(b.targetLanguage),
                      targetUpcomingTrip: b.targetUpcomingTrip === true, targetProGate7d: b.targetProGate7d === true,
                    })}</div></td>
                    <td>{isMarketing(str(b.type), str(b.targetAction)) ? <span className="badge warning">Pazarlama</span> : <span className="badge info">Duyuru</span>}</td>
                    <td className="num">{push ? fmtNumber(push.recipients ?? 0) : '…'}</td>
                    <td className="num">{push ? `${fmtNumber(push.successCount ?? 0)} / ${fmtNumber(push.failureCount ?? 0)}` : '—'}</td>
                    <td>{b.active === false ? <span className="badge dot">Pasif</span> : <span className="badge success dot">Aktif</span>}</td>
                    <td className="actions"><div className="row">
                      <button className="btn sm" onClick={() => act(async () => {
                        const batch = writeBatch(db);
                        batch.update(d.ref, { active: b.active === false, updatedAt: serverTimestamp() });
                        auditInBatch(batch, { action: 'broadcast_toggle', actionTitle: b.active === false ? 'Duyuru etkinleştirildi' : 'Duyuru durduruldu', targetUid: d.id });
                        await batch.commit();
                      })}>{b.active === false ? 'Etkinleştir' : 'Durdur'}</button>
                      <button className="btn sm danger-soft" onClick={() => confirm('Duyuru silinsin mi?') && act(async () => {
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
        <div><h3>E-posta kuyruğu</h3><p>Sistemin gönderdiği e-postalar (kullanıcı uyarıları, inaktiflik bildirimleri) ve teslim durumları</p></div>
        <select value={state} onChange={(e) => setState(e.target.value)} style={{ width: 200 }} aria-label="Teslim durumu">
          {MAIL_STATES.map((s) => <option key={s} value={s}>{s ? DELIVERY[s][0] : 'Tümü (yeni → eski)'}</option>)}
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
                const [label, tone] = DELIVERY[delivery?.state ?? 'PENDING'] ?? [str(delivery?.state), ''];
                return (
                  <tr key={d.id}>
                    <td className="date">{fmtDate(m.createdAt)}</td>
                    <td>{Array.isArray(m.to) ? m.to.join(', ') : str(m.to)}{m.targetUid && <div className="sub-line"><a href={`#/users/${m.targetUid}`}>Profil</a></div>}</td>
                    <td><span className="badge" title={`Kod: ${str(m.type)}`}>{MAIL_TYPES[str(m.type)] ?? str(m.type)}</span><div className="sub-line">{str(m.message?.subject)}</div></td>
                    <td><span className={`badge dot ${tone}`} title={delivery?.error}>{label}</span></td>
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
      <div className="section-head"><div><h1>Duyuru, Anlık Bildirim & E-posta</h1><p>Kullanıcıya özel uyarılar kullanıcı detay sayfasından gönderilir.</p></div></div>
      <div className="split">
        <Composer onSent={() => setVersion((v) => v + 1)} />
        <History version={version} />
      </div>
      <MailQueue />
    </>
  );
}
