import { createHash } from 'node:crypto';
import { getStorage } from 'firebase-admin/storage';
import * as logger from 'firebase-functions/logger';
import { onCall, onRequest } from 'firebase-functions/v2/https';
import { AuthContext, enforceRateLimit, fail, requireAdmin, requireObject, requireString } from '../core/guard';
import { writeAudit } from './audit';

/**
 * U4-A static content pipeline, 0 Firestore reads on phones. The panel publishes one immutable,
 * versioned JSON file per content set plus a small manifest (version, SHA-256, size) to Cloud
 * Storage `content/`; [serveContent] serves both through the Firebase Hosting CDN at
 * https://packbuddy.app/content/... (firebase.json rewrite). The app checks the manifest at most
 * once a day, downloads only a changed file, verifies its SHA-256 and keeps its bundled data as
 * the fallback (lib/core/services/remote_content_service.dart).
 *
 * Payloads are overrides merged by key over the bundled data (airline IATA code, country code),
 * so a publish can add or correct entries but never remove bundled ones.
 */
export const CONTENT_NAMES = ['airline_baggage', 'arrival_guide'] as const;
export type ContentName = typeof CONTENT_NAMES[number];
export const CONTENT_PREFIX = 'content/';
const MANIFEST = `${CONTENT_PREFIX}manifest.json`;
const MAX_BYTES = 512 * 1024;
const FILE_PATH = /^\/content\/(manifest\.json|[a-z_]+\.v\d{1,9}\.json)$/;

export interface ManifestEntry { version: number; path: string; sha256: string; bytes: number; publishedAt: string }
export interface Manifest { schema: 1; updatedAt: string | null; files: Partial<Record<ContentName, ManifestEntry>> }

type Obj = Record<string, unknown>;
const obj = (v: unknown, reason: string): Obj => {
  if (!v || typeof v !== 'object' || Array.isArray(v)) fail('invalid-argument', reason);
  return v as Obj;
};
const text = (v: unknown, max: number, reason: string, fallback?: string): string => {
  if (v === undefined && fallback !== undefined) return fallback;
  if (typeof v !== 'string' || v.trim().length > max) fail('invalid-argument', reason);
  return v.trim();
};
const num = (v: unknown, max: number, reason: string, fallback: number, integer = false): number => {
  if (v === undefined) return fallback;
  if (typeof v !== 'number' || !Number.isFinite(v) || v < 0 || v > max || (integer && !Number.isInteger(v))) fail('invalid-argument', reason);
  return v;
};

function farePackage(raw: unknown, at: string): Obj {
  const p = obj(raw, `invalid_package:${at}`);
  const id = text(p.id, 40, `invalid_package_id:${at}`);
  if (!/^[A-Za-z0-9_-]+$/.test(id)) fail('invalid-argument', `invalid_package_id:${at}`);
  return {
    id,
    name: text(p.name, 40, `invalid_package_name:${at}`),
    cabinLimitKg: num(p.cabinLimitKg, 50, `invalid_kg:${at}`, 8),
    cabinDimensions: text(p.cabinDimensions, 40, `invalid_dimensions:${at}`, '55 x 40 x 23 cm'),
    personalItemLimitKg: num(p.personalItemLimitKg, 50, `invalid_kg:${at}`, 4),
    personalItemDimensions: text(p.personalItemDimensions, 40, `invalid_dimensions:${at}`, '40 x 30 x 15 cm'),
    checkedLimitKg: num(p.checkedLimitKg, 100, `invalid_kg:${at}`, 20),
    cabinPieces: num(p.cabinPieces, 10, `invalid_pieces:${at}`, 1, true),
    checkedPieces: num(p.checkedPieces, 10, `invalid_pieces:${at}`, 1, true),
    description: text(p.description, 400, `invalid_description:${at}`, ''),
  };
}

/**
 * Validates a payload and keeps only the fields the app reads (the shape of
 * `AirlineBaggageRule.toJson()` / `ArrivalFacts`). Throws `invalid-argument` with a reason that
 * names the offending entry.
 */
export function sanitizeContent(name: ContentName, data: unknown): Obj {
  const d = obj(data, 'invalid_data');
  if (name === 'airline_baggage') {
    if (!Array.isArray(d.airlines) || d.airlines.length === 0 || d.airlines.length > 300) fail('invalid-argument', 'invalid_airlines');
    const seen = new Set<string>();
    return {
      airlines: d.airlines.map((raw, i) => {
        const a = obj(raw, `invalid_airline:${i}`);
        const code = text(a.iataCode, 3, `invalid_iata:${i}`).toUpperCase();
        if (!/^[A-Z0-9]{2,3}$/.test(code) || seen.has(code)) fail('invalid-argument', `invalid_iata:${i}`);
        seen.add(code);
        const packages = a.packages === undefined ? [] : a.packages;
        if (!Array.isArray(packages) || packages.length > 12) fail('invalid-argument', `invalid_packages:${code}`);
        const airlineName = text(a.airlineName, 80, `invalid_name:${code}`);
        if (!airlineName) fail('invalid-argument', `invalid_name:${code}`);
        return {
          airlineName,
          iataCode: code,
          countryFlag: text(a.countryFlag, 16, `invalid_flag:${code}`, ''),
          cabinLimitKg: num(a.cabinLimitKg, 50, `invalid_kg:${code}`, 8),
          cabinDimensions: text(a.cabinDimensions, 40, `invalid_dimensions:${code}`, '55 x 40 x 23 cm'),
          personalItemLimitKg: num(a.personalItemLimitKg, 50, `invalid_kg:${code}`, 4),
          personalItemDimensions: text(a.personalItemDimensions, 40, `invalid_dimensions:${code}`, '40 x 30 x 15 cm'),
          checkedLimitKg: num(a.checkedLimitKg, 100, `invalid_kg:${code}`, 20),
          notes: text(a.notes, 600, `invalid_notes:${code}`, ''),
          packages: packages.map((p, j) => farePackage(p, `${code}.${j}`)),
        };
      }),
    };
  }
  const countries = obj(d.countries, 'invalid_countries');
  const entries = Object.entries(countries);
  if (entries.length === 0 || entries.length > 260) fail('invalid-argument', 'invalid_countries');
  return {
    countries: Object.fromEntries(entries.map(([code, raw]) => {
      if (!/^[A-Z]{2}$/.test(code)) fail('invalid-argument', `invalid_country:${code}`);
      const c = obj(raw, `invalid_country:${code}`);
      const transit = c.transit === null || c.transit === undefined ? null : text(c.transit, 60, `invalid_transit:${code}`);
      return [code, { tip: text(c.tip, 20, `invalid_tip:${code}`), transit: transit || null }];
    })),
  };
}

