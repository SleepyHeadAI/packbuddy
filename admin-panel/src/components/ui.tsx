import { ReactNode, useEffect, useId, useRef, useState } from 'react';
import { reasonOf } from '../firebase';

const PATHS: Record<string, string> = {
  overview: 'M3 13h8V3H3v10zm0 8h8v-6H3v6zm10 0h8V11h-8v10zm0-18v6h8V3h-8z',
  growth: 'M3 17l6-6 4 4 8-8M14 7h7v7',
  revenue: 'M12 1v22M17 5H9.5a3.5 3.5 0 000 7h5a3.5 3.5 0 010 7H6',
  usage: 'M3 12h4l3 8 4-16 3 8h4',
  health: 'M12 21s-7-4.35-7-10a4 4 0 017-2.65A4 4 0 0119 11c0 5.65-7 10-7 10z',
  users: 'M16 21v-2a4 4 0 00-4-4H6a4 4 0 00-4 4v2M9 11a4 4 0 100-8 4 4 0 000 8zM22 21v-2a4 4 0 00-3-3.87M16 3.13a4 4 0 010 7.75',
  comms: 'M3 11l18-8-8 18-2-8-8-2z',
  feedback: 'M21 15a2 2 0 01-2 2H7l-4 4V5a2 2 0 012-2h14a2 2 0 012 2z',
  audit: 'M9 11l3 3L22 4M21 12v7a2 2 0 01-2 2H5a2 2 0 01-2-2V5a2 2 0 012-2h11',
  config: 'M4 21v-7M4 10V3M12 21v-9M12 8V3M20 21v-5M20 12V3M1 14h6M9 8h6M17 16h6',
  tools: 'M14.7 6.3a4 4 0 00-5.4 5.4L3 18l3 3 6.3-6.3a4 4 0 005.4-5.4l-2.6 2.6-2.4-.6-.6-2.4 2.6-2.6z',
  refresh: 'M23 4v6h-6M1 20v-6h6M3.5 9a9 9 0 0114.9-3.4L23 10M1 14l4.6 4.4A9 9 0 0020.5 15',
  sun: 'M12 17a5 5 0 100-10 5 5 0 000 10zM12 1v2M12 21v2M4.2 4.2l1.4 1.4M18.4 18.4l1.4 1.4M1 12h2M21 12h2M4.2 19.8l1.4-1.4M18.4 5.6l1.4-1.4',
  moon: 'M21 12.8A9 9 0 1111.2 3a7 7 0 009.8 9.8z',
  menu: 'M3 12h18M3 6h18M3 18h18',
  logout: 'M9 21H5a2 2 0 01-2-2V5a2 2 0 012-2h4M16 17l5-5-5-5M21 12H9',
  close: 'M18 6L6 18M6 6l12 12',
  search: 'M11 19a8 8 0 100-16 8 8 0 000 16zM21 21l-4.35-4.35',
  download: 'M21 15v4a2 2 0 01-2 2H5a2 2 0 01-2-2v-4M7 10l5 5 5-5M12 15V3',
  lock: 'M5 11h14v10H5zM8 11V7a4 4 0 018 0v4',
  db: 'M12 8c4.97 0 9-1.34 9-3s-4.03-3-9-3-9 1.34-9 3 4.03 3 9 3zM21 12c0 1.66-4 3-9 3s-9-1.34-9-3M3 5v14c0 1.66 4 3 9 3s9-1.34 9-3V5',
  table: 'M3 3h18v18H3zM3 9h18M3 15h18M9 3v18',
  chart: 'M3 3v18h18M7 15l4-4 3 3 5-6',
  chevron: 'M9 18l6-6-6-6',
  back: 'M15 18l-6-6 6-6',
  copy: 'M9 9h11v11H9zM5 15H4V4h11v1',
  file: 'M14 2H6a2 2 0 00-2 2v16a2 2 0 002 2h12a2 2 0 002-2V8zM14 2v6h6',
  expand: 'M15 3h6v6M9 21H3v-6M21 3l-7 7M3 21l7-7',
  external: 'M18 13v6a2 2 0 01-2 2H5a2 2 0 01-2-2V8a2 2 0 012-2h6M15 3h6v6M10 14L21 3',
};

