import { BUCKET, resetEmulators } from './helpers';
import assert from 'node:assert/strict';
import { beforeEach, describe, it } from 'node:test';
import { Timestamp } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { db } from '../src/core/app';
import { LIMITS } from '../src/core/entitlement';
import { excessFiles, StoredFile, vaultQuotaOnDelete, vaultQuotaOnFinalize } from '../src/storage/vaultQuota';

const MB = 1024 * 1024;
const file = (i: number, size = 1000): StoredFile => ({ name: `users/u/vault/${i}.bin`, size, createdMs: i });
const storageEvent = (name: string) => ({ data: { bucket: BUCKET, name } }) as unknown as Parameters<typeof vaultQuotaOnFinalize.run>[0];

async function upload(uid: string, id: number, size = 1000): Promise<string> {
  const name = `users/${uid}/vault/doc-${id}.bin`;
  await getStorage().bucket(BUCKET).file(name).save(Buffer.alloc(size, 7), { contentType: 'application/octet-stream' });
  return name;
}

async function exists(name: string): Promise<boolean> {
  return (await getStorage().bucket(BUCKET).file(name).exists())[0];
}

describe('excessFiles (plan policy, same numbers as ProFeatureGate)', () => {
  it('Free: the 6th file is excess, the first five are kept', () => {
    const files = [1, 2, 3, 4, 5, 6].map((i) => file(i));
    assert.deepEqual([...excessFiles(files, false)], ['users/u/vault/6.bin']);
  });

  it('Free: 50 MB total; Pro: no file-count limit', () => {
    const big = [1, 2, 3, 4, 5].map((i) => file(i, 10 * MB));
    assert.equal(excessFiles(big, false).size, 0);
    assert.deepEqual([...excessFiles([...big.slice(0, 4), file(5, 10 * MB + 1000)], false)], ['users/u/vault/5.bin']);
    assert.equal(excessFiles([1, 2, 3, 4, 5, 6, 7, 8].map((i) => file(i, 9 * MB)), true).size, 0);
  });

  it('any plan: a single file over 10 MB (+ envelope) is excess', () => {
    const tooBig = file(1, LIMITS.maxSingleFileBytes + LIMITS.envelopeBytes + 1);
    assert.equal(excessFiles([tooBig], true).has(tooBig.name), true);
  });

  it('decides by upload time, so concurrent uploads keep the earliest', () => {
    const files = [file(7), file(3), file(5), file(1), file(2), file(9)];
    assert.deepEqual([...excessFiles(files, false)], ['users/u/vault/9.bin']);
  });
});

describe('vaultQuota triggers (Storage emulator)', () => {
  beforeEach(resetEmulators);

  it('deletes a Free user\'s 6th upload and records server-side usage', async () => {
    await db().collection('users').doc('free').set({ isPro: false });
    const names: string[] = [];
    for (let i = 1; i <= 6; i++) {
      names.push(await upload('free', i));
      await new Promise((r) => setTimeout(r, 5)); // distinct timeCreated
    }
    await vaultQuotaOnFinalize.run(storageEvent(names[5]));

    assert.equal(await exists(names[5]), false);
    assert.equal(await exists(names[4]), true);
    const usage = (await db().collection('users').doc('free').get()).get('vaultUsage');
    assert.equal(usage.count, 5);
    assert.equal(usage.bytes, 5000);
    assert.equal(usage.lastRejectedPath, names[5]);
  });

  it('keeps a Pro user\'s 6th upload (verified Play subscription)', async () => {
    await db().collection('users').doc('pro').set({
      playSubscription: { active: true, expiresAt: Timestamp.fromMillis(Date.now() + 86_400_000) },
    });
    let last = '';
    for (let i = 1; i <= 6; i++) last = await upload('pro', i);
    await vaultQuotaOnFinalize.run(storageEvent(last));
    assert.equal(await exists(last), true);
    assert.equal((await db().collection('users').doc('pro').get()).get('vaultUsage.count'), 6);
  });

  it('an expired Play subscription counts as Free', async () => {
    await db().collection('users').doc('lapsed').set({
      playSubscription: { active: true, expiresAt: Timestamp.fromMillis(Date.now() - 1000) },
    });
    let last = '';
    for (let i = 1; i <= 6; i++) last = await upload('lapsed', i);
    await vaultQuotaOnFinalize.run(storageEvent(last));
    assert.equal(await exists(last), false);
  });

  it('a delete recounts usage; a deleted account\'s profile is never recreated; other paths are ignored', async () => {
    await db().collection('users').doc('free').set({});
    const name = await upload('free', 1);
    await vaultQuotaOnFinalize.run(storageEvent(name));
    await getStorage().bucket(BUCKET).file(name).delete();
    await vaultQuotaOnDelete.run(storageEvent(name));
    assert.equal((await db().collection('users').doc('free').get()).get('vaultUsage.count'), 0);

    const orphan = await upload('gone', 1);
    await vaultQuotaOnFinalize.run(storageEvent(orphan));
    assert.equal((await db().collection('users').doc('gone').get()).exists, false);

    await vaultQuotaOnFinalize.run(storageEvent('public/banner.png'));
  });
});
