import { beforeEach, describe, expect, it, vi } from 'vitest';

// Every Firebase call is replaced by a recorder, so the test sees the exact order of the reads.
const calls = vi.hoisted(() => [] as string[]);
const pdf = vi.hoisted(() => new Uint8Array([0x25, 0x50, 0x44, 0x46, 0x2d, 0x31]));
const auditOk = vi.hoisted(() => ({ value: true }));

vi.mock('../firebase', () => ({ db: {}, storage: {}, reasonOf: String }));
vi.mock('firebase/firestore', () => ({
  Timestamp: class {},
  collection: vi.fn(),
  orderBy: vi.fn(),
  query: vi.fn(),
  doc: (_db: unknown, ...path: string[]) => path.join('/'),
}));
vi.mock('firebase/storage', () => ({
  ref: (_storage: unknown, path: string) => path,
  getBytes: async (path: string) => {
    calls.push(`blob:${path}`);
    return pdf.slice().buffer;
  },
}));
vi.mock('../lib/reads', () => ({
  pageOf: vi.fn(),
  getOne: async (path: string) => {
    calls.push(`get:${path}`);
    return { data: () => ({ key: null }) };
  },
}));
vi.mock('../data/audit', () => ({
  writeAudit: async (entry: { action: string; details: { ticketId: string } }) => {
    if (!auditOk.value) throw new Error('permission-denied');
    calls.push(`audit:${entry.action}:${entry.details.ticketId}`);
  },
}));

const { openVaultDocument } = await import('./VaultViewer');

const user = { id: 'u1', email: 'u1@example.com' };
const document = { id: 'd1', title: 'Passport', storagePath: 'users/u1/vault/d1.bin' };

describe('vault support access order', () => {
  beforeEach(() => {
    calls.length = 0;
    auditOk.value = true;
  });

  it('commits the audit entry before the escrow key and the blob are fetched', async () => {
    const kept: Uint8Array[] = [];
    const { mime } = await openVaultDocument(user, document, ' PB-12 ', 'kullanıcı talebi', (b) => kept.push(b));
    expect(calls).toEqual(['audit:view_vault_document:PB-12', 'get:vault_keys/u1', 'blob:users/u1/vault/d1.bin']);
    expect(mime).toBe('application/pdf');
    expect(kept.length).toBe(2); // cipher + plain, zeroed by the viewer on close
  });

  it('fetches nothing when the audit entry cannot be written', async () => {
    auditOk.value = false;
    await expect(openVaultDocument(user, document, 'PB-12', 'kullanıcı talebi', () => {})).rejects.toThrow('permission-denied');
    expect(calls).toEqual([]);
  });
});
