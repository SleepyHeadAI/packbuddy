import { FieldValue } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import * as logger from 'firebase-functions/logger';
import { defineString } from 'firebase-functions/params';
import { onObjectDeleted, onObjectFinalized } from 'firebase-functions/v2/storage';
import { db } from '../core/app';
import { isProUser, LIMITS } from '../core/entitlement';

const VAULT_PATH = /^users\/([^/]+)\/vault\//;

export interface StoredFile {
  name: string;
  size: number;
  createdMs: number;
}

/**
 * Files that do not fit the plan, oldest kept first: Free = 5 files and 50 MB, Pro = 5 GB,
 * any plan = 10 MB per file (+ AES-GCM envelope). Concurrent uploads resolve deterministically:
 * the earliest ones fit, the rest are excess. Existing files are never judged by a newer upload.
 */
export function excessFiles(files: StoredFile[], isPro: boolean): Set<string> {
  const sorted = [...files].sort((a, b) => a.createdMs - b.createdMs || a.name.localeCompare(b.name));
  const excess = new Set<string>();
  let count = 0;
  let bytes = 0;
  for (const f of sorted) {
    const maxBytes = isPro ? LIMITS.proMaxBytes : LIMITS.freeMaxBytes + (count + 1) * LIMITS.envelopeBytes;
    const fits = f.size <= LIMITS.maxSingleFileBytes + LIMITS.envelopeBytes &&
      bytes + f.size <= maxBytes &&
      (isPro || count < LIMITS.freeMaxVaultDocs);
    if (!fits) {
      excess.add(f.name);
      continue;
    }
    count++;
    bytes += f.size;
  }
  return excess;
}

async function listVault(bucketName: string, uid: string): Promise<StoredFile[]> {
  const [files] = await getStorage().bucket(bucketName).getFiles({ prefix: `users/${uid}/vault/` });
  return files.map((f) => ({
    name: f.name,
    size: Number(f.metadata.size ?? 0),
    createdMs: Date.parse(String(f.metadata.timeCreated ?? '')) || 0,
  }));
}

/**
 * Re-counts the user's vault from Storage itself (never from client metadata) and, when
 * [finalizedName] does not fit the server-side plan, deletes it. Usage lands in
 * `users/{uid}.vaultUsage` (client-immutable), which storage.rules also reads to block uploads early.
 */
export async function enforceVaultQuota(bucketName: string, uid: string, finalizedName?: string): Promise<{ rejected: boolean }> {
  let files = await listVault(bucketName, uid);
  const userRef = db().collection('users').doc(uid);
  const user = await userRef.get();
  const isPro = isProUser(user.data());
  const rejected = finalizedName !== undefined && excessFiles(files, isPro).has(finalizedName);

  const usage: Record<string, unknown> = { updatedAt: FieldValue.serverTimestamp() };
  if (rejected) {
    await getStorage().bucket(bucketName).file(finalizedName).delete({ ignoreNotFound: true });
    files = files.filter((f) => f.name !== finalizedName);
    usage.lastRejectedPath = finalizedName;
    usage.lastRejectedAt = FieldValue.serverTimestamp();
    logger.warn('Vault upload over quota removed', { uid, path: finalizedName, isPro });
  }
  usage.count = files.length;
  usage.bytes = files.reduce((sum, f) => sum + f.size, 0);
  // A deleted account's purge also fires these triggers: `update` never recreates the profile,
  // even if the account is deleted between the read above and this write (NOT_FOUND = 5).
  if (user.exists) {
    await userRef.update({ vaultUsage: usage }).catch((err: { code?: number }) => {
      if (err?.code !== 5) throw err;
    });
  }
  return { rejected };
}

/**
 * Storage triggers must run in the default bucket's location (Console > Storage), which may
 * differ from Firestore's eur3. The first `firebase deploy` asks for it and stores it in
 * functions/.env.<projectId>.
 */
export const VAULT_BUCKET_REGION = defineString('VAULT_BUCKET_REGION', {
  description: 'Location of the default Storage bucket (Firebase Console > Storage), e.g. us-central1',
});

export const vaultQuotaOnFinalize = onObjectFinalized({ region: VAULT_BUCKET_REGION }, async (event) => {
  const uid = VAULT_PATH.exec(event.data.name)?.[1];
  if (uid) await enforceVaultQuota(event.data.bucket, uid, event.data.name);
});

export const vaultQuotaOnDelete = onObjectDeleted({ region: VAULT_BUCKET_REGION }, async (event) => {
  const uid = VAULT_PATH.exec(event.data.name)?.[1];
  if (uid) await enforceVaultQuota(event.data.bucket, uid);
});
