import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { CallableRequest, FunctionsErrorCode, HttpsError } from 'firebase-functions/v2/https';
import { db } from './app';

/**
 * Every callable failure is an HttpsError whose `details.reason` is a stable, machine-readable
 * snake_case code the app maps to a localized message (the `message` is for logs only).
 */
export function fail(code: FunctionsErrorCode, reason: string, message?: string): never {
  throw new HttpsError(code, message ?? reason, { reason });
}

export interface AuthContext {
  uid: string;
  email?: string;
  emailVerified: boolean;
  /** Seconds since epoch of the last sign-in / re-authentication. */
  authTime: number;
}

export function requireAuth(req: CallableRequest<unknown>): AuthContext {
  const auth = req.auth;
  if (!auth?.uid) fail('unauthenticated', 'auth_required');
  return {
    uid: auth.uid,
    email: typeof auth.token.email === 'string' ? auth.token.email : undefined,
    emailVerified: auth.token.email_verified === true,
    authTime: typeof auth.token.auth_time === 'number' ? auth.token.auth_time : 0,
  };
}

/**
 * Same test as `isAdmin()` in firestore.rules: `admin: true` custom claim on a verified e-mail,
 * signed in with Google.
 */
export function requireAdmin(req: CallableRequest<unknown>): AuthContext {
  const ctx = requireAuth(req);
  const token = req.auth?.token;
  if (token?.admin !== true || !ctx.emailVerified || token.firebase?.sign_in_provider !== 'google.com') {
    fail('permission-denied', 'admin_required');
  }
  return ctx;
}

/** Callable payloads must be plain objects; anything else is rejected before it is read. */
export function requireObject(data: unknown): Record<string, unknown> {
  if (data === undefined || data === null) return {};
  if (typeof data !== 'object' || Array.isArray(data)) fail('invalid-argument', 'invalid_payload');
  return data as Record<string, unknown>;
}

export function requireString(data: Record<string, unknown>, key: string, pattern: RegExp, maxLength = 512): string {
  const value = data[key];
  if (typeof value !== 'string' || value.length === 0 || value.length > maxLength || !pattern.test(value)) {
    fail('invalid-argument', `invalid_${key}`);
  }
  return value;
}

/** Profile-based ban check for callables (the rules read the `banned` claim set with it). */
export async function assertNotBanned(uid: string): Promise<void> {
  const snap = await db().collection('users').doc(uid).get();
  const status = snap.get('banStatus');
  if (status === 'permanent' || status === 'temporary') fail('permission-denied', 'banned');
}

/**
 * Fixed-window rate limit per user and action, stored in `rate_limits/{action}_{uid}`
 * (server-only collection). Every attempt counts, successful or not, so it also caps guessing.
 */
export async function enforceRateLimit(uid: string, action: string, limit: number, windowSeconds: number): Promise<void> {
  const ref = db().collection('rate_limits').doc(`${action}_${uid}`);
  const now = Date.now();
  const allowed = await db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const start = (snap.get('windowStart') as Timestamp | undefined)?.toMillis() ?? 0;
    if (!snap.exists || now - start >= windowSeconds * 1000) {
      tx.set(ref, {
        uid,
        action,
        count: 1,
        windowStart: Timestamp.fromMillis(now),
        expiresAt: Timestamp.fromMillis(now + windowSeconds * 1000),
      });
      return true;
    }
    if ((snap.get('count') as number) >= limit) return false;
    tx.update(ref, { count: FieldValue.increment(1) });
    return true;
  });
  if (!allowed) fail('resource-exhausted', 'rate_limited');
}
