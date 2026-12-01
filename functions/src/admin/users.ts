import { getAuth, UserRecord } from 'firebase-admin/auth';
import { DocumentData, FieldValue, QueryDocumentSnapshot } from 'firebase-admin/firestore';
import * as logger from 'firebase-functions/logger';
import { onCall } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { deletionArchive, purgeUserData } from '../account/deleteAccount';
import { db } from '../core/app';
import { deps } from '../core/deps';
import { LEGACY_PRO_KEYS, toMillis } from '../core/entitlement';
import { AuthContext, enforceRateLimit, fail, requireAdmin, requireObject, requireString } from '../core/guard';
import { writeAudit } from './audit';
import { adminNoticeEmail, inactivityWarningEmail, purgedEmail } from './emails';

const DAY = 86_400_000;
const UID = /^[A-Za-z0-9_-]{1,128}$/;
const ANY_TEXT = /^[\s\S]+$/;

/** Inactivity policy (same as the former mobile admin): weekly warnings from day 150, purge at 180. */
export const INACTIVITY = { warnDays: 150, purgeDays: 180, warnEveryDays: 7, pageSize: 200, maxPurgesPerRun: 100 } as const;

const str = (v: unknown) => (typeof v === 'string' ? v : '');

async function authUserOrNull(uid: string): Promise<UserRecord | null> {
  try {
    return await getAuth().getUser(uid);
  } catch {
    return null;
  }
}

/**
 * Admin purge of one account: anonymous archive, every owned record / Storage object / profile
 * (purgeUserData), then the Auth user. Admin accounts are never purged.
 */
export async function purgeUser(uid: string, actor: AuthContext | 'system', reason: string): Promise<{ email: string; name: string; language: string }> {
  const authUser = await authUserOrNull(uid);
  if (authUser?.customClaims?.admin === true) fail('failed-precondition', 'target_is_admin');
  const profile = (await db().collection('users').doc(uid).get()).data() ?? {};
  const email = authUser?.email ?? str(profile.email);
  const name = str(profile.displayName);
  const language = str(profile.appLanguage);

  const archive = await deletionArchive(uid, str(profile.appPlatform).slice(0, 32) || 'unknown');
  const failures = await purgeUserData(uid, email || undefined);
  if (failures.length) fail('internal', 'purge_incomplete', `purge incomplete: ${failures.join(', ')}`);
  await db().collection('deleted_accounts_archive').add(archive)
    .catch((err) => logger.warn('deleted account archive failed', err));
  if (authUser) {
    await getAuth().deleteUser(uid).catch((err: { code?: string }) => {
      if (err?.code !== 'auth/user-not-found') throw err;
    });
  }
  await writeAudit(actor, {
    action: 'purge_user',
    actionTitle: 'Kullanıcı ve tüm verileri kalıcı olarak silindi',
    targetUid: uid,
    targetUserEmail: email || undefined,
    targetUserName: name || undefined,
    details: { reason },
  });
  return { email, name, language };
}

/** Callable (web admin panel): permanent purge. `confirm` must repeat the target's uid. */
export const adminPurgeUser = onCall({ timeoutSeconds: 300 }, async (req) => {
  const admin = requireAdmin(req);
  const data = requireObject(req.data);
  const uid = requireString(data, 'uid', UID, 128);
  if (data.confirm !== uid) fail('invalid-argument', 'confirmation_mismatch');
  const reason = requireString(data, 'reason', ANY_TEXT, 500).trim();
  if (uid === admin.uid) fail('failed-precondition', 'cannot_purge_self');
  await enforceRateLimit(admin.uid, 'admin_purge', 30, 3600);
  await purgeUser(uid, admin, reason);
  return { purged: true };
});

/**
 * Callable (web admin panel): administrator notice to one user. In-app (notifications doc →
 * `userNotificationPush` sends the FCM push; `latestAdminWarning` for the sync engine) and/or a
 * localized e-mail through the Trigger Email `mail` queue. Account notices need no marketing consent.
 */
export const adminSendUserNotice = onCall(async (req) => {
  const admin = requireAdmin(req);
  const data = requireObject(req.data);
  const uid = requireString(data, 'uid', UID, 128);
  const title = requireString(data, 'title', ANY_TEXT, 120).trim();
  const message = requireString(data, 'message', ANY_TEXT, 2000).trim();
  const warningType = requireString(data, 'warningType', /^[a-z_]{1,32}$/, 32);
  const inApp = data.inApp !== false;
  const sendEmail = data.email === true;
  if (!title || !message) fail('invalid-argument', 'empty_notice');
  if (!inApp && !sendEmail) fail('invalid-argument', 'no_channel');
  await enforceRateLimit(admin.uid, 'admin_notice', 120, 3600);

  const userRef = db().collection('users').doc(uid);
  const profile = (await userRef.get()).data();
  if (!profile) fail('not-found', 'user_not_found');
  const now = Date.now();
  const nowIso = new Date(now).toISOString();
  const update: DocumentData = { updatedAt: nowIso };

  if (inApp) {
    const notif = await userRef.collection('notifications').add({
      title, message, type: warningType, timestamp: now, createdAt: FieldValue.serverTimestamp(), read: false,
    });
    update.latestAdminWarning = { id: notif.id, title, message, type: warningType, timestamp: now, createdAt: nowIso };
  }

  const email = str(profile.email);
  let emailQueued = false;
  if (sendEmail && email) {
    const mail = adminNoticeEmail(profile.appLanguage, { name: str(profile.displayName), title, message });
    await deps.email().send({ to: email, ...mail, type: 'admin_custom_warning', uid });
    update.lastWarningEmailQueuedAt = nowIso;
    update.lastWarningEmailSubject = mail.subject;
    emailQueued = true;
  }
  if (warningType === 'inactivity') {
    update.inactivityWarningCount = FieldValue.increment(1);
    update.lastInactivityWarningAt = nowIso;
  }
  await userRef.set(update, { merge: true });

  await writeAudit(admin, {
    action: 'send_warning',
    actionTitle: `Kullanıcıya yönetici uyarısı gönderildi: ${title}`,
    targetUid: uid,
    targetUserEmail: email || undefined,
    targetUserName: str(profile.displayName) || undefined,
    details: { warningType, message, sentInApp: inApp, sentEmail: emailQueued },
  });
  return { inApp, emailQueued };
});

