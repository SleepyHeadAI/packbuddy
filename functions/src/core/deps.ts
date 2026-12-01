import { androidpublisher, auth } from '@googleapis/androidpublisher';
import { FieldValue } from 'firebase-admin/firestore';
import { getMessaging, MulticastMessage, BatchResponse } from 'firebase-admin/messaging';
import { getRemoteConfig, RemoteConfigTemplate } from 'firebase-admin/remote-config';
import { db } from './app';

/** Subset of Play Developer API `SubscriptionPurchaseV2` this backend reads. */
export interface PlaySubscriptionPurchase {
  subscriptionState?: string | null;
  acknowledgementState?: string | null;
  linkedPurchaseToken?: string | null;
  externalAccountIdentifiers?: { obfuscatedExternalAccountId?: string | null } | null;
  lineItems?: Array<{
    productId?: string | null;
    expiryTime?: string | null;
    autoRenewingPlan?: { autoRenewEnabled?: boolean | null } | null;
    offerDetails?: { basePlanId?: string | null } | null;
    offerPhase?: { freeTrial?: object | null } | null;
  }> | null;
}

export interface PlayApi {
  getSubscription(packageName: string, token: string): Promise<PlaySubscriptionPurchase>;
  acknowledge(packageName: string, productId: string, token: string): Promise<void>;
}

export interface PushSender {
  sendEachForMulticast(message: MulticastMessage): Promise<BatchResponse>;
}

export interface EmailMessage {
  to: string;
  subject: string;
  text: string;
  html: string;
  /** Tag for the queue document (e.g. `vault_pin_reset_code`). */
  type: string;
  uid: string;
}

/** Provider-neutral mail transport. Swap the implementation to move off the Trigger Email extension. */
export interface EmailSender {
  send(message: EmailMessage): Promise<void>;
}

/**
 * Keyless auth: Application Default Credentials of the functions' runtime service account,
 * which is invited in Play Console (no JSON key exists anywhere).
 */
function createPlayApi(): PlayApi {
  const client = androidpublisher({
    version: 'v3',
    auth: new auth.GoogleAuth({ scopes: ['https://www.googleapis.com/auth/androidpublisher'] }),
  });
  return {
    async getSubscription(packageName, token) {
      const res = await client.purchases.subscriptionsv2.get({ packageName, token });
      return res.data;
    },
    async acknowledge(packageName, productId, token) {
      await client.purchases.subscriptions.acknowledge({ packageName, subscriptionId: productId, token, requestBody: {} });
    },
  };
}

/** Queues mail for the Firebase "Trigger Email" extension (same `mail` collection the admin panel uses). */
export const mailCollectionSender: EmailSender = {
  async send(m) {
    await db().collection('mail').add({
      to: [m.to],
      message: { subject: m.subject, text: m.text, html: m.html },
      type: m.type,
      targetUid: m.uid,
      createdAt: FieldValue.serverTimestamp(),
    });
  },
};

/** Remote Config template access (admin panel editor + stats rollup's update thresholds). */
export interface RemoteConfigApi {
  getTemplate(): Promise<RemoteConfigTemplate>;
  /** Rejects when `template.etag` is stale (someone published in between). */
  publishTemplate(template: RemoteConfigTemplate): Promise<RemoteConfigTemplate>;
}

let playApi: PlayApi | undefined;

/** Injection points; tests replace them, production uses the real services. */
export const deps = {
  play: (): PlayApi => (playApi ??= createPlayApi()),
  push: (): PushSender => getMessaging(),
  email: (): EmailSender => mailCollectionSender,
  remoteConfig: (): RemoteConfigApi => getRemoteConfig(),
};
