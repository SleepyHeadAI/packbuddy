import { useState } from 'react';
import { ErrorNotice, Modal } from '../components/ui';
import { callAdmin } from '../firebase';
import { CONTENT_SETS, ContentName, parseContent } from '../lib/content';
import { fmtDate } from '../lib/format';
import { useAsync } from '../lib/reads';

interface Entry { version: number; path: string; sha256: string; bytes: number; publishedAt: string }
interface Published { manifest: { updatedAt: string | null; files: Partial<Record<ContentName, Entry>> }; data: Partial<Record<ContentName, unknown>> }

/**
 * U4-A: edits the airline baggage rules and Arrival Guide facts the app downloads from the CDN
 * (0 Firestore reads on phones, 0 here: only callables). A publish writes a new immutable version
 * plus its SHA-256 to the manifest; phones pick it up within a day, at their next launch.
 */
export function ContentPage() {
  const { data, error, loading, reload } = useAsync(() => callAdmin<Published>('adminGetContent'), []);
  const [texts, setTexts] = useState<Partial<Record<ContentName, string>>>({});
  const [reviewing, setReviewing] = useState<ContentName | null>(null);
  const [busy, setBusy] = useState(false);
  const [publishError, setPublishError] = useState<unknown>(null);
  const [done, setDone] = useState('');

  const text = (name: ContentName, example: unknown) =>
    texts[name] ?? JSON.stringify(data?.data[name] ?? example, null, 2);

  const publish = async (name: ContentName) => {
    const parsed = parseContent(name, text(name, null));
    if (parsed.error) return;
    setBusy(true);
    setPublishError(null);
    try {
      const entry = await callAdmin<Entry>('adminPublishContent', { name, data: parsed.data });
      setDone(`Yayınlandı · ${name} sürüm ${entry.version} (${(entry.bytes / 1024).toFixed(1)} KB). Telefonlar 24 saat içinde, bir sonraki açılışta alır.`);
      setTexts((t) => ({ ...t, [name]: undefined }));
      setReviewing(null);
      reload();
    } catch (err) {
      setPublishError(err);
    } finally {
      setBusy(false);
    }
  };

  return (
    <>
      <div className="section-head">
        <div><h1>İçerik Yönetimi</h1><p>Havayolu bagaj kuralları ve varış rehberi · CDN üzerinden, Firestore okuması olmadan</p></div>
        {data?.manifest.updatedAt && <span className="pill">Son yayın <b>{fmtDate(data.manifest.updatedAt)}</b></span>}
      </div>
      {done && <div className="notice success" role="status">{done}</div>}
      <ErrorNotice error={error} />
      {loading && !data ? <span className="skeleton" style={{ width: '100%', height: 240 }} /> : CONTENT_SETS.map((set) => {
        const entry = data?.manifest.files[set.name];
        const value = text(set.name, set.example);
        const check = parseContent(set.name, value);
        return (
          <div className="card stack" key={set.name} style={{ marginBottom: 16 }}>
            <div className="row" style={{ justifyContent: 'space-between' }}>
              <div>
                <h2>{set.label}</h2>
                <p className="small muted">{set.hint}</p>
              </div>
              <div className="row">
                {entry
                  ? <span className="pill" title={`SHA-256 ${entry.sha256}`}>Sürüm <b>{entry.version}</b> · {fmtDate(entry.publishedAt)}</span>
                  : <span className="badge warning">Yayınlanmadı · uygulama gömülü veriyi kullanıyor</span>}
                <button className="btn primary" disabled={!!check.error || texts[set.name] === undefined} onClick={() => { setPublishError(null); setReviewing(set.name); }}>Yayınla</button>
              </div>
            </div>
            <textarea className="mono" rows={16} spellCheck={false} aria-label={set.label} aria-invalid={!!check.error} value={value}
              onChange={(e) => setTexts((t) => ({ ...t, [set.name]: e.target.value }))} style={{ width: '100%' }} />
            {check.error && <div className="error-text">{check.error}</div>}
          </div>
        );
      })}
      <Modal open={reviewing !== null} title="İçeriği yayınla" onClose={() => setReviewing(null)} footer={
        <><button className="btn" onClick={() => setReviewing(null)}>Vazgeç</button><button className="btn primary" disabled={busy} onClick={() => reviewing && publish(reviewing)}>{busy ? 'Yayınlanıyor…' : 'Onayla ve yayınla'}</button></>
      }>
        <p>{CONTENT_SETS.find((s) => s.name === reviewing)?.label} yeni bir sürüm olarak yayınlanacak. Sunucu içeriği yeniden doğrular, bilinmeyen alanları atar ve SHA-256 özetini manifeste yazar.</p>
        <p className="small muted">Yayınlanan sürüm değiştirilemez; düzeltme için yeni sürüm yayınlayın. İşlem denetim kaydına yazılır.</p>
        <ErrorNotice error={publishError} />
      </Modal>
    </>
  );
}
