import { collection, deleteField, doc, orderBy, query, QueryDocumentSnapshot, where, writeBatch } from 'firebase/firestore';
import { ReactNode, useState } from 'react';
import { Empty, ErrorNotice, Modal, Pager, Seg } from '../components/ui';
import { auditInBatch } from '../data/audit';
import { callAdmin, db } from '../firebase';
import { fmtDate, fmtNumber, str } from '../lib/format';
import { getOne, invalidate, pageOf, useAsync } from '../lib/reads';
import { usePager } from '../lib/usePager';
import { CONSENT_FIELDS, isResidue } from '../lib/consent';
import { StatsStatus } from './Analytics';

const RESULT_LABELS: Record<string, string> = {
  scanned: 'taranan', warningsSent: 'gönderilen uyarı', purged: 'silinen', failures: 'hata', reads: 'okuma', durationMs: 'süre (ms)',
};
const triggerName = (t: unknown) => (t === 'schedule' ? 'zamanlanmış' : t ? `elle · ${String(t)}` : '—');

async function deleteSessions(uid: string): Promise<number> {
  let deleted = 0;
  for (;;) {
    const page = await pageOf(query(collection(db, 'users', uid, 'sessions')));
    if (!page.docs.length) return deleted;
    const b = writeBatch(db);
    page.docs.forEach((d) => b.delete(d.ref));
    await b.commit();
    deleted += page.docs.length;
    if (!page.hasMore) return deleted;
  }
}

