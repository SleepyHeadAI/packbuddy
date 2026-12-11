import { randomBytes, randomInt, scrypt as scryptCb, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';
import { getAuth } from 'firebase-admin/auth';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { onCall } from 'firebase-functions/v2/https';
import { db } from '../core/app';
import { deps } from '../core/deps';
import { enforceRateLimit, fail, requireAuth, requireObject, requireString } from '../core/guard';
import { otpEmail } from './otpEmail';

const scrypt = promisify(scryptCb) as (code: string, salt: Buffer, keylen: number) => Promise<Buffer>;

export const OTP_TTL_MS = 10 * 60 * 1000;
export const OTP_MAX_ATTEMPTS = 5;

/** Only a salted scrypt hash is stored; a database leak does not reveal live codes cheaply. */
export async function hashCode(code: string, salt: Buffer): Promise<Buffer> {
  return scrypt(code, salt, 32);
}

export function maskEmail(email: string): string {
  const [name, domain] = email.split('@');
  return `${name.slice(0, 2)}${'*'.repeat(Math.max(1, name.length - 2))}@${domain}`;
}

/**
 * Callable: e-mails a 6-digit, single-use code (10 min TTL) to the account's verified address,
 * taken from Firebase Auth (never from the request). A new request replaces the previous code.
 */
export const requestVaultPinResetCode = onCall({ enforceAppCheck: true }, async (req) => {
  const { uid } = requireAuth(req);
  await enforceRateLimit(uid, 'pin_otp_request', 5, 3600);

  const user = await getAuth().getUser(uid);
  if (!user.email || !user.emailVerified) fail('failed-precondition', 'email_not_verified');

  const code = String(randomInt(0, 1_000_000)).padStart(6, '0');
  const salt = randomBytes(16);
  await db().collection('vault_pin_otps').doc(uid).set({
    hash: (await hashCode(code, salt)).toString('base64'),
    salt: salt.toString('base64'),
    attempts: 0,
    createdAt: FieldValue.serverTimestamp(),
    expiresAt: Timestamp.fromMillis(Date.now() + OTP_TTL_MS),
  });

  const profile = await db().collection('users').doc(uid).get();
  const mail = otpEmail(String(profile.get('appLanguage') ?? 'en'), code);
  await deps.email().send({ to: user.email, uid, type: 'vault_pin_reset_code', ...mail });
  return { sentTo: maskEmail(user.email), expiresInSeconds: OTP_TTL_MS / 1000 };
});

/**
 * Callable: checks the code. Wrong codes count against [OTP_MAX_ATTEMPTS]; the code is deleted
 * when it is used, expired or exhausted.
 */
export const verifyVaultPinResetCode = onCall({ enforceAppCheck: true }, async (req) => {
  const { uid } = requireAuth(req);
  const code = requireString(requireObject(req.data), 'code', /^\d{6}$/, 6);
  await enforceRateLimit(uid, 'pin_otp_verify', 20, 3600);

  const ref = db().collection('vault_pin_otps').doc(uid);
  // The attempt is taken in a transaction before comparing, so parallel guesses each use one.
  const otp = await db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return null;
    const d = snap.data()!;
    if ((d.expiresAt as Timestamp).toMillis() <= Date.now() || d.attempts >= OTP_MAX_ATTEMPTS) {
      tx.delete(ref);
      return null;
    }
    tx.update(ref, { attempts: d.attempts + 1 });
    return d;
  });
  if (!otp) fail('deadline-exceeded', 'code_expired');

  const expected = Buffer.from(otp.hash as string, 'base64');
  const actual = await hashCode(code, Buffer.from(otp.salt as string, 'base64'));
  if (!timingSafeEqual(expected, actual)) {
    if (otp.attempts + 1 >= OTP_MAX_ATTEMPTS) await ref.delete();
    fail('invalid-argument', 'code_invalid');
  }
  await ref.delete();
  return { verified: true };
});
