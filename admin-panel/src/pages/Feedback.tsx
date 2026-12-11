import { collection, orderBy, query, where, writeBatch } from 'firebase/firestore';
import { getBlob, ref } from 'firebase/storage';
import { useState } from 'react';
import { Avatar, Empty, ErrorNotice, Icon, Modal, Pager, Seg } from '../components/ui';
import { auditInBatch } from '../data/audit';
import { db, storage } from '../firebase';
import { fmtDate, str } from '../lib/format';
import { usePager } from '../lib/usePager';

const STATUS: Record<string, string> = { new: 'Yeni', reviewed: 'İncelendi', archived: 'Arşivlendi' };
const TONE: Record<string, string> = { new: 'accent', reviewed: 'success', archived: '' };
/** Only base64 image payloads are rendered (no arbitrary data: URLs). */
const IMAGE_B64 = /^[A-Za-z0-9+/=\s]+$/;
/** New entries keep only the Storage path (O12b); anything else is ignored. */
const FEEDBACK_IMAGE_PATH = /^feedback_images\/[A-Za-z0-9_-]{1,128}\/fb_[A-Za-z0-9_-]{1,80}\.jpg$/;
const MAX_IMAGE_BYTES = 2 * 1024 * 1024;

export function FeedbackPage() {
  const [status, setStatus] = useState<'all' | 'new' | 'reviewed' | 'archived'>('new');
  const base = collection(db, 'user_feedback');
  const q = status === 'all' ? query(base, orderBy('created_at', 'desc')) : query(base, where('status', '==', status), orderBy('created_at', 'desc'));
  const pager = usePager(q, `feedback:${status}`);
  const [image, setImage] = useState<string | null>(null);
  const [error, setError] = useState<unknown>(null);

  const showStored = async (path: string) => {
    setError(null);
    try {
      const blob = await getBlob(ref(storage, path), MAX_IMAGE_BYTES);
      setImage(URL.createObjectURL(blob));
    } catch (err) {
      setError(err);
    }
  };
  const closeImage = () => {
    if (image?.startsWith('blob:')) URL.revokeObjectURL(image);
    setImage(null);
  };

  const change = async (id: string, uid: string, next: string | null) => {
    setError(null);
    try {
      const b = writeBatch(db);
      const ref = pager.docs.find((d) => d.id === id)!.ref;
      if (next) b.update(ref, { status: next });
      else b.delete(ref);
      auditInBatch(b, { action: next ? 'feedback_status' : 'feedback_delete', actionTitle: next ? `Geri bildirim: ${STATUS[next]}` : 'Geri bildirim silindi', targetUid: uid || 'unknown', details: { feedbackId: id, status: next } });
      await b.commit();
      pager.reload();
    } catch (err) {
      setError(err);
    }
  };

  return (
    <>
      <div className="section-head">
        <div><h1>Geri Bildirim</h1><p>Kullanıcıların uygulamadan gönderdiği mesajlar</p></div>
        <Seg label="Durum" value={status} onChange={setStatus} options={[['new', 'Yeni'], ['reviewed', 'İncelendi'], ['archived', 'Arşiv'], ['all', 'Tümü']]} />
      </div>
      <ErrorNotice error={pager.error ?? error} />
      <div>
        {!pager.docs.length && !pager.loading ? <div className="card"><Empty>Bu durumda geri bildirim yok.</Empty></div> : (
          <div className="grid-2" style={{ alignItems: 'stretch' }}>
            {pager.docs.map((d) => {
              const f = d.data();
              const img = str(f.image_base64);
              const stored = str(f.imageStoragePath);
              return (
                <article key={d.id} className="card fb">
                  <div className="fb-head">
                    <Avatar text={f.user_email} size="md" />
                    <div className="grow">
                      <b>{str(f.user_email) || 'Anonim'}</b>
                      <div className="sub-line num">{fmtDate(f.created_at)}{f.user_id && <> · <a href={`#/users/${f.user_id}`}>Profil</a></>}</div>
                    </div>
                    <span className={`badge dot ${TONE[str(f.status)] ?? ''}`}>{STATUS[str(f.status)] ?? str(f.status)}</span>
                  </div>
                  <p className="fb-msg">{str(f.message)}</p>
                  <div className="fb-actions">
                    {FEEDBACK_IMAGE_PATH.test(stored)
                      ? <button className="btn sm" onClick={() => showStored(stored)}><Icon name="file" />Ekran görüntüsü</button>
                      : img && IMAGE_B64.test(img) && <button className="btn sm" onClick={() => setImage(`data:image/jpeg;base64,${img.replace(/\s/g, '')}`)}><Icon name="file" />Ekran görüntüsü</button>}
                    {f.status !== 'reviewed' && <button className="btn sm" onClick={() => change(d.id, str(f.user_id), 'reviewed')}>İncelendi</button>}
                    {f.status !== 'archived' && <button className="btn sm" onClick={() => change(d.id, str(f.user_id), 'archived')}>Arşivle</button>}
                    {f.status !== 'new' && <button className="btn sm" onClick={() => change(d.id, str(f.user_id), 'new')}>Yeni olarak işaretle</button>}
                    <button className="btn sm danger-soft" onClick={() => confirm('Geri bildirim silinsin mi?') && change(d.id, str(f.user_id), null)}>Sil</button>
                  </div>
                </article>
              );
            })}
          </div>
        )}
        <Pager page={pager.page} hasMore={pager.hasMore} onPrev={pager.prev} onNext={pager.next} loading={pager.loading} />
      </div>
      <Modal open={!!image} title="Ekran görüntüsü" wide onClose={closeImage}>
        {image && <div className="viewer"><img src={image} alt="Geri bildirim ekran görüntüsü" /></div>}
      </Modal>
    </>
  );
}
