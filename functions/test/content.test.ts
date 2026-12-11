import { BUCKET, call, GOOGLE_SIGN_IN, rejectsWith, resetEmulators, TestAuth } from './helpers';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { beforeEach, describe, it } from 'node:test';
import { getStorage } from 'firebase-admin/storage';
import { adminGetContent, adminPublishContent, Manifest, ManifestEntry, sanitizeContent, serveContent } from '../src/admin/content';

const ADMIN = { uid: 'boss', email: 'boss@example.com', email_verified: true, admin: true, ...GOOGLE_SIGN_IN } as TestAuth;
const airline = { airlineName: 'Test Air', iataCode: 'zz', countryFlag: '🏳️', cabinLimitKg: 8, checkedLimitKg: 23, notes: 'n', extra: 'dropped' };

/** Runs the onRequest handler with a minimal req/res pair. */
async function get(path: string): Promise<{ status: number; headers: Record<string, string>; body: string }> {
  const out = { status: 200, headers: {} as Record<string, string>, body: '' };
  const res = {
    status(code: number) { out.status = code; return res; },
    set(k: string, v: string) { out.headers[k] = v; return res; },
    type(t: string) { out.headers['Content-Type'] = t; return res; },
    send(b: Buffer | string) { out.body = b.toString(); return res; },
  };
  await (serveContent as unknown as (req: unknown, res: unknown) => Promise<void>)({ path, method: 'GET' }, res);
  return out;
}

describe('U4-A content pipeline', () => {
  beforeEach(resetEmulators);

  it('publishes a versioned file with its SHA-256 in the manifest and serves both', async () => {
    const first = await call<ManifestEntry>(adminPublishContent, { name: 'airline_baggage', data: { airlines: [airline] } }, ADMIN);
    assert.equal(first.version, 1);
    assert.equal(first.path, 'airline_baggage.v1.json');
    const second = await call<ManifestEntry>(adminPublishContent, { name: 'airline_baggage', data: { airlines: [{ ...airline, checkedLimitKg: 30 }] } }, ADMIN);
    assert.equal(second.version, 2);

    const [file] = await getStorage().bucket(BUCKET).file(`content/${second.path}`).download();
    assert.equal(createHash('sha256').update(file).digest('hex'), second.sha256);
    const stored = JSON.parse(file.toString());
    assert.equal(stored.airlines[0].iataCode, 'ZZ');
    assert.equal(stored.airlines[0].checkedLimitKg, 30);
    assert.equal(stored.airlines[0].extra, undefined); // unknown fields never reach phones

    const manifest = await get('/content/manifest.json');
    assert.equal(manifest.status, 200);
    assert.match(manifest.headers['Cache-Control'], /max-age=300/);
    assert.deepEqual((JSON.parse(manifest.body) as Manifest).files.airline_baggage, second);
    const versioned = await get('/content/airline_baggage.v2.json');
    assert.match(versioned.headers['Cache-Control'], /immutable/);
    assert.equal(versioned.body, file.toString());
    assert.equal((await get('/content/../users/x.json')).status, 404);
    assert.equal((await get('/content/arrival_guide.v9.json')).status, 404);

    const read = await call<{ data: Record<string, unknown> }>(adminGetContent, {}, ADMIN);
    assert.deepEqual(read.data.airline_baggage, stored);
    assert.equal(read.data.arrival_guide, null);
  });

  it('rejects non-admins and invalid payloads', async () => {
    await rejectsWith(call(adminPublishContent, { name: 'airline_baggage', data: { airlines: [airline] } }, { uid: 'u1' }), 'permission-denied');
    await rejectsWith(call(adminPublishContent, { name: 'nope', data: {} }, ADMIN), 'invalid-argument', 'invalid_name');
    await rejectsWith(call(adminPublishContent, { name: 'airline_baggage', data: { airlines: [{ ...airline, checkedLimitKg: 500 }] } }, ADMIN), 'invalid-argument', 'invalid_kg:ZZ');
    await rejectsWith(call(adminPublishContent, { name: 'airline_baggage', data: { airlines: [airline, airline] } }, ADMIN), 'invalid-argument', 'invalid_iata:1');
    await rejectsWith(call(adminPublishContent, { name: 'arrival_guide', data: { countries: { tr: { tip: '5%' } } } }, ADMIN), 'invalid-argument', 'invalid_country:tr');
    assert.deepEqual(sanitizeContent('arrival_guide', { countries: { TR: { tip: '5–10%', transit: '' } } }), { countries: { TR: { tip: '5–10%', transit: null } } });
  });
});
