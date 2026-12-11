// Imported first by every test: points the Admin SDK at the emulators before src/ initializes.
import assert from 'node:assert/strict';
import { getApps, initializeApp } from 'firebase-admin/app';
import { getStorage } from 'firebase-admin/storage';
import type { CallableRequest, HttpsError } from 'firebase-functions/v2/https';
import type { PlaySubscriptionPurchase } from '../src/core/deps';

export const PROJECT_ID = 'demo-packbuddy';
export const BUCKET = `${PROJECT_ID}.appspot.com`;

for (const v of ['FIRESTORE_EMULATOR_HOST', 'FIREBASE_AUTH_EMULATOR_HOST', 'FIREBASE_STORAGE_EMULATOR_HOST']) {
  if (!process.env[v]) throw new Error(`${v} is not set: run the tests with \`npm test\` (firebase emulators:exec).`);
}
process.env.GCLOUD_PROJECT = PROJECT_ID;
if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID, storageBucket: BUCKET });

export async function resetEmulators(): Promise<void> {
  await fetch(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT_ID}/databases/(default)/documents`, { method: 'DELETE' });
  await fetch(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/emulator/v1/projects/${PROJECT_ID}/accounts`, { method: 'DELETE' });
  await getStorage().bucket(BUCKET).deleteFiles({ force: true });
}

export interface TestAuth {
  uid: string;
  email?: string;
  email_verified?: boolean;
  auth_time?: number;
  firebase?: { sign_in_provider: string };
}

/** What the web admin panel's Google sign-in puts in the ID token. */
export const GOOGLE_SIGN_IN = { firebase: { sign_in_provider: 'google.com' } } as const;

type Runnable = { run(req: CallableRequest<unknown>): unknown };

/** Invokes a callable's handler the way the Functions runtime would. */
export function call<T = Record<string, unknown>>(fn: Runnable, data: unknown, auth?: TestAuth): Promise<T> {
  const token = auth && { auth_time: Math.floor(Date.now() / 1000), email_verified: false, ...auth };
  return Promise.resolve(fn.run({
    data,
    auth: auth ? { uid: auth.uid, token, rawToken: 'test' } : undefined,
    rawRequest: {},
    acceptsStreaming: false,
  } as unknown as CallableRequest<unknown>)) as Promise<T>;
}

/** Asserts an HttpsError with the given code and `details.reason`. */
export async function rejectsWith(promise: Promise<unknown>, code: string, reason?: string): Promise<void> {
  await assert.rejects(promise, (err: HttpsError) => {
    assert.equal(err.code, code, `code (${err.message})`);
    if (reason) assert.equal((err.details as { reason?: string })?.reason, reason);
    return true;
  });
}

export function futureIso(ms: number): string {
  return new Date(Date.now() + ms).toISOString();
}

export function playSub(overrides: Partial<PlaySubscriptionPurchase> & { productId?: string; expiryTime?: string } = {}): PlaySubscriptionPurchase {
  const { productId = 'packbuddy_pro_monthly', expiryTime = futureIso(30 * 86_400_000), ...rest } = overrides;
  return {
    subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
    acknowledgementState: 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED',
    lineItems: [{ productId, expiryTime, autoRenewingPlan: { autoRenewEnabled: true } }],
    ...rest,
  };
}