const bucket = () => getStorage().bucket();

/** The live manifest and its Storage generation (0 = none yet), for a conditional rewrite. */
async function readManifest(): Promise<{ manifest: Manifest; generation: number }> {
  const file = bucket().file(MANIFEST);
  const [exists] = await file.exists();
  if (!exists) return { manifest: { schema: 1, updatedAt: null, files: {} }, generation: 0 };
  const [meta] = await file.getMetadata();
  const generation = Number(meta.generation);
  const [buf] = await bucket().file(MANIFEST, { generation }).download();
  return { manifest: JSON.parse(buf.toString('utf8')) as Manifest, generation };
}

export async function publishContent(admin: AuthContext, name: ContentName, data: unknown): Promise<ManifestEntry> {
  const body = Buffer.from(JSON.stringify(sanitizeContent(name, data)), 'utf8');
  if (body.length > MAX_BYTES) fail('invalid-argument', 'too_large');
  const { manifest, generation } = await readManifest();
  const version = (manifest.files[name]?.version ?? 0) + 1;
  const entry: ManifestEntry = {
    version,
    path: `${name}.v${version}.json`,
    sha256: createHash('sha256').update(body).digest('hex'),
    bytes: body.length,
    publishedAt: new Date().toISOString(),
  };
  try {
    // A versioned file is cached forever by the CDN: it must never be rewritten.
    await bucket().file(CONTENT_PREFIX + entry.path).save(body, {
      resumable: false,
      contentType: 'application/json',
      metadata: { cacheControl: 'public, max-age=31536000, immutable' },
      preconditionOpts: { ifGenerationMatch: 0 },
    });
    const next: Manifest = { schema: 1, updatedAt: entry.publishedAt, files: { ...manifest.files, [name]: entry } };
    await bucket().file(MANIFEST).save(JSON.stringify(next), {
      resumable: false,
      contentType: 'application/json',
      metadata: { cacheControl: 'public, max-age=300' },
      preconditionOpts: { ifGenerationMatch: generation },
    });
  } catch (err) {
    if ((err as { code?: number }).code === 412) fail('aborted', 'concurrent_publish');
    throw err;
  }
  await writeAudit(admin, {
    action: 'content_publish',
    actionTitle: 'Uygulama içeriği yayınlandı',
    targetUid: 'content',
    details: { name, version, sha256: entry.sha256, bytes: entry.bytes },
  });
  return entry;
}

const requireName = (data: Obj): ContentName => {
  const name = requireString(data, 'name', /^[a-z_]+$/, 40);
  if (!(CONTENT_NAMES as readonly string[]).includes(name)) fail('invalid-argument', 'invalid_name');
  return name as ContentName;
};

export const adminPublishContent = onCall(async (req) => {
  const admin = requireAdmin(req);
  const data = requireObject(req.data);
  const name = requireName(data);
  await enforceRateLimit(admin.uid, 'admin_content_publish', 30, 3600);
  return publishContent(admin, name, data.data);
});

/** The manifest and the published payload of each content set (null = only bundled data). */
export const adminGetContent = onCall(async (req) => {
  requireAdmin(req);
  const { manifest } = await readManifest();
  const data: Partial<Record<ContentName, unknown>> = {};
  for (const name of CONTENT_NAMES) {
    const entry = manifest.files[name];
    data[name] = entry ? JSON.parse((await bucket().file(CONTENT_PREFIX + entry.path).download())[0].toString('utf8')) : null;
  }
  return { manifest, data };
});

/**
 * Public GET of `/content/manifest.json` and `/content/<name>.v<n>.json` behind the Hosting CDN:
 * the manifest is cached 5 minutes, a versioned file for a year (it never changes).
 */
export const serveContent = onRequest({ memory: '256MiB' }, async (req, res) => {
  const match = FILE_PATH.exec(req.path);
  if ((req.method !== 'GET' && req.method !== 'HEAD') || !match) {
    res.status(404).set('Cache-Control', 'public, max-age=60').send('Not found');
    return;
  }
  try {
    const [buf] = await bucket().file(CONTENT_PREFIX + match[1]).download();
    res.set('Cache-Control', match[1] === 'manifest.json' ? 'public, max-age=300, s-maxage=300' : 'public, max-age=31536000, s-maxage=31536000, immutable');
    res.type('application/json').send(buf);
  } catch (err) {
    if ((err as { code?: number }).code !== 404) logger.warn('serveContent failed', { path: req.path, err });
    res.status(404).set('Cache-Control', 'public, max-age=60').send('Not found');
  }
});
