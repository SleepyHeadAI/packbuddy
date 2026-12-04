import { collection, doc, DocumentData, orderBy, query, where } from 'firebase/firestore';
import { FormEvent, ReactNode, useState } from 'react';
import { Avatar, Empty, ErrorNotice, Icon, Modal, Pager } from '../components/ui';
import { VaultViewer } from '../components/VaultViewer';
import { STATE_LABELS } from '../config/featureRegistry';
import { evalLive, labelFor } from '../data/metrics';
import {
  cancelDeletion, deleteNotice, deleteVaultDocument, grantPro, moderate, Moderation, Notice, NOTICE_LIMIT, noticeStatus, proStatus, purgeUser,
  recentNotices, removeFriendship, RESTRICTABLE, revokePro, sendNotice, UserRow,
} from '../data/users';
import { db, reasonOf } from '../firebase';
import { fmtBytes, fmtDate, fmtNumber, str } from '../lib/format';
import { getOne, invalidate, useAsync } from '../lib/reads';
import { navigate } from '../lib/route';
import { usePager } from '../lib/usePager';
import { PLATFORMS, UserBadges } from './Users';

const yes = (v: unknown) => (v === true ? 'Evet' : v === false ? 'Hayır' : 'Yanıt yok');
const PROVIDERS: Record<string, string> = { 'google.com': 'Google', password: 'E-posta ve şifre', 'apple.com': 'Apple' };
const THEMES: Record<string, string> = { light: 'Açık', dark: 'Koyu', system: 'Sistem' };
const PLANS: Record<string, string> = { packbuddy_pro_monthly: 'Pro aylık', packbuddy_pro_annual: 'Pro yıllık' };
const BANS: Record<string, string> = { temporary: 'Geçici engel', permanent: 'Kalıcı engel' };
const DELETION: Record<string, string> = { none: 'Yok', pending_deletion: 'Silme bekliyor' };
const FRIEND: Record<string, string> = { accepted: 'Arkadaş', pending: 'İstek bekliyor', blocked: 'Engellendi' };
const name = (map: Record<string, string>, v: unknown) => map[str(v)] ?? str(v);

function Kv({ items }: { items: Array<[string, ReactNode]> }) {
  return <dl className="kv">{items.map(([k, v]) => <FragmentRow key={k} k={k} v={v} />)}</dl>;
}
const FragmentRow = ({ k, v }: { k: string; v: ReactNode }) => <><dt>{k}</dt><dd>{v === '' || v === undefined || v === null ? '—' : v}</dd></>;

const OWNED = [['trips', 'Seyahat'], ['documents', 'Kasa belgesi'], ['expenses', 'Harcama'], ['checklist_items', 'Bavul öğesi'], ['itinerary_items', 'Aktivite']] as const;

function useAction(onDone: () => void) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const [ok, setOk] = useState('');
  const run = async (label: string, fn: () => Promise<unknown>) => {
    setBusy(true);
    setError(null);
    setOk('');
    try {
      await fn();
      setOk(label);
      onDone();
    } catch (err) {
      setError(err);
    } finally {
      setBusy(false);
    }
  };
  return { busy, error, ok, run };
}

function ProCard({ u, act }: { u: UserRow; act: ReturnType<typeof useAction> }) {
  const [days, setDays] = useState('30');
  const pro = proStatus(u);
  return (
    <div className="card stack anchor" id="ud-pro">
      <h3>Pro yetkisi (destek)</h3>
      <p className="small muted">Durum: <b>{pro.pro ? 'Pro' : 'Ücretsiz'}</b> · kaynak: {pro.source}{pro.expiresAt ? ` · bitiş ${fmtDate(pro.expiresAt)}` : ''}</p>
      <div className="row">
        <select value={days} onChange={(e) => setDays(e.target.value)} style={{ width: 150 }} aria-label="Süre">
          <option value="30">30 gün</option><option value="90">90 gün</option><option value="365">1 yıl</option><option value="0">Süresiz</option>
        </select>
        <button className="btn primary" disabled={act.busy} onClick={() => act.run('Pro tanımlandı', () => grantPro(u, Number(days) || null))}>Pro tanımla</button>
        <button className="btn" disabled={act.busy || u.adminGrantedPro !== true && !['isPremium', 'is_premium', 'isPro', 'pro'].some((k) => u[k] === true)}
          onClick={() => act.run('Pro kaldırıldı', () => revokePro(u))}>Kaldır</button>
      </div>
      <p className="small muted">Google Play aboneliği buradan değiştirilemez; burada yalnızca yöneticinin tanımladığı Pro (ve bitiş tarihi) değişir.</p>
    </div>
  );
}

