import { DocumentData, Timestamp } from 'firebase-admin/firestore';

/**
 * Server-enforced vault quotas (also in storage.rules). The app reads its free-plan limits from
 * Firebase Remote Config (lib/core/services/remote_config_service.dart) and clamps the vault
 * parameters (free_max_vault_docs, free_max_cloud_mb, max_single_file_mb, pro_max_cloud_gb) to
 * these values, so Remote Config can only tighten them; test/core/remote_config_service_test.dart
 * keeps both sides equal. Raise a quota here (and in storage.rules) before raising it remotely.
 */
export const LIMITS = {
  freeMaxVaultDocs: 5,
  freeMaxBytes: 50 * 1024 * 1024,
  proMaxBytes: 5 * 1024 * 1024 * 1024,
  maxSingleFileBytes: 10 * 1024 * 1024,
  /** AES-GCM envelope per stored blob (header + nonce + tag, with margin), as in storage.rules. */
  envelopeBytes: 64,
} as const;

/** Legacy Pro flags; only admins can set them to true (firestore.rules block self-elevation). */
export const LEGACY_PRO_KEYS = ['adminGrantedPro', 'isPremium', 'is_premium', 'isPro', 'pro'] as const;

export function toMillis(value: unknown): number {
  if (value instanceof Timestamp) return value.toMillis();
  if (typeof value === 'number') return value;
  if (typeof value === 'string') return Date.parse(value) || 0;
  return 0;
}

/**
 * Server view of Pro for users/{uid}: an admin grant (legacy flags, optional `proExpiresAt`) or an
 * active, unexpired Google Play subscription verified by this backend (`playSubscription`).
 * Clients can't write any of these fields to true (see firestore.rules).
 */
export function isProUser(data: DocumentData | undefined, now = Date.now()): boolean {
  if (!data) return false;
  if (LEGACY_PRO_KEYS.some((k) => data[k] === true)) {
    const expires = toMillis(data.proExpiresAt);
    if (expires === 0 || expires > now) return true;
  }
  const play = data.playSubscription;
  return play?.active === true && toMillis(play.expiresAt) > now;
}
