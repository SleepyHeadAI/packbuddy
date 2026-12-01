/**
 * In-browser vault decryption (Web Crypto). Formats written by the app's SecurityService:
 *   PBENC2: "PBENC2" | nonce(12) | AES-256-GCM ciphertext | tag(16)   — current
 *   PBENC1: "PBENC1" | IV(16)    | AES-256-CBC/PKCS7 ciphertext       — legacy, read-only
 * The key is the owner's escrowed raw key (vault_keys/{uid}.key, base64). Plaintext never
 * leaves this tab.
 */
const HEADER = 6;
const NONCE = 12;
const IV = 16;
const TAG = 16;

export class VaultDecryptError extends Error {}

const ascii = (bytes: Uint8Array, n: number) => String.fromCharCode(...bytes.subarray(0, n));

export function vaultFormat(bytes: Uint8Array): 'gcm' | 'cbc' | 'plain' {
  const head = bytes.length >= HEADER ? ascii(bytes, HEADER) : '';
  if (head === 'PBENC2' && bytes.length >= HEADER + NONCE + TAG) return 'gcm';
  if (head === 'PBENC1' && bytes.length >= HEADER + IV) return 'cbc';
  return 'plain';
}

export function sniffMime(b: Uint8Array): string | null {
  if (b.length >= 4 && b[0] === 0x25 && b[1] === 0x50 && b[2] === 0x44 && b[3] === 0x46) return 'application/pdf';
  if (b.length >= 3 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return 'image/jpeg';
  if (b.length >= 4 && b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47) return 'image/png';
  if (b.length >= 4 && ascii(b, 4) === 'GIF8') return 'image/gif';
  if (b.length >= 12 && ascii(b, 4) === 'RIFF' && String.fromCharCode(...b.subarray(8, 12)) === 'WEBP') return 'image/webp';
  return null;
}

export function base64ToBytes(b64: string): Uint8Array {
  const clean = b64.includes(',') ? b64.slice(b64.indexOf(',') + 1) : b64;
  const bin = atob(clean.trim());
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

/** Same historical seed derivations as SecurityService._resolveCandidateKeys (PBENC1 only). */
export function legacySeedStrings(seeds: string[]): string[] {
  const out: string[] = [];
  for (const raw of new Set(seeds.map((s) => s.trim()).filter(Boolean))) {
    out.push(`packbuddy_vault_key_${raw}_salt_2026`, `pb_vault_${raw}`, `packbuddy_vault_${raw}`, `vault_key_${raw}`,
      `packbuddy_vault_key_${raw}_salt_2025`, `packbuddy_vault_key_${raw}`, raw);
    const prefix = raw.includes('@') ? raw.split('@')[0] : '';
    if (prefix) out.push(`packbuddy_vault_key_${prefix}_salt_2026`, `pb_vault_${prefix}`);
  }
  out.push('packbuddy_vault_key__salt_2026', 'pb_vault_');
  return out;
}

const sha256 = async (s: string) => new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s)));

const aesKey = (raw: Uint8Array, name: 'AES-GCM' | 'AES-CBC') =>
  crypto.subtle.importKey('raw', raw as BufferSource, { name }, false, ['decrypt']);

/**
 * Decrypts a vault blob. [keyBase64] is the owner's escrow key; [seeds] (owner uid / e-mail) are
 * only used for legacy PBENC1 files. Throws [VaultDecryptError] when no key opens the file.
 */
export async function decryptVault(bytes: Uint8Array, keyBase64: string | null, seeds: string[]): Promise<Uint8Array> {
  const format = vaultFormat(bytes);
  if (format === 'plain') return bytes;

  if (format === 'gcm') {
    if (!keyBase64) throw new VaultDecryptError('no_escrow_key');
    const raw = base64ToBytes(keyBase64);
    try {
      const key = await aesKey(raw, 'AES-GCM');
      const iv = bytes.subarray(HEADER, HEADER + NONCE);
      return new Uint8Array(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: iv as BufferSource }, key, bytes.subarray(HEADER + NONCE) as BufferSource));
    } catch {
      throw new VaultDecryptError('wrong_key_or_tampered');
    } finally {
      raw.fill(0);
    }
  }

  const iv = bytes.subarray(HEADER, HEADER + IV);
  const data = bytes.subarray(HEADER + IV);
  const candidates: Uint8Array[] = [];
  if (keyBase64) candidates.push(base64ToBytes(keyBase64));
  for (const s of legacySeedStrings(seeds)) candidates.push(await sha256(s));
  let fallback: Uint8Array | null = null;
  try {
    for (const raw of candidates) {
      try {
        const plain = new Uint8Array(await crypto.subtle.decrypt({ name: 'AES-CBC', iv: iv as BufferSource }, await aesKey(raw, 'AES-CBC'), data as BufferSource));
        if (plain.length === 0 || vaultFormat(plain) !== 'plain') continue;
        if (sniffMime(plain)) return plain;
        fallback ??= plain; // CBC has no tag: a wrong key can still unpad; prefer a recognizable file
      } catch {
        // wrong key → bad padding; try the next candidate
      }
    }
  } finally {
    candidates.forEach((c) => c.fill(0));
  }
  if (fallback) return fallback;
  throw new VaultDecryptError('no_matching_key');
}
