import { browserSessionPersistence, getIdTokenResult, GoogleAuthProvider, onAuthStateChanged, signInWithPopup, signOut, User } from 'firebase/auth';
import { ReactNode, useEffect, useState } from 'react';
import { Avatar, errorText, Icon } from './components/ui';
import { auth } from './firebase';
import { fmtNumber } from './lib/format';
import { refreshAll, useReadCount } from './lib/reads';
import { navigate, useRoute } from './lib/route';
import { AnalyticsPage } from './pages/Analytics';
import { AuditPage } from './pages/Audit';
import { CommsPage } from './pages/Comms';
import { ContentPage } from './pages/Content';
import { FeedbackPage } from './pages/Feedback';
import { MaintenancePage } from './pages/Maintenance';
import { RemoteConfigPage } from './pages/RemoteConfig';
import { UserDetailPage } from './pages/UserDetail';
import { UsersPage } from './pages/Users';

type Gate = { state: 'loading' } | { state: 'signedOut'; denied?: string } | { state: 'admin'; user: User };

/**
 * Strict gate: Google sign-in AND `admin: true` custom claim on a verified e-mail (the same test
 * firestore.rules `isAdmin()` applies). Anything else is signed out immediately.
 */
async function checkAdmin(user: User): Promise<string | null> {
  const token = await getIdTokenResult(user, true);
  if (token.signInProvider !== 'google.com') return 'Yalnızca Google hesabıyla giriş yapılabilir.';
  if (token.claims.admin !== true || token.claims.email_verified !== true) return `${user.email ?? 'Bu hesap'} yönetici yetkisine sahip değil.`;
  return null;
}

/** Firebase Auth popup errors in Turkish. */
const AUTH_ERRORS: Record<string, string> = {
  'auth/popup-closed-by-user': 'Giriş penceresi kapatıldı.',
  'auth/cancelled-popup-request': 'Giriş penceresi kapatıldı.',
  'auth/popup-blocked': 'Tarayıcı giriş penceresini engelledi; bu site için açılır pencerelere izin verin.',
  'auth/network-request-failed': 'Ağ bağlantısı yok; internet bağlantınızı kontrol edin.',
  'auth/unauthorized-domain': 'Bu alan adı Firebase girişine yetkili değil.',
  'auth/user-disabled': 'Bu hesap devre dışı bırakılmış.',
  'auth/too-many-requests': 'Çok fazla deneme yapıldı; biraz bekleyip yeniden deneyin.',
};
const authError = (err: unknown) => {
  const code = (err as { code?: string })?.code ?? '';
  return AUTH_ERRORS[code] ?? `Giriş yapılamadı (${code || errorText(err).text}).`;
};

function useAdminGate(): Gate {
  const [gate, setGate] = useState<Gate>({ state: 'loading' });
  useEffect(() => onAuthStateChanged(auth, async (user) => {
    if (!user) {
      setGate((g) => (g.state === 'signedOut' ? g : { state: 'signedOut' }));
      return;
    }
    try {
      const denied = await checkAdmin(user);
      if (denied) {
        await signOut(auth);
        setGate({ state: 'signedOut', denied });
      } else {
        setGate({ state: 'admin', user });
      }
    } catch (err) {
      await signOut(auth);
      setGate({ state: 'signedOut', denied: `Yetki doğrulanamadı: ${errorText(err).text}` });
    }
  }), []);
  return gate;
}

function Login({ denied }: { denied?: string }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const signIn = async () => {
    setBusy(true);
    setError('');
    try {
      await auth.setPersistence(browserSessionPersistence); // session ends with the tab
      await signInWithPopup(auth, new GoogleAuthProvider().setCustomParameters({ prompt: 'select_account' }));
    } catch (err) {
      setError(authError(err));
    } finally {
      setBusy(false);
    }
  };
  return (
    <main className="login">
      <div className="card">
        <img src="/favicon.png" alt="" />
        <div className="stack" style={{ gap: 6 }}>
          <h1>PackBuddy Yönetim Paneli</h1>
          <p className="muted small">Yönetim paneli · yalnızca yetkili hesaplar</p>
        </div>
        {denied && <div className="notice danger" role="alert">{denied} Oturum kapatıldı.</div>}
        {error && <div className="notice danger" role="alert">{error}</div>}
        <button className="btn primary" onClick={signIn} disabled={busy}>
          {busy ? 'Bekleniyor…' : 'Google ile giriş yap'}
        </button>
        <p className="muted small">Erişim, hesabınıza tanımlı yönetici yetkisiyle sınırlıdır. Tüm işlemler denetim kaydına yazılır.</p>
      </div>
    </main>
  );
}