function ModerationCard({ u, act }: { u: UserRow; act: ReturnType<typeof useAction> }) {
  const [m, setM] = useState<Moderation>({
    banStatus: u.banStatus === 'temporary' || u.banStatus === 'permanent' ? u.banStatus : 'none',
    banExpiresAt: u.banExpiresAt ?? null,
    banReason: u.banReason ?? null,
    restrictedFeatures: Array.isArray(u.restrictedFeatures) ? u.restrictedFeatures : [],
  });
  const preset = (days: number) => setM({ ...m, banExpiresAt: new Date(Date.now() + days * 86_400_000).toISOString() });
  const toggle = (k: string) => setM({ ...m, restrictedFeatures: m.restrictedFeatures.includes(k) ? m.restrictedFeatures.filter((x) => x !== k) : [...m.restrictedFeatures, k] });
  const invalid = m.banStatus === 'temporary' && !m.banExpiresAt;
  return (
    <div className="card stack anchor" id="ud-moderation">
      <h3>Moderasyon</h3>
      <div className="row">
        {(['none', 'temporary', 'permanent'] as const).map((s) => (
          <label key={s} className="check"><input type="radio" name="ban" checked={m.banStatus === s} onChange={() => setM({ ...m, banStatus: s, banExpiresAt: s === 'temporary' ? m.banExpiresAt : null })} />
            {{ none: 'Engel yok', temporary: 'Geçici engel', permanent: 'Kalıcı engel' }[s]}</label>
        ))}
      </div>
      {m.banStatus === 'temporary' && (
        <div className="row">
          <button className="btn sm" onClick={() => preset(1)}>24 saat</button>
          <button className="btn sm" onClick={() => preset(7)}>7 gün</button>
          <button className="btn sm" onClick={() => preset(30)}>30 gün</button>
          <span className="small muted">Bitiş: {fmtDate(m.banExpiresAt)}</span>
        </div>
      )}
      {m.banStatus !== 'none' && (
        <label className="field">Gerekçe (kullanıcıya gösterilir)
          <input value={m.banReason ?? ''} maxLength={300} onChange={(e) => setM({ ...m, banReason: e.target.value || null })} />
        </label>
      )}
      <fieldset style={{ border: 0, padding: 0, margin: 0 }}>
        <legend className="small muted" style={{ marginBottom: 6 }}>Özellik kısıtları</legend>
        <div className="row">{Object.entries(RESTRICTABLE).map(([k, label]) => (
          <label key={k} className="check" style={{ minWidth: 170 }}><input type="checkbox" checked={m.restrictedFeatures.includes(k)} onChange={() => toggle(k)} />{label}</label>
        ))}</div>
      </fieldset>
      <div><button className="btn primary" disabled={act.busy || invalid} onClick={() => act.run('Moderasyon kaydedildi', () => moderate(u, m))}>Kaydet</button></div>
    </div>
  );
}

const PRESETS: Record<string, [string, string]> = {
  general: ['PackBuddy hesabınız hakkında', ''],
  policy: ['Kullanım koşulları uyarısı', 'Hesabınızda kullanım koşullarımıza aykırı bir etkinlik tespit edildi. Lütfen koşullarımızı gözden geçirin.'],
  security: ['Hesap güvenliği bildirimi', 'Hesabınızda olağandışı bir etkinlik fark ettik. Lütfen şifrenizi değiştirin ve cihazlarınızı kontrol edin.'],
  inactivity: ['Hesap inaktiflik hatırlatması', 'Hesabınızı korumak için lütfen PackBuddy uygulamasına giriş yapın.'],
  billing: ['Abonelik bildirimi', ''],
};