export function Icon({ name, title }: { name: keyof typeof PATHS | string; title?: string }) {
  return (
    <svg className="icon" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"
      role={title ? 'img' : undefined} aria-hidden={title ? undefined : true} aria-label={title}>
      <path d={PATHS[name] ?? ''} />
    </svg>
  );
}

/** `dismissable`: a click on the backdrop closes it too (read-only views only; forms keep their input). */
export function Modal({ open, title, onClose, children, footer, wide, dismissable }: {
  open: boolean; title: ReactNode; onClose: () => void; children: ReactNode; footer?: ReactNode; wide?: boolean; dismissable?: boolean;
}) {
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const d = ref.current;
    if (!d) return;
    if (open && !d.open) d.showModal();
    if (!open && d.open) d.close();
  }, [open]);
  return (
    <dialog ref={ref} className={wide ? 'wide' : undefined} onCancel={(e) => { e.preventDefault(); onClose(); }}
      onClick={dismissable ? (e) => e.target === e.currentTarget && onClose() : undefined}>
      {open && (
        <>
          <div className="dialog-head">
            <h2>{title}</h2>
            <button className="btn ghost sm icon" onClick={onClose} aria-label="Kapat"><Icon name="close" /></button>
          </div>
          <div className="dialog-body">{children}</div>
          {footer && <div className="dialog-foot">{footer}</div>}
        </>
      )}
    </dialog>
  );
}

/** Server reason codes (functions `fail`), Firebase error codes and vault errors → Turkish. */
const REASONS: Record<string, string> = {
  admin_required: 'Bu işlem için yönetici yetkisi gerekiyor.',
  auth_required: 'Oturumunuz sona erdi; yeniden giriş yapın.',
  invalid_days: 'Geçersiz dönem seçildi.',
  invalid_period: 'Geçersiz dönem seçildi.',
  invalid_payload: 'İstek biçimi geçersiz.',
  invalid_changes: 'Değişiklik listesi geçersiz.',
  invalid_value: 'Girilen değerlerden biri geçersiz.',
  value_type_required: 'Yeni parametre için değer türü gerekli.',
  stale_template: 'Ayarlar siz incelerken başka biri tarafından değiştirildi. Sayfayı yenileyip yeniden deneyin.',
  cannot_purge_self: 'Kendi hesabınızı buradan silemezsiniz.',
  target_is_admin: 'Yönetici hesaplarına bu işlem uygulanamaz.',
  confirmation_mismatch: 'Onay alanı kullanıcı kimliğiyle eşleşmiyor.',
  empty_notice: 'Başlık ve mesaj boş olamaz.',
  no_channel: 'En az bir gönderim kanalı seçin.',
  user_not_found: 'Kullanıcı bulunamadı.',
  purge_incomplete: 'Silme tamamlanamadı; işlemi yeniden çalıştırın.',
  rate_limited: 'Çok sık denendi; biraz bekleyip yeniden deneyin.',
  posthog_error: 'PostHog yanıt vermedi.',
  no_escrow_key: 'Kullanıcının kurtarma anahtarı yok; belge açılamaz.',
  wrong_key_or_tampered: 'Anahtar uyuşmuyor ya da dosya bozulmuş.',
  no_matching_key: 'Belgeyi açabilen bir anahtar bulunamadı.',
  'permission-denied': 'Yetki reddedildi (yönetici yetkisi veya güvenlik kuralları).',
  'functions/permission-denied': 'Yetki reddedildi (yönetici yetkisi gerekiyor).',
  'functions/unauthenticated': 'Oturumunuz sona erdi; yeniden giriş yapın.',
  'functions/internal': 'Sunucu işlevinde beklenmeyen bir hata oluştu.',
  'functions/unavailable': 'Sunucuya şu an ulaşılamıyor.',
  'functions/deadline-exceeded': 'Sunucu zamanında yanıt vermedi.',
  'functions/not-found': 'Sunucu işlevi bulunamadı (henüz yayınlanmamış olabilir).',
  'failed-precondition': 'Bu sorgu için Firestore dizini gerekiyor (firestore.indexes.json yayınlayın).',
  unavailable: 'Bağlantı yok ya da sunucu geçici olarak kullanılamıyor.',
  'storage/object-not-found': 'Dosya depolamada bulunamadı.',
  'storage/unauthorized': 'Dosyaya erişim yetkisi yok.',
};

