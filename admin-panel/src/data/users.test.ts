import { beforeEach, describe, expect, it, vi } from 'vitest';

// Every batch write is recorded, so the test sees exactly what one "Sil / Geri çek" commits.
const ops = vi.hoisted(() => [] as string[]);
const pageOf = vi.hoisted(() => vi.fn());

vi.mock('../firebase', () => ({ db: {}, callAdmin: vi.fn() }));
vi.mock('firebase/firestore', () => ({
  Timestamp: class {},
  collection: (_db: unknown, ...path: string[]) => path.join('/'),
  doc: (_db: unknown, ...path: string[]) => path.join('/'),
  deleteField: () => '<deleteField>',
  orderBy: (field: string, dir: string) => `orderBy:${field}:${dir}`,
  query: (...parts: string[]) => parts.join('|'),
  serverTimestamp: vi.fn(),
  where: vi.fn(),
  deleteDoc: vi.fn(),
  writeBatch: () => ({
    delete: (ref: string) => ops.push(`delete:${ref}`),
    update: (ref: string, data: Record<string, unknown>) => ops.push(`update:${ref}:${Object.keys(data).join(',')}`),
    commit: async () => ops.push('commit'),
  }),
}));
vi.mock('../lib/reads', () => ({ pageOf, getOne: vi.fn() }));
vi.mock('./audit', () => ({
  writeAudit: vi.fn(),
  auditInBatch: (_b: unknown, e: { action: string; details: { notificationId: string } }) => ops.push(`audit:${e.action}:${e.details.notificationId}`),
}));

const { deleteNotice, noticeStatus, recentNotices, NOTICE_LIMIT } = await import('./users');

describe('user notices', () => {
  beforeEach(() => {
    ops.length = 0;
  });

  it('lists at most 20 through the read-counted pager, newest first', async () => {
    pageOf.mockResolvedValueOnce({ docs: [{ id: 'n1', data: () => ({ title: 'T' }) }], hasMore: false });
    expect(await recentNotices('u1')).toEqual([{ id: 'n1', title: 'T' }]);
    expect(pageOf).toHaveBeenCalledWith('users/u1/notifications|orderBy:timestamp:desc', undefined, NOTICE_LIMIT);
    expect(NOTICE_LIMIT).toBe(20);
  });

  it('withdrawing the latest warning also clears the latestAdminWarning mirror, in one audited batch', async () => {
    await deleteNotice({ id: 'u1', latestAdminWarning: { id: 'n2' } }, { id: 'n2', title: 'Test' });
    expect(ops).toEqual([
      'delete:users/u1/notifications/n2',
      'update:users/u1:latestAdminWarning,updatedAt',
      'audit:delete_notice:n2',
      'commit',
    ]);
  });

  it('an older warning leaves the mirror of the newer one alone', async () => {
    await deleteNotice({ id: 'u1', latestAdminWarning: { id: 'n3' } }, { id: 'n2' });
    expect(ops).toEqual(['delete:users/u1/notifications/n2', 'audit:delete_notice:n2', 'commit']);
  });

  it('shows the delivery state the app writes back', () => {
    expect(noticeStatus({}).label).toBe('Teslim bekliyor');
    expect(noticeStatus({ deliveredAt: 1 }).label).toBe('Teslim edildi');
    expect(noticeStatus({ deliveredAt: 1, read: true }).label).toBe('Okundu');
    expect(noticeStatus({ deliveredAt: 1, read: true, dismissedAt: 2 }).label).toBe('Kullanıcı kapattı');
  });
});