/**
 * Accounts the inactivity policy never warns or purges: anyone who ever had Pro (an active or past
 * Play subscription, or an admin grant with or without expiry) and banned accounts, whose ban record
 * must outlive the 180 days (purging deletes the Auth user, so the e-mail could sign up again).
 */
export function inactivityExempt(u: DocumentData, now = Date.now()): boolean {
  if (u.playSubscription || LEGACY_PRO_KEYS.some((k) => u[k] === true)) return true;
  const ban = str(u.banStatus);
  return ban === 'permanent' || ban === 'banned' || (ban === 'temporary' && toMillis(u.banExpiresAt) > now);
}

export interface InactivityScanResult {
  scanned: number;
  warningsSent: number;
  purged: number;
  failures: number;
}

/**
 * Inactivity policy on `lastActiveAt` (ISO string written by the app on every sign-in / resume):
 * pages only through users inactive ≥150 days (oldest first), sends the weekly 5th-month warning
 * and purges accounts inactive ≥180 days, except [inactivityExempt] ones. Result → `admin_jobs/inactivity_scan`.
 */
export async function runInactivityScan(actor: AuthContext | 'system', now = Date.now()): Promise<InactivityScanResult> {
  const result: InactivityScanResult = { scanned: 0, warningsSent: 0, purged: 0, failures: 0 };
  const cutoff = new Date(now - INACTIVITY.warnDays * DAY).toISOString();
  const base = db().collection('users').where('lastActiveAt', '<', cutoff).orderBy('lastActiveAt').limit(INACTIVITY.pageSize);
  let last: QueryDocumentSnapshot | undefined;
  for (;;) {
    const page = await (last ? base.startAfter(last) : base).get();
    for (const doc of page.docs) {
      result.scanned++;
      const u = doc.data();
      if (inactivityExempt(u, now)) continue;
      const days = Math.floor((now - (Date.parse(str(u.lastActiveAt)) || now)) / DAY);
      try {
        if (days >= INACTIVITY.purgeDays) {
          if (result.purged >= INACTIVITY.maxPurgesPerRun) continue;
          const purged = await purgeUser(doc.id, actor, `inactive ${days} days`);
          result.purged++;
          if (purged.email) {
            const mail = purgedEmail(purged.language, { name: purged.name });
            await deps.email().send({ to: purged.email, ...mail, type: 'inactivity_purged_6_months', uid: doc.id });
          }
        } else {
          const lastWarning = toMillis(u.lastInactivityWarningAt);
          if (lastWarning && now - lastWarning < INACTIVITY.warnEveryDays * DAY) continue;
          const count = (typeof u.inactivityWarningCount === 'number' ? u.inactivityWarningCount : 0) + 1;
          const email = str(u.email);
          if (email) {
            const remaining = Math.min(30, Math.max(1, INACTIVITY.purgeDays - days));
            const mail = inactivityWarningEmail(u.appLanguage, { name: str(u.displayName), days: remaining, count });
            await deps.email().send({ to: email, ...mail, type: 'inactivity_warning_5th_month', uid: doc.id });
          }
          await doc.ref.set({ lastInactivityWarningAt: new Date(now).toISOString(), inactivityWarningCount: count }, { merge: true });
          result.warningsSent++;
        }
      } catch (err) {
        result.failures++;
        logger.warn('inactivity scan step failed', { uid: doc.id, err });
      }
    }
    if (page.size < INACTIVITY.pageSize) break;
    last = page.docs[page.docs.length - 1];
  }

  await db().collection('admin_jobs').doc('inactivity_scan').set({
    ...result,
    trigger: actor === 'system' ? 'schedule' : actor.email ?? actor.uid,
    lastRunAt: FieldValue.serverTimestamp(),
  });
  if (result.warningsSent || result.purged || result.failures) {
    await writeAudit(actor, {
      action: 'inactivity_scan',
      actionTitle: 'İnaktiflik taraması tamamlandı',
      targetUid: 'system_scan',
      details: { ...result },
    });
  }
  return result;
}

export const adminRunInactivityScan = onCall({ timeoutSeconds: 540, memory: '512MiB' }, async (req) => {
  const admin = requireAdmin(req);
  await enforceRateLimit(admin.uid, 'admin_inactivity_scan', 3, 3600);
  return runInactivityScan(admin);
});

export const inactivityScanWeekly = onSchedule(
  { schedule: 'every monday 04:00', timeZone: 'Europe/Istanbul', timeoutSeconds: 540, memory: '512MiB' },
  async () => {
    const result = await runInactivityScan('system');
    logger.info('Weekly inactivity scan', result);
  },
);
