import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

if (getApps().length === 0) initializeApp();

/** Firestore is `eur3`; europe-west1 is inside that multi-region. */
export const REGION = 'europe-west1';

/** Android application id (Google Play package name). */
export const PACKAGE_NAME = 'com.sleepyhead.packbuddy';

/** Store product ids, same as `BillingSubscriptionNotifier.productIds` in the app. */
export const PRODUCT_IDS: ReadonlySet<string> = new Set(['packbuddy_pro_monthly', 'packbuddy_pro_annual']);

export const db = () => getFirestore();
