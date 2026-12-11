import {
  collection, deleteDoc, deleteField, doc, DocumentData, orderBy, query, Query, serverTimestamp, Timestamp, where, writeBatch,
} from 'firebase/firestore';
import { callAdmin, db } from '../firebase';
import { toMillis } from '../lib/format';
import { getOne, pageOf } from '../lib/reads';
import { auditInBatch, writeAudit } from './audit';

export type UserRow = DocumentData & { id: string };

export const USER_FILTERS = {
  all: 'Tümü',
  play: 'Play abonesi',
  adminPro: 'Yönetici Pro',
  banned: 'Engelli',
  restricted: 'Kısıtlı',
  deletion: 'Silme bekleyen',
} as const;
export type UserFilter = keyof typeof USER_FILTERS;

/** Feature keys the app checks (UserModerationState.isFeatureRestricted). */
export const RESTRICTABLE: Record<string, string> = {
  trip_create: 'Seyahat oluşturma', trip_share: 'Seyahat paylaşma', expense_add: 'Harcama ekleme', checklist_manage: 'Bavul listesi',
  vault_upload: 'Kasa yükleme', cloud_sync: 'Bulut eşitleme', travel_map_edit: 'Seyahat haritası', export_data: 'Dışa aktarma', ai_features: 'Yapay zekâ özellikleri',
};

const users = () => collection(db, 'users');

export function usersQuery(filter: UserFilter): Query {
  switch (filter) {
    case 'play': return query(users(), where('playSubscription.active', '==', true));
    case 'adminPro': return query(users(), where('adminGrantedPro', '==', true));
    case 'banned': return query(users(), where('banStatus', 'in', ['temporary', 'permanent']));
    // Restrictions are a custom claim; user_moderation/{uid} is its server-written copy.
    case 'restricted': return query(collection(db, 'user_moderation'), orderBy('updatedAt', 'desc'));
    case 'deletion': return query(users(), where('deletionStatus', '==', 'pending_deletion'));
    default: return query(users(), orderBy('lastLoginAt', 'desc'));
  }
}

const row = (s: { id: string; data(): DocumentData | undefined }): UserRow => ({ id: s.id, ...s.data() });

/**
 * Profile plus `restrictedFeatures` from user_moderation/{uid} (the claim's admin copy). A profile
 * field from older panels counts until the nightly migration moves it into the claim.
 */
export async function loadUser(uid: string): Promise<UserRow | null> {
  const [snap, mod] = await Promise.all([getOne(doc(db, 'users', uid)), getOne(doc(db, 'user_moderation', uid))]);
  if (!snap.exists()) return null;
  const restrictedFeatures = mod.exists() ? mod.get('restrictedFeatures') : snap.get('restrictedFeatures');
  return { ...row(snap), restrictedFeatures: Array.isArray(restrictedFeatures) ? restrictedFeatures : [] };
}

/** Search by e-mail, `@username` (usernames/{handle}.uid) or uid. */
export async function searchUsers(term: string): Promise<UserRow[]> {
  const t = term.trim();
  if (!t) return [];
  if (t.startsWith('@')) {
    const handle = (await getOne(doc(db, 'usernames', t.slice(1).toLowerCase()))).data();
    if (typeof handle?.uid !== 'string') return [];
    const snap = await getOne(doc(db, 'users', handle.uid));
    return snap.exists() ? [row(snap)] : [];
  }
  if (t.includes('@')) {
    const page = await pageOf(query(users(), where('email', 'in', [...new Set([t, t.toLowerCase()])])));
    return page.docs.map(row);
  }
  if (!/^[A-Za-z0-9_-]{1,128}$/.test(t)) return [];
  const snap = await getOne(doc(db, 'users', t));
  return snap.exists() ? [row(snap)] : [];
}

/** Client mirror of functions `isProUser`: admin flags (respecting proExpiresAt) or an unexpired Play subscription. */
export function proStatus(u: DocumentData, now = Date.now()): { pro: boolean; source: string; expiresAt: number } {
  const legacy = ['adminGrantedPro', 'isPremium', 'is_premium', 'isPro', 'pro'].some((k) => u[k] === true);
  const adminExpires = toMillis(u.proExpiresAt);
  if (legacy && (!adminExpires || adminExpires > now)) return { pro: true, source: 'Yönetici tanımı / eski kayıt', expiresAt: adminExpires };
  const play = u.playSubscription;
  const playExpires = toMillis(play?.expiresAt);
  if (play?.active === true && playExpires > now) return { pro: true, source: `Google Play (${play.productId ?? ''})`, expiresAt: playExpires };
  return { pro: false, source: legacy ? 'Yönetici tanımının süresi doldu' : 'Yok', expiresAt: 0 };
}

const who = (u: UserRow) => ({ targetUid: u.id, targetUserEmail: u.email || undefined, targetUserName: u.displayName || undefined });

export async function grantPro(u: UserRow, days: number | null): Promise<void> {
  const b = writeBatch(db);
  const expires = days ? Timestamp.fromMillis(Date.now() + days * 86_400_000) : null;
  b.set(doc(db, 'users', u.id), {
    adminGrantedPro: true, isPremium: true, is_premium: true, isPro: true, pro: true, proExpiresAt: expires,
    updatedAt: new Date().toISOString(),
  }, { merge: true });
  auditInBatch(b, { action: 'pro_grant', actionTitle: 'Destek amaçlı Pro tanımlandı', ...who(u), details: { days: days ?? 'unlimited' } });
  await b.commit();
}

