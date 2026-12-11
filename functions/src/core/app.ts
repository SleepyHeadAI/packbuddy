import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

if (getApps().length === 0) initializeApp();

/** Firestore is `eur3`; europe-west1 is inside that multi-region. */
export const REGION = 'europe-west1';

/** Android application id (Google Play package name). */
export const PACKAGE_NAME = 'com.sleepyhead.packbuddy';

/** Store product ids, same as `BillingSubscriptionNotifier.productIds` in the app. */
export const PRODUCT_IDS: ReadonlySet<string> = new Set(['packbuddy_pro_monthly', 'packbuddy_pro_annual']);

/**
 * O10: base-plan list prices (minor units) behind the panel's estimated MRR / ARR. Play reports
 * no price per subscriber, so this is an estimate in one currency.
 * shortcut: one list price per plan, ignores regional prices and promotions; read Play's
 * financial reports when exact revenue is needed. Keep in step with the Play Console.
 */
export const LIST_PRICES = { currency: 'USD', monthlyMinor: 99, annualMinor: 499 } as const;

/** Google Play's service fee on subscriptions. */
export const PLAY_FEE = 0.15;

export const db = () => getFirestore();