function NoticeCard({ u, act }: { u: UserRow; act: ReturnType<typeof useAction> }) {
  const [type, setType] = useState('general');
  const [title, setTitle] = useState(PRESETS.general[0]);
  const [message, setMessage] = useState('');
  const [inApp, setInApp] = useState(true);
  const [email, setEmail] = useState(false);
  const submit = (e: FormEvent) => {
    e.preventDefault();
    act.run('Bildirim gönderildi', () => sendNotice({ uid: u.id, title, message, warningType: type, inApp, email }));
  };
  return (
    <form className="card stack anchor" id="ud-notice" onSubmit={submit}>
      <h3>Kullanıcıya bildirim / uyarı</h3>
      <p className="small muted">Hesap/hizmet bildirimi: pazarlama izni gerekmez. Uygulama içi bildirim + anlık bildirim (push) ve/veya kullanıcının dilinde e-posta.</p>
      <div className="row">
        <select value={type} style={{ width: 200 }} aria-label="Tür" onChange={(e) => { setType(e.target.value); setTitle(PRESETS[e.target.value][0]); setMessage(PRESETS[e.target.value][1]); }}>
          <option value="general">Genel</option><option value="policy">Kural ihlali</option><option value="security">Güvenlik</option>
          <option value="inactivity">İnaktiflik</option><option value="billing">Abonelik</option>
        </select>
        <label className="check"><input type="checkbox" checked={inApp} onChange={(e) => setInApp(e.target.checked)} />Uygulama içi + anlık bildirim</label>
        <label className="check"><input type="checkbox" checked={email} disabled={!u.email} onChange={(e) => setEmail(e.target.checked)} />E-posta</label>
      </div>
      <label className="field">Başlık<input value={title} maxLength={120} required onChange={(e) => setTitle(e.target.value)} /></label>
      <label className="field">Mesaj<textarea value={message} maxLength={2000} required onChange={(e) => setMessage(e.target.value)} /></label>
      <div><button className="btn primary" type="submit" disabled={act.busy || (!inApp && !email)}>Gönder</button></div>
    </form>
  );
}

