import { collection, doc, DocumentData, orderBy, query, QueryDocumentSnapshot } from 'firebase/firestore';
import { getBytes, ref } from 'firebase/storage';
import { FormEvent, useEffect, useRef, useState } from 'react';
import { writeAudit } from '../data/audit';
import type { UserRow } from '../data/users';
import { db, storage } from '../firebase';
import { str } from '../lib/format';
import { getOne, pageOf } from '../lib/reads';
import { base64ToBytes, decryptVault, sniffMime } from '../lib/vaultCrypto';
import { ErrorNotice, Modal } from './ui';

const MAX_BYTES = 12 * 1024 * 1024;

/** Encrypted blob: Storage (current), else legacy inline base64 / chunk documents. */
async function loadCipherBytes(uid: string, d: DocumentData & { id: string }): Promise<Uint8Array> {
  const path = str(d.storagePath ?? d.storage_path) || `users/${uid}/vault/${d.id}.bin`;
  try {
    return new Uint8Array(await getBytes(ref(storage, path), MAX_BYTES));
  } catch (err) {
    const inline = str(d.cloudDataBase64 ?? d.cloud_data_base64);
    if (inline) return base64ToBytes(inline);
    const parts: string[] = [];
    let after: QueryDocumentSnapshot | undefined;
    for (;;) {
      const page: Awaited<ReturnType<typeof pageOf<DocumentData>>> = await pageOf(query(collection(db, 'documents', d.id, 'chunks'), orderBy('index')), after);
      page.docs.forEach((c) => parts.push(str(c.data().chunk)));
      if (!page.hasMore) break;
      after = page.last;
    }
    if (parts.length) return base64ToBytes(parts.join(''));
    throw err;
  }
}

/**
 * Support access order: the audit entry (ticket + reason, server time) is committed first; only then
 * are the owner's escrowed key and the encrypted blob fetched. [keep] receives every buffer so the
 * viewer can zero it on close.
 */
export async function openVaultDocument(
  user: UserRow, d: DocumentData & { id: string }, ticket: string, reason: string, keep: (b: Uint8Array) => void,
): Promise<{ plain: Uint8Array; mime: string }> {
  await writeAudit({
    action: 'view_vault_document',
    actionTitle: 'Kasa belgesi incelendi (destek)',
    targetUid: user.id,
    targetUserEmail: user.email || undefined,
    targetUserName: user.displayName || undefined,
    details: {
      ticketId: ticket.trim(), reason: reason.trim(), documentId: d.id, title: str(d.title), category: str(d.category),
      fileType: str(d.fileType ?? d.file_type), storagePath: str(d.storagePath ?? d.storage_path),
    },
  });
  const escrow = (await getOne(doc(db, 'vault_keys', user.id))).data();
  const cipher = await loadCipherBytes(user.id, d);
  keep(cipher);
  const plain = await decryptVault(cipher, typeof escrow?.key === 'string' ? escrow.key : null, [user.id, str(d.user_id ?? d.userId), str(user.email)]);
  keep(plain);
  const mime = sniffMime(plain);
  if (!mime) throw new Error('Önizleme yalnızca JPEG / PNG / WebP / GIF / PDF için desteklenir.');
  return { plain, mime };
}

/**
 * Support-only vault document viewer. Nothing is fetched before a ticket number and a reason are
 * entered and the audit entry (server time) is committed. Decryption happens in this tab only;
 * closing the window revokes the object URL and zeroes the buffers. Mount with `key={document.id}`.
 */
export function VaultViewer({ user, document: d, onClose }: { user: UserRow; document: (DocumentData & { id: string }) | null; onClose: () => void }) {
  const [ticket, setTicket] = useState('');
  const [reason, setReason] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const [view, setView] = useState<{ url: string; mime: string } | null>(null);
  const buffers = useRef<Uint8Array[]>([]);
  const urlRef = useRef<string | null>(null);

  // Revoke the object URL and zero every buffer (also when the page unmounts the viewer).
  const wipe = (r = { buffers, urlRef }) => {
    if (r.urlRef.current) URL.revokeObjectURL(r.urlRef.current);
    r.urlRef.current = null;
    r.buffers.current.forEach((b) => b.fill(0));
    r.buffers.current = [];
  };
  useEffect(() => {
    const refs = { buffers, urlRef };
    return () => wipe(refs);
  }, []);

  const close = () => {
    wipe();
    setView(null);
    onClose();
  };

  const open = async (e: FormEvent) => {
    e.preventDefault();
    if (!d) return;
    setBusy(true);
    setError(null);
    try {
      const { plain, mime } = await openVaultDocument(user, d, ticket, reason, (b) => buffers.current.push(b));
      urlRef.current = URL.createObjectURL(new Blob([plain as BlobPart], { type: mime }));
      setView({ url: urlRef.current, mime });
    } catch (err) {
      setError(err);
    } finally {
      setBusy(false);
    }
  };

  const valid = ticket.trim().length >= 3 && reason.trim().length >= 10;
  return (
    <Modal open={!!d} wide={!!view} title={view ? str(d?.title) || 'Belge' : 'Kasa belgesine destek erişimi'} onClose={close}
      footer={!view && (
        <>
          <button className="btn" onClick={close}>Vazgeç</button>
          <button className="btn primary" form="vault-form" type="submit" disabled={!valid || busy}>{busy ? 'Çözülüyor…' : 'Denetim kaydı yaz ve aç'}</button>
        </>
      )}>
      {view ? (
        <>
          <div className="notice warning small">Belge yalnızca bu pencerede, tarayıcı belleğinde çözüldü. Pencere kapanınca bellekten silinir. Ekran görüntüsü almayın.</div>
          <div className="viewer">
            {view.mime === 'application/pdf'
              ? <iframe src={view.url} title="PDF önizleme" />
              : <img src={view.url} alt={str(d?.title)} />}
          </div>
        </>
      ) : (
        <form id="vault-form" className="stack" onSubmit={open}>
          <div className="notice small">
            Erişim, sunucu zaman damgalı ve değiştirilemez bir denetim kaydı oluşturur (destek no + gerekçe + belge).
            Kullanıcının kasa bildirimi bu erişimi açıkça belirtir.
          </div>
          <dl className="kv">
            <dt>Kullanıcı</dt><dd>{user.email || user.id}</dd>
            <dt>Belge</dt><dd>{str(d?.title) || d?.id} <span className="muted">· {str(d?.category)} · {str(d?.fileType ?? d?.file_type)}</span></dd>
          </dl>
          <label className="field">Destek talebi numarası
            <input value={ticket} onChange={(e) => setTicket(e.target.value)} maxLength={64} required placeholder="ör. PB-2026-0412" autoFocus />
          </label>
          <label className="field">Erişim gerekçesi (en az 10 karakter)
            <textarea value={reason} onChange={(e) => setReason(e.target.value)} maxLength={500} required placeholder="Kullanıcının talebi ve neden belgeye bakılması gerektiği" />
          </label>
          <ErrorNotice error={error} />
        </form>
      )}
      {view && error ? <ErrorNotice error={error} /> : null}
    </Modal>
  );
}