export const errorText = (error: unknown) => {
  const reason = reasonOf(error);
  return { reason, text: REASONS[reason] ?? (/permission|insufficient/i.test(reason) ? REASONS['permission-denied'] : reason) };
};

export function ErrorNotice({ error }: { error: unknown }) {
  if (!error) return null;
  const { reason, text } = errorText(error);
  return <div className="notice danger" role="alert"><span>Hata: {text}{text !== reason && <code className="err-code"> ({reason})</code>}</span></div>;
}

/**
 * (i) icon with a plain-language explanation: opens on hover, keyboard focus or tap; Escape closes.
 * The text is always in the DOM (hidden) so screen readers get it as the button's description.
 */
export function InfoTip({ text, label }: { text: ReactNode; label: string }) {
  const id = useId();
  const [open, setOpen] = useState(false);
  const [edge, setEdge] = useState('');
  const show = (el: HTMLElement) => {
    const r = el.getBoundingClientRect();
    setEdge(r.left < 160 ? ' start' : window.innerWidth - r.right < 160 ? ' end' : '');
    setOpen(true);
  };
  return (
    <span className="infotip" onMouseEnter={(e) => show(e.currentTarget)} onMouseLeave={() => setOpen(false)}>
      <button type="button" className="infotip-btn" aria-label={`${label}: açıklama`} aria-describedby={id} aria-expanded={open}
        onFocus={(e) => show(e.currentTarget)} onBlur={() => setOpen(false)} onClick={(e) => show(e.currentTarget)}
        onKeyDown={(e) => e.key === 'Escape' && setOpen(false)}>i</button>
      <span role="tooltip" id={id} className={`infotip-pop${edge}`} hidden={!open}>{text}</span>
    </span>
  );
}

export function Pager({ page, hasMore, onPrev, onNext, loading }: { page: number; hasMore: boolean; onPrev: () => void; onNext: () => void; loading?: boolean }) {
  return (
    <div className="pager">
      <span className="muted small num">Sayfa {page + 1} · sayfa başına 25 kayıt</span>
      <div className="row">
        <button className="btn sm" onClick={onPrev} disabled={page === 0 || loading}><Icon name="back" />Önceki</button>
        <button className="btn sm" onClick={onNext} disabled={!hasMore || loading}>Sonraki<Icon name="chevron" /></button>
      </div>
    </div>
  );
}

export function Seg<T extends string>({ value, options, onChange, label }: { value: T; options: Array<[T, ReactNode]>; onChange: (v: T) => void; label: string }) {
  return (
    <div className="seg" role="group" aria-label={label}>
      {options.map(([v, text]) => (
        <button key={v} type="button" aria-pressed={v === value} onClick={() => onChange(v)}>{text}</button>
      ))}
    </div>
  );
}

/** Initial of a name or e-mail in a circle. */
export function Avatar({ text, size }: { text: unknown; size?: 'md' | 'lg' }) {
  const initial = typeof text === 'string' && text.trim() ? text.trim()[0] : '?';
  return <span className={`avatar${size ? ` ${size}` : ''}`} aria-hidden="true">{initial}</span>;
}

export function Empty({ children }: { children: ReactNode }) {
  return <p className="empty">{children}</p>;
}