const NAV: Array<{ group: string; items: Array<{ path: string; label: string; icon: string }> }> = [
  { group: 'Analitik', items: [
    { path: '/', label: 'Genel Bakış', icon: 'overview' },
    { path: '/growth', label: 'Büyüme', icon: 'growth' },
    { path: '/revenue', label: 'Gelir & Pro', icon: 'revenue' },
    { path: '/usage', label: 'Kullanım', icon: 'usage' },
    { path: '/health', label: 'Sağlık & Uyum', icon: 'health' },
  ] },
  { group: 'Operasyon', items: [
    { path: '/users', label: 'Kullanıcılar', icon: 'users' },
    { path: '/comms', label: 'Duyurular', icon: 'comms' },
    { path: '/feedback', label: 'Geri Bildirim', icon: 'feedback' },
    { path: '/audit', label: 'Denetim', icon: 'audit' },
    { path: '/config', label: 'Uzaktan Ayarlar', icon: 'config' },
    { path: '/content', label: 'İçerik', icon: 'file' },
    { path: '/maintenance', label: 'Bakım', icon: 'tools' },
  ] },
];

function useTheme(): [boolean, () => void] {
  const [theme, setTheme] = useState(() => document.documentElement.dataset.theme ?? 'system');
  const dark = theme === 'dark' || (theme === 'system' && matchMedia('(prefers-color-scheme: dark)').matches);
  const toggle = () => {
    const next = dark ? 'light' : 'dark';
    document.documentElement.dataset.theme = next;
    try {
      localStorage.setItem('pb-admin-theme', next);
    } catch {
      // storage blocked: the choice lasts for this page only
    }
    setTheme(next);
  };
  return [dark, toggle];
}

function Shell({ user, children, path }: { user: User; children: ReactNode; path: string }) {
  const reads = useReadCount();
  const [open, setOpen] = useState(false);
  const [dark, toggleTheme] = useTheme();
  const section = '/' + (path.split('/')[1] ?? '');
  const group = NAV.find((g) => g.items.some((i) => i.path === section));
  const current = group?.items.find((i) => i.path === section);
  return (
    <div className={`shell${open ? ' open' : ''}`}>
      <aside className="sidebar" aria-label="Gezinme">
        <div className="brand"><img src="/favicon.png" alt="" /><div>PackBuddy<small>Yönetim Paneli</small></div></div>
        {NAV.map((g) => (
          <nav className="nav" key={g.group} aria-label={g.group}>
            <div className="nav-group">{g.group}</div>
            {g.items.map((i) => (
              <a key={i.path} href={`#${i.path}`} aria-current={i.path === section ? 'page' : undefined} onClick={() => setOpen(false)}>
                <Icon name={i.icon} />{i.label}
              </a>
            ))}
          </nav>
        ))}
      </aside>
      <div className="scrim" onClick={() => setOpen(false)} />
      <div className="main">
        <header className="topbar">
          <div className="topbar-inner">
            <button className="btn ghost icon menu-btn" onClick={() => setOpen(true)} aria-label="Menü"><Icon name="menu" /></button>
            <nav className="crumbs" aria-label="Konum">
              <span className="hide-sm">{group?.group ?? 'Operasyon'}<Icon name="chevron" /></span>
              <b>{current?.label ?? 'Kullanıcı'}</b>
              {path.split('/')[2] && <><Icon name="chevron" /><b>Detay</b></>}
            </nav>
            <span className="pill" title="Bu oturumda yapılan tahmini Firestore okuma sayısı (sayım sorgularında her 1000 kayıt için 1 okuma)">
              <Icon name="db" /><span className="hide-sm">Oturum okuma</span><b>{fmtNumber(reads)}</b>
            </span>
            <button className="btn" onClick={refreshAll} title="Önbelleği temizle ve tüm verileri yeniden yükle"><Icon name="refresh" /><span className="hide-sm">Yenile</span></button>
            <span className="sep hide-sm" />
            <button className="btn ghost icon" onClick={toggleTheme} aria-label={dark ? 'Açık temaya geç' : 'Koyu temaya geç'} data-tip={dark ? 'Açık tema' : 'Koyu tema'}>
              <Icon name={dark ? 'sun' : 'moon'} />
            </button>
            <span className="pill user hide-sm" title={user.email ?? ''}><Avatar text={user.displayName || user.email} /><span className="hide-md">{user.email}</span></span>
            <button className="btn ghost icon" onClick={() => signOut(auth)} aria-label="Çıkış yap" data-tip="Çıkış yap"><Icon name="logout" /></button>
          </div>
        </header>
        <main className="content">{children}</main>
      </div>
    </div>
  );
}

function Page({ path }: { path: string }) {
  const [, root, id] = path.split('/');
  switch (root) {
    case '': return <AnalyticsPage section="overview" />;
    case 'growth': case 'revenue': case 'usage': case 'health': return <AnalyticsPage section={root} />;
    case 'users': return id ? <UserDetailPage uid={id} /> : <UsersPage />;
    case 'comms': return <CommsPage />;
    case 'feedback': return <FeedbackPage />;
    case 'audit': return <AuditPage />;
    case 'config': return <RemoteConfigPage />;
    case 'content': return <ContentPage />;
    case 'maintenance': return <MaintenancePage />;
    default:
      navigate('/');
      return null;
  }
}

export default function App() {
  const gate = useAdminGate();
  const path = useRoute();
  if (gate.state === 'loading') return <main className="login"><span className="skeleton" style={{ width: 160 }} /></main>;
  if (gate.state === 'signedOut') return <Login denied={gate.denied} />;
  return <Shell user={gate.user} path={path}><Page path={path} /></Shell>;
}
