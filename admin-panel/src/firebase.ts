import { initializeApp } from 'firebase/app';
import { initializeAppCheck, ReCaptchaEnterpriseProvider } from 'firebase/app-check';
import { connectAuthEmulator, getAuth } from 'firebase/auth';
import { connectFirestoreEmulator, getFirestore } from 'firebase/firestore';
import { connectFunctionsEmulator, getFunctions, httpsCallable } from 'firebase/functions';
import { connectStorageEmulator, getStorage } from 'firebase/storage';

const env = import.meta.env;
if (!env.VITE_FIREBASE_API_KEY) throw new Error('Firebase web yapılandırması eksik: admin-panel/.env (bkz. .env.example ve README).');

export const app = initializeApp({
  apiKey: env.VITE_FIREBASE_API_KEY,
  authDomain: env.VITE_FIREBASE_AUTH_DOMAIN,
  projectId: env.VITE_FIREBASE_PROJECT_ID || 'packbuddy-1',
  storageBucket: env.VITE_FIREBASE_STORAGE_BUCKET,
  appId: env.VITE_FIREBASE_APP_ID,
});

// App Check (reCAPTCHA Enterprise) before any other service, so every request carries a token and
// the panel keeps working once App Check is enforced in the console.
// shortcut: without VITE_RECAPTCHA_SITE_KEY no token is sent; set it before enforcing App Check.
if (env.VITE_RECAPTCHA_SITE_KEY) {
  initializeAppCheck(app, { provider: new ReCaptchaEnterpriseProvider(env.VITE_RECAPTCHA_SITE_KEY), isTokenAutoRefreshEnabled: true });
}

export const auth = getAuth(app);
// Default web cache is memory-only: nothing the admin reads is persisted in the browser.
export const db = getFirestore(app);
export const functions = getFunctions(app, env.VITE_FUNCTIONS_REGION || 'europe-west1');
export const storage = getStorage(app);

if (env.VITE_USE_EMULATORS === 'true') {
  connectAuthEmulator(auth, 'http://127.0.0.1:9099', { disableWarnings: true });
  connectFirestoreEmulator(db, '127.0.0.1', 8080);
  connectFunctionsEmulator(functions, '127.0.0.1', 5001);
  connectStorageEmulator(storage, '127.0.0.1', 9199);
}

/** Typed admin callable (functions/src/admin/*). */
export async function callAdmin<T>(name: string, data: Record<string, unknown> = {}): Promise<T> {
  const res = await httpsCallable<Record<string, unknown>, T>(functions, name)(data);
  return res.data;
}

/** Stable `details.reason` of a callable error (functions/src/core/guard.ts `fail`). */
export function reasonOf(err: unknown): string {
  const e = err as { details?: { reason?: string }; code?: string; message?: string };
  return e?.details?.reason ?? e?.code ?? e?.message ?? String(err);
}