function ResidueCleanup() {
  const [mode, setMode] = useState<'location' | 'sessions'>('location');
  const q = mode === 'location'
    ? query(collection(db, 'users'), orderBy('liveCountryCode'))
    : query(collection(db, 'users'), where('sessionCount', '>', 0));
  const pager = usePager(q, `residue:${mode}`);
  const candidates = pager.docs.filter((d) => isResidue(d.data()));
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const [done, setDone] = useState('');

  const clean = async (docs: QueryDocumentSnapshot[]) => {
    setBusy(true);
    setError(null);
    try {
      let sessions = 0;
      for (const d of docs) sessions += await deleteSessions(d.id);
      const b = writeBatch(db);
      docs.forEach((d) => b.update(doc(db, 'users', d.id), Object.fromEntries(CONSENT_FIELDS.map((f) => [f, deleteField()]))));
      auditInBatch(b, {
        action: 'consent_residue_cleanup', actionTitle: 'Rızasız konum / oturum kalıntıları temizlendi', targetUid: 'maintenance',
        details: { users: docs.map((d) => d.id), sessionsDeleted: sessions, fields: CONSENT_FIELDS },
      });
      await b.commit();
      setDone(`${docs.length} kullanıcı temizlendi · ${sessions} oturum kaydı silindi.`);
      invalidate('live:');
      pager.reload();
    } catch (err) {
      setError(err);
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="card stack">
      <div className="card-head">
        <div>
          <h3>Rızasız konum & oturum kalıntıları</h3>
          <p>Eski uygulama sürümlerinin analitik rızası olmadan yazdığı IP konumu (şehir / ülke) ve oturum süresi kayıtları. Rızası olan kullanıcılara dokunulmaz.</p>
        </div>
        <Seg label="Tarama" value={mode} onChange={setMode} options={[['location', 'Konum alanları'], ['sessions', 'Oturum kayıtları']]} />
      </div>
      {done && <div className="notice success" role="status">{done}</div>}
      <ErrorNotice error={pager.error ?? error} />
      <div className="row spread">
        <span className="muted small num">Bu sayfada {pager.docs.length} kayıt tarandı · <b>{candidates.length}</b> rızasız kalıntı</span>
        <button className="btn primary" disabled={!candidates.length || busy} onClick={() => clean(candidates)}>{busy ? 'Temizleniyor…' : `Bu sayfadakileri temizle (${candidates.length})`}</button>
      </div>
      {!candidates.length && !pager.loading ? <Empty>Bu sayfada rızasız kalıntı yok. Sonraki sayfaya geçin veya tarama türünü değiştirin.</Empty> : (
        <div className="table-wrap">
          <table>
            <thead><tr><th>Kullanıcı</th><th>Rıza</th><th>Kalıntı</th></tr></thead>
            <tbody>
              {candidates.map((d) => {
                const u = d.data();
                return (
                  <tr key={d.id}>
                    <td><a href={`#/users/${d.id}`}>{str(u.email) || d.id}</a></td>
                    <td>{u.legalAnalyticsConsent === false ? <span className="badge danger">Reddetti</span> : <span className="badge">Yanıt yok</span>}</td>
                    <td className="muted">{CONSENT_FIELDS.filter((f) => u[f] !== undefined && u[f] !== null && u[f] !== '').join(', ')}</td>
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

function Job({ title, description, jobDoc, callable, confirmText, children }: {
  title: string; description: string; jobDoc?: string; callable: string; confirmText: string; children?: ReactNode;
}) {
  const job = useAsync(() => (jobDoc ? getOne(doc(db, 'admin_jobs', jobDoc)).then((s) => s.data()) : Promise.resolve(undefined)), [jobDoc]);
  const [open, setOpen] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const [result, setResult] = useState<Record<string, unknown> | null>(null);
  const run = async () => {
    setBusy(true);
    setError(null);
    try {
      setResult(await callAdmin<Record<string, unknown>>(callable));
      setOpen(false);
      invalidate();
      job.reload();
    } catch (err) {
      setError(err);
    } finally {
      setBusy(false);
    }
  };
  const last = job.data;
  return (
    <div className="card stack">
      <div className="card-head">
        <div><h3>{title}</h3><p>{description}</p></div>
        <button className="btn" onClick={() => setOpen(true)}>Şimdi çalıştır</button>
      </div>
      {children}
      {last && (
        <p className="muted small num">Son çalışma: {fmtDate(last.lastRunAt)} · {triggerName(last.trigger)} · taranan {fmtNumber(last.scanned)} · uyarı {fmtNumber(last.warningsSent)} · silinen {fmtNumber(last.purged)} · hata {fmtNumber(last.failures)}</p>
      )}
      {result && <div className="notice success small">Tamamlandı: {Object.entries(result).map(([k, v]) => `${RESULT_LABELS[k] ?? k}: ${String(v)}`).join(' · ')}</div>}
      <ErrorNotice error={error} />
      <Modal open={open} title={title} onClose={() => setOpen(false)} footer={
        <><button className="btn" onClick={() => setOpen(false)}>Vazgeç</button><button className="btn primary" disabled={busy} onClick={run}>{busy ? 'Çalışıyor…' : 'Onayla'}</button></>
      }>
        <p>{confirmText}</p>
      </Modal>
    </div>
  );
}

export function MaintenancePage() {
  return (
    <>
      <div className="section-head"><div><h1>Bakım</h1><p>Sayfalı, denetim kayıtlı bakım işlemleri</p></div></div>
      <ResidueCleanup />
      <div className="grid-2">
        <Job title="İnaktiflik taraması" jobDoc="inactivity_scan" callable="adminRunInactivityScan"
          description="150+ gün inaktif: haftalık uyarı e-postası · 180+ gün: kalıcı silme (giriş hesabı + veriler + Kasa). Her pazartesi 04:00’te (TR) kendiliğinden çalışır."
          confirmText="Tarama şimdi çalışsın mı? 180 günü aşan hesaplar kalıcı olarak silinir ve kullanıcıya e-posta gider." />
        <Job title="Analitik özeti üret" callable="adminRunStatsRollup"
          description="Analitik sayfalarının kullandığı gece özetini şimdi yeniden hesaplar (her gece 03:30’da kendiliğinden çalışır). Kayıt sayısı kadar Firestore okuması yapar; saatte en fazla 6 kez."
          confirmText="Özet şimdi yeniden hesaplansın mı? Toplam doküman sayısı kadar Firestore okuması yapılır.">
          <StatsStatus />
        </Job>
      </div>
    </>
  );
}