export async function revokePro(u: UserRow): Promise<void> {
  const b = writeBatch(db);
  b.set(doc(db, 'users', u.id), {
    adminGrantedPro: false, isPremium: false, is_premium: false, isPro: false, pro: false, proExpiresAt: null,
    updatedAt: new Date().toISOString(),
  }, { merge: true });
  auditInBatch(b, { action: 'pro_revoke', actionTitle: 'Yönetici Pro tanımı kaldırıldı', ...who(u) });
  await b.commit();
}

export interface Moderation { banStatus: 'none' | 'temporary' | 'permanent'; banExpiresAt: string | null; banReason: string | null; restrictedFeatures: string[] }

/**
 * Ban / unban through the `adminSetUserBan` callable (O9): it sets the `banned` and
 * `restrictedFeatures` custom claims, the profile ban fields, user_moderation, the audit entry,
 * and revokes the user's refresh tokens on a ban.
 */
export async function moderate(u: UserRow, m: Moderation): Promise<void> {
  await callAdmin<{ banned: boolean }>('adminSetUserBan', { uid: u.id, ...m });
}

export async function cancelDeletion(u: UserRow): Promise<void> {
  const b = writeBatch(db);
  b.set(doc(db, 'users', u.id), { deletionStatus: 'none', deletionRequestedAt: null, scheduledPermanentDeletionAt: null, updatedAt: new Date().toISOString() }, { merge: true });
  auditInBatch(b, { action: 'cancel_deletion', actionTitle: 'Hesap silme talebi iptal edildi', ...who(u) });
  await b.commit();
}

/** Soft delete with the sync v2 server stamp, so the owner's devices pick it up. */
export async function deleteVaultDocument(u: UserRow, docId: string, title: string): Promise<void> {
  const b = writeBatch(db);
  b.set(doc(db, 'documents', docId), {
    is_deleted: true, isDeleted: true, updated_at: Date.now(), updatedAt: new Date().toISOString(), server_updated_at: serverTimestamp(),
  }, { merge: true });
  auditInBatch(b, { action: 'delete_document', actionTitle: 'Kullanıcı kasa belgesi silindi', ...who(u), details: { documentId: docId, title } });
  await b.commit();
}

export async function removeFriendship(u: UserRow, friendshipId: string, otherUid: string): Promise<void> {
  await deleteDoc(doc(db, 'friendships', friendshipId));
  await writeAudit({ action: 'remove_friendship', actionTitle: 'Arkadaşlık kaldırıldı', ...who(u), details: { friendshipId, otherUid } });
}

export const sendNotice = (data: { uid: string; title: string; message: string; warningType: string; inApp: boolean; email: boolean }) =>
  callAdmin<{ inApp: boolean; emailQueued: boolean }>('adminSendUserNotice', data);

export const NOTICE_LIMIT = 20;
export type Notice = DocumentData & { id: string };

/** The user's last [NOTICE_LIMIT] notices (users/{uid}/notifications), newest first. */
export async function recentNotices(uid: string): Promise<Notice[]> {
  const page = await pageOf(query(collection(db, 'users', uid, 'notifications'), orderBy('timestamp', 'desc')), undefined, NOTICE_LIMIT);
  return page.docs.map(row);
}

/** State the app writes back on the notice (lib/core/services/admin_warning_delivery.dart). */
export function noticeStatus(n: DocumentData): { label: string; tone: string } {
  if (n.dismissedAt) return { label: 'Kullanıcı kapattı', tone: '' };
  if (n.read === true) return { label: 'Okundu', tone: 'success' };
  if (n.deliveredAt) return { label: 'Teslim edildi', tone: 'info' };
  return { label: 'Teslim bekliyor', tone: 'warning' };
}

/**
 * Withdraw a notice: deletes it and, when it is still the user's `latestAdminWarning`, that mirror
 * too, so no device raises it any more. One batch with the audit entry.
 * shortcut: the mirror check uses the page's copy of the user (reloaded after every action); upgrade
 * to a transaction if two admins start notifying the same user at the same time.
 */
export async function deleteNotice(u: UserRow, n: Notice): Promise<void> {
  const b = writeBatch(db);
  b.delete(doc(db, 'users', u.id, 'notifications', n.id));
  if (u.latestAdminWarning?.id === n.id) {
    b.update(doc(db, 'users', u.id), { latestAdminWarning: deleteField(), updatedAt: new Date().toISOString() });
  }
  auditInBatch(b, {
    action: 'delete_notice', actionTitle: 'Kullanıcı uyarısı silindi / geri çekildi', ...who(u),
    details: { notificationId: n.id, title: typeof n.title === 'string' ? n.title : '', status: noticeStatus(n).label },
  });
  await b.commit();
}

export const purgeUser = (uid: string, reason: string) => callAdmin<{ purged: boolean }>('adminPurgeUser', { uid, confirm: uid, reason });