/** Compact list under the notice form: what was sent, whether the app delivered it, and withdraw. */
function NoticeHistory({ u, act }: { u: UserRow; act: ReturnType<typeof useAction> }) {
  const [removed, setRemoved] = useState<string[]>([]);
  // Reloads when a new in-app notice moves `latestAdminWarning` (and on "Yenile").
  const list = useAsync(() => recentNotices(u.id), [u.id, str(u.latestAdminWarning?.id)]);
  const rows = (list.data ?? []).filter((n) => !removed.includes(n.id));
  const withdraw = (n: Notice) =>
    confirm(`"${str(n.title)}" silinsin mi? Henüz almamış cihazlarda bildirim çıkmaz; telefonda zaten gösterildiyse oradan geri alınamaz.`) &&
    act.run('Uyarı silindi', async () => {
      await deleteNotice(u, n);
      setRemoved((r) => [...r, n.id]);
    });
  return (
    <div className="card stack" id="ud-notices">
      <h3>Gönderilen uyarılar <span className="small muted">(son {NOTICE_LIMIT})</span></h3>
      <ErrorNotice error={list.error} />
      {list.loading && !list.data ? <span className="skeleton" style={{ width: '100%', height: 72 }} /> : !rows.length ? <Empty>Uygulama içi uyarı yok.</Empty> : (
        <div className="table-wrap">
          <table>
            <thead><tr><th>Uyarı</th><th>Gönderim</th><th>Durum</th><th /></tr></thead>
            <tbody>
              {rows.map((n) => {
                const s = noticeStatus(n);
                return (
                  <tr key={n.id}>
                    <td><b>{str(n.title)}</b><div className="small muted" style={{ maxWidth: 260, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }} title={str(n.message)}>{str(n.message)}</div></td>
                    <td className="small">{fmtDate(n.timestamp ?? n.createdAt)}</td>
                    <td><span className={`badge ${s.tone}`}>{s.label}</span></td>
                    <td className="actions"><button className="btn sm danger-soft" disabled={act.busy} onClick={() => withdraw(n)}>Sil / Geri çek</button></td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}

function DangerCard({ u, act }: { u: UserRow; act: ReturnType<typeof useAction> }) {
  const [open, setOpen] = useState(false);
  const [confirm, setConfirm] = useState('');
  const [reason, setReason] = useState('');
  return (
    <div className="card stack danger-zone anchor" id="ud-danger">
      <h3>Hesap işlemleri</h3>
      {u.deletionStatus === 'pending_deletion' && (
        <div className="row"><span className="small">Silme talebi: {fmtDate(u.scheduledPermanentDeletionAt)}</span>
          <button className="btn" disabled={act.busy} onClick={() => act.run('Silme talebi iptal edildi', () => cancelDeletion(u))}>Silme talebini iptal et</button></div>
      )}
      <div><button className="btn danger" onClick={() => setOpen(true)}>Kalıcı olarak sil…</button></div>
      <p className="small muted">Sunucuda tüm Firestore verileri, kasa dosyaları ve Auth hesabı silinir; anonim arşiv kaydı ve denetim kaydı yazılır. Geri alınamaz.</p>
      <Modal open={open} title="Hesabı kalıcı olarak sil" onClose={() => setOpen(false)} footer={
        <>
          <button className="btn" onClick={() => setOpen(false)}>Vazgeç</button>
          <button className="btn danger" disabled={confirm !== u.id || reason.trim().length < 5 || act.busy}
            onClick={() => act.run('Hesap silindi', async () => { await purgeUser(u.id, reason.trim()); setOpen(false); navigate('/users'); })}>Kalıcı olarak sil</button>
        </>
      }>
        <div className="notice danger">Bu işlem geri alınamaz: {u.email || u.id}</div>
        <label className="field">Onay için kullanıcı kimliğini (UID) yazın<input value={confirm} onChange={(e) => setConfirm(e.target.value)} placeholder={u.id} /></label>
        <label className="field">Gerekçe / destek no<input value={reason} maxLength={500} onChange={(e) => setReason(e.target.value)} /></label>
        <ErrorNotice error={act.error} />
      </Modal>
    </div>
  );
}

type DataTab = 'trips' | 'vault' | 'expenses' | 'sessions' | 'friends' | 'notifications';
type Tab = 'overview' | 'actions' | DataTab;
const TABS: Record<Tab, string> = {
  overview: 'Genel', actions: 'İşlemler', trips: 'Seyahatler', vault: 'Kasa', expenses: 'Harcamalar', sessions: 'Oturumlar', friends: 'Arkadaşlar', notifications: 'Bildirimler',
};

function tabQuery(tab: DataTab, uid: string) {
  switch (tab) {
    case 'trips': return query(collection(db, 'trips'), where('user_id', '==', uid));
    case 'vault': return query(collection(db, 'documents'), where('user_id', '==', uid));
    case 'expenses': return query(collection(db, 'expenses'), where('user_id', '==', uid));
    case 'sessions': return query(collection(db, 'users', uid, 'sessions'), orderBy('timestamp', 'desc'));
    case 'friends': return query(collection(db, 'friendships'), where('users', 'array-contains', uid));
    case 'notifications': return query(collection(db, 'users', uid, 'notifications'), orderBy('timestamp', 'desc'));
  }
}

function DataList({ u, tab, act, onView }: { u: UserRow; tab: DataTab; act: ReturnType<typeof useAction>; onView: (d: DocumentData & { id: string }) => void }) {
  const pager = usePager(tabQuery(tab, u.id), `${u.id}:${tab}`);
  const rows = pager.docs.map((d) => ({ id: d.id, ...d.data() } as DocumentData & { id: string }));
  const visible = tab === 'vault' || tab === 'trips' || tab === 'expenses' ? rows.filter((r) => r.is_deleted !== 1 && r.is_deleted !== true && r.isDeleted !== true) : rows;
  const cols: Record<DataTab, Array<[string, (r: DocumentData) => ReactNode]>> = {
    trips: [['Başlık', (r) => <b>{str(r.title)}</b>], ['Destinasyon', (r) => `${str(r.destination)} ${str(r.countryCode)}`], ['Tarih', (r) => `${fmtDate(r.startDate)} → ${fmtDate(r.endDate)}`], ['Ortak', (r) => (r.isShared ? <span className="badge info">Ortak</span> : '')]],
    vault: [['Başlık', (r) => <b>{str(r.title)}</b>], ['Kategori', (r) => str(r.category)], ['Tür', (r) => <span className="badge">{str(r.fileType ?? r.file_type)}</span>], ['Boyut', (r) => fmtBytes(Number(r.fileSize ?? r.file_size ?? 0))]],
    expenses: [['Başlık', (r) => <b>{str(r.title)}</b>], ['Tutar', (r) => <span className="num">{fmtNumber(Number(r.amount))} {str(r.currency)}</span>], ['Kategori', (r) => str(r.category)], ['Tarih', (r) => fmtDate(r.date)]],
    sessions: [['Tarih', (r) => fmtDate(r.timestamp ?? r.createdAt)], ['Süre (sn)', (r) => <span className="num">{fmtNumber(Number(r.durationSeconds))}</span>]],
    friends: [['Kullanıcı', (r) => <code>{(r.users as string[] ?? []).find((x) => x !== u.id) ?? ''}</code>], ['Durum', (r) => <span className="badge">{name(FRIEND, r.status)}</span>]],
    notifications: [['Tarih', (r) => fmtDate(r.timestamp ?? r.createdAt)], ['Başlık', (r) => str(r.title)], ['Tür', (r) => <span className="badge">{str(r.type)}</span>], ['Okundu', (r) => (r.read ? <span className="badge success">Okundu</span> : '')]],
  };
  return (
    <div className="card">
      <ErrorNotice error={pager.error} />
      {/* While a tab loads, the previous tab's rows must not show this tab's action buttons. */}
      {pager.loading ? <span className="skeleton" style={{ width: '100%', height: 96 }} /> : !visible.length ? <Empty>Kayıt yok.</Empty> : (
        <div className="table-wrap">
          <table>
            <thead><tr>{cols[tab].map(([h]) => <th key={h}>{h}</th>)}{(tab === 'vault' || tab === 'friends') && <th />}</tr></thead>
            <tbody>
              {visible.map((r) => (
                <tr key={r.id}>
                  {cols[tab].map(([h, f]) => <td key={h}>{f(r)}</td>)}
                  {tab === 'vault' && (
                    <td className="actions"><div className="row">
                      <button className="btn sm" onClick={() => onView(r)}><Icon name="lock" />Görüntüle</button>
                      <button className="btn sm danger-soft" disabled={act.busy} onClick={() => confirm('Belge silinsin mi? (kullanıcının cihazlarından da kalkar)') && act.run('Belge silindi', () => deleteVaultDocument(u, r.id, str(r.title)))}>Sil</button>
                    </div></td>
                  )}
                  {tab === 'friends' && (
                    <td className="actions"><button className="btn sm danger-soft" disabled={act.busy} onClick={() => confirm('Arkadaşlık kaldırılsın mı?') && act.run('Arkadaşlık kaldırıldı', () => removeFriendship(u, r.id, (r.users as string[]).find((x) => x !== u.id) ?? ''))}>Kaldır</button></td>
                  )}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      <Pager page={pager.page} hasMore={pager.hasMore} onPrev={pager.prev} onNext={pager.next} loading={pager.loading} />
    </div>
  );
}

export function UserDetailPage({ uid }: { uid: string }) {
  const { data: u, error, loading, reload } = useAsync(async () => {
    const snap = await getOne(doc(db, 'users', uid));
    return snap.exists() ? ({ id: snap.id, ...snap.data() } as UserRow) : null;
  }, [uid]);
  const counts = useAsync(() => Promise.all(OWNED.map(([c]) => evalLive({ live: c, where: [['user_id', '==', uid]] }))), [uid]);
  const act = useAction(() => {
    invalidate(`live:`);
    reload();
  });
  const [viewing, setViewing] = useState<(DocumentData & { id: string }) | null>(null);
  const [tab, setTab] = useState<Tab>('overview');
  const [copied, setCopied] = useState(false);

  /** Quick action: open the İşlemler tab, then bring the card into view once it has rendered. */
  const goTo = (anchor: string) => {
    setTab('actions');
    setTimeout(() => document.getElementById(anchor)?.scrollIntoView({ behavior: 'smooth', block: 'start' }), 0);
  };
  const copyUid = async () => {
    try {
      await navigator.clipboard.writeText(uid);
      setCopied(true);
      setTimeout(() => setCopied(false), 1500);
    } catch {
      // clipboard blocked: the UID stays selectable on the page
    }
  };

  if (loading && !u) return <span className="skeleton" style={{ width: '100%', height: 200 }} />;
  if (error) return <ErrorNotice error={error} />;
  if (!u) return <div className="card stack"><h2>Kullanıcı bulunamadı</h2><p className="muted">{uid}</p><a href="#/users" className="back"><Icon name="back" />Kullanıcılar</a></div>;
  const pro = proStatus(u);
  const play = u.playSubscription;

  return (
    <>
      <a href="#/users" className="back"><Icon name="back" />Kullanıcılar</a>
      <section className="card profile" aria-label="Kullanıcı özeti">
        <div className="profile-main">
          <Avatar text={u.displayName || u.email} size="lg" />
          <div className="grow stack" style={{ gap: 6 }}>
            <div className="row" style={{ gap: 10 }}><h1>{u.displayName || u.email || u.id}</h1><UserBadges u={u} /></div>
            <p className="muted">{u.email || '—'}{u.username && ` · @${u.username}`}</p>
            <div className="row" style={{ gap: 6 }}>
              <code className="muted">{u.id}</code>
              <button className="btn xs" onClick={copyUid} aria-label="Kullanıcı kimliğini (UID) kopyala"><Icon name="copy" />{copied ? 'Kopyalandı' : 'Kopyala'}</button>
            </div>
          </div>
          <div className="row">
            <button className="btn sm" onClick={() => goTo('ud-pro')}>Pro yetkisi</button>
            <button className="btn sm" onClick={() => goTo('ud-notice')}>Bildirim gönder</button>
            <button className="btn sm" onClick={() => goTo('ud-moderation')}>Moderasyon</button>
            <button className="btn sm danger-soft" onClick={() => goTo('ud-danger')}>Hesap işlemleri</button>
          </div>
        </div>
        <div className="profile-stats">
          {OWNED.map(([c, label], i) => (
            <div key={c}><div className="label">{label}</div><div className="value">{counts.data ? fmtNumber(counts.data[i]) : <span className="skeleton" style={{ width: 48, height: 24 }} />}</div></div>
          ))}
        </div>
      </section>
      {act.ok && <div className="notice success" role="status">{act.ok}</div>}
      <ErrorNotice error={act.error && reasonOf(act.error) ? act.error : null} />

      <div className="tabs" role="tablist" aria-label="Kullanıcı bölümleri">
        {(Object.keys(TABS) as Tab[]).map((t) => <button key={t} role="tab" aria-selected={t === tab} onClick={() => setTab(t)}>{TABS[t]}</button>)}
      </div>

      {tab === 'overview' ? (
        <div className="grid-3">
          <div className="card stack">
            <h3>Profil & cihaz</h3>
            <Kv items={[
              ['E-posta doğrulandı', yes(u.emailVerified)], ['Giriş yöntemi', name(PROVIDERS, u.provider)], ['Kayıt', fmtDate(u.createdAt)],
              ['Son giriş', fmtDate(u.lastLoginAt)], ['Son aktiflik', fmtDate(u.lastActiveAt)],
              ['Platform / sürüm', `${name(PLATFORMS, u.appPlatform) || '—'} · ${str(u.appVersion) || '—'} (derleme ${str(u.appBuild) || '—'})`],
              ['Dil / tema', `${u.appLanguage ? labelFor(str(u.appLanguage), 'language') : '—'} · ${name(THEMES, u.appThemeMode) || '—'}`],
              ['Ülke / şehir', `${u.countryCode ? labelFor(str(u.countryCode).toUpperCase(), 'region') : '—'} ${str(u.homeCity)}`],
              ['Oturumlar', `${fmtNumber(Number(u.sessionCount ?? 0))} · toplam ${fmtNumber(Math.round(Number(u.totalSessionSeconds ?? 0) / 60))} dk`],
            ]} />
          </div>
          <div className="card stack">
            <h3>Rıza durumu</h3>
            <Kv items={[
              ['Analitik rızası', `${yes(u.legalAnalyticsConsent)} · sürüm ${str(u.legalConsentVersion) || '—'} · ${fmtDate(u.legalConsentDate ?? u.legalConsentUpdatedAt)}`],
              ['Pazarlama bildirimi', `${yes(u.marketingNotificationsOptIn)} · ${fmtDate(u.marketingConsentUpdatedAt)}`],
              ['IP konumu (rızalı)', u.legalAnalyticsConsent === true ? `${str(u.liveCity)} ${str(u.liveCountryCode)}` : (u.liveCity || u.liveCountryCode ? 'Rızasız kalıntı — Bakım sayfasından temizleyin' : '—')],
              ['Bildirim alan cihaz', Array.isArray(u.fcmTokens) ? `${u.fcmTokens.length} kayıtlı cihaz` : u.fcmToken ? '1 kayıtlı cihaz' : 'Yok'],
            ]} />
          </div>
          <div className="card stack">
            <h3>Abonelik & kasa</h3>
            <Kv items={[
              ['Pro', `${pro.pro ? 'Evet' : 'Hayır'} · ${pro.source}`],
              ['Google Play aboneliği', play ? `${name(STATE_LABELS, str(play.state).replace('SUBSCRIPTION_STATE_', ''))} · ${name(PLANS, play.productId)} · bitiş ${fmtDate(play.expiresAt)}` : '—'],
              ['Yenileme / deneme', play ? `${play.autoRenewing ? 'Otomatik yenileme' : 'Yenileme kapalı'}${play.inTrial ? ' · deneme' : ''}` : '—'],
              ['Kasa kullanımı', u.vaultUsage ? `${fmtBytes(Number(u.vaultUsage.bytes ?? 0))} · ${fmtNumber(Number(u.vaultUsage.count ?? 0))} dosya` : fmtBytes(Number(u.totalVaultStorageBytes ?? 0))],
              ['Engel', u.banStatus && u.banStatus !== 'none' ? `${name(BANS, u.banStatus)} · ${str(u.banReason)} ${u.banExpiresAt ? `· bitiş ${fmtDate(u.banExpiresAt)}` : ''}` : 'Yok'],
              ['Silme durumu', name(DELETION, u.deletionStatus || 'none')],
            ]} />
          </div>
        </div>
      ) : tab === 'actions' ? (
        <div className="grid-2">
          <ProCard u={u} act={act} />
          <div className="stack" style={{ minWidth: 0 }}>
            <NoticeCard u={u} act={act} />
            <NoticeHistory u={u} act={act} />
          </div>
          <ModerationCard key={`${u.banStatus}-${u.banExpiresAt}`} u={u} act={act} />
          <DangerCard u={u} act={act} />
        </div>
      ) : (
        <DataList u={u} tab={tab} act={act} onView={setViewing} />
      )}

      <VaultViewer key={viewing?.id ?? 'none'} user={u} document={viewing} onClose={() => setViewing(null)} />
    </>
  );
}
