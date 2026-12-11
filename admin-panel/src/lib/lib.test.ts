import { describe, expect, it } from 'vitest';
import firebaseConfig from '../../../firebase.json';
import contract from '../../schema-contract.json';
import { featureRegistry, registryParams, LiveMetric } from '../config/featureRegistry';
import { isResidue } from './consent';
import { toCsv } from './export';
import { rcDiff, rcValueError, RcParam } from './rc';
import { aggregationReads, cached, invalidate, queryReads } from './reads';
import { CONTENT_SETS, parseContent } from './content';
import { eventLabel, EVENT_GROUPS, humanize, screenLabel } from './eventLabels';
import { fmtDay, fmtDelta, fmtDuration } from './format';
import { compareRows, pctChange, periodCompare } from './series';
import { base64ToBytes, decryptVault, legacySeedStrings, sniffMime, vaultFormat } from './vaultCrypto';

const enc = new TextEncoder();
const PDF = new Uint8Array([0x25, 0x50, 0x44, 0x46, 0x2d, 0x31, 0x2e, 0x37]);
const b64 = (b: Uint8Array) => btoa(String.fromCharCode(...b));
const concat = (...parts: Uint8Array[]) => {
  const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  let o = 0;
  for (const p of parts) { out.set(p, o); o += p.length; }
  return out;
};

describe('vault decryption (same envelope as the app SecurityService)', () => {
  it('opens PBENC2 (AES-256-GCM) with the escrow key and rejects a wrong key', async () => {
    const raw = crypto.getRandomValues(new Uint8Array(32));
    const nonce = crypto.getRandomValues(new Uint8Array(12));
    const key = await crypto.subtle.importKey('raw', raw, 'AES-GCM', false, ['encrypt']);
    const sealed = new Uint8Array(await crypto.subtle.encrypt({ name: 'AES-GCM', iv: nonce }, key, PDF));
    const file = concat(enc.encode('PBENC2'), nonce, sealed);
    expect(vaultFormat(file)).toBe('gcm');
    const plain = await decryptVault(file, b64(raw), []);
    expect(sniffMime(plain)).toBe('application/pdf');
    await expect(decryptVault(file, b64(crypto.getRandomValues(new Uint8Array(32))), [])).rejects.toThrow('wrong_key_or_tampered');
    await expect(decryptVault(file, null, [])).rejects.toThrow('no_escrow_key');
  });

  it('opens legacy PBENC1 (AES-CBC) with a historical uid-derived key', async () => {
    const seedKey = new Uint8Array(await crypto.subtle.digest('SHA-256', enc.encode('pb_vault_user-1')));
    const iv = crypto.getRandomValues(new Uint8Array(16));
    const key = await crypto.subtle.importKey('raw', seedKey, 'AES-CBC', false, ['encrypt']);
    const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]);
    const file = concat(enc.encode('PBENC1'), iv, new Uint8Array(await crypto.subtle.encrypt({ name: 'AES-CBC', iv }, key, jpeg)));
    expect(sniffMime(await decryptVault(file, null, ['user-1']))).toBe('image/jpeg');
    expect(legacySeedStrings(['a@b.c'])).toContain('pb_vault_a');
  });

  it('passes unencrypted legacy files through and decodes data-URL base64', async () => {
    expect(await decryptVault(PDF, null, [])).toBe(PDF);
    expect(base64ToBytes(`data:application/pdf;base64,${b64(PDF)}`)).toEqual(PDF);
  });
});

describe('Blaze guard', () => {
  it('estimates billed reads like Firestore (aggregation: 1 per 1000, min 1)', () => {
    expect(aggregationReads(0)).toBe(1);
    expect(aggregationReads(1000)).toBe(1);
    expect(aggregationReads(1001)).toBe(2);
    expect(queryReads(0)).toBe(1);
    expect(queryReads(25)).toBe(25);
  });

  it('serves cached values within the TTL and reloads after it or after invalidate()', async () => {
    let calls = 0;
    const load = async () => ++calls;
    expect(await cached('k', load, 1000, 0)).toBe(1);
    expect(await cached('k', load, 1000, 500)).toBe(1);
    expect(await cached('k', load, 1000, 1500)).toBe(2);
    invalidate('k');
    expect(await cached('k', load, 1000, 1600)).toBe(3);
  });
});

describe('CSV export', () => {
  it('quotes separators and neutralizes spreadsheet formulas', () => {
    const csv = toCsv([{ a: 'x,y', b: '=HYPERLINK("evil")' }, { a: 1, c: { n: 1 } }]);
    expect(csv.split('\r\n')[0]).toBe('a,b,c');
    expect(csv).toContain('"x,y"');
    expect(csv).toContain(`"'=HYPERLINK(""evil"")"`);
    expect(csv).toContain('"{""n"":1}"');
  });
});

describe('Remote Config diff', () => {
  const params: RcParam[] = [
    { key: 'free_max_trips', group: null, value: '2', valueType: 'NUMBER', description: '', conditions: [], bounds: { min: 1, max: 50 } },
    { key: 'flag', group: null, value: 'false', valueType: 'BOOLEAN', description: '', conditions: [], bounds: null },
  ];
  it('lists only real changes and validates them', () => {
    const changes = rcDiff(params, { free_max_trips: '2', flag: 'yes', brand_new: 'x' });
    expect(changes.map((c) => c.key)).toEqual(['flag', 'brand_new']);
    expect(changes[0].error).toBeTruthy();
    expect(changes[1].isNew).toBe(true);
    expect(rcValueError('NUMBER', '51', { min: 1, max: 50 })).toBeTruthy();
    expect(rcValueError('JSON', '{"a":1}', null)).toBeNull();
  });
});

describe('period comparison (nightly summary series)', () => {
  const now = Date.parse('2026-12-03T12:00:00Z');
  const daily = {
    '2026-11-30': { signups: 1, dau: 4 }, '2026-12-01': { signups: 2, dau: 10 }, '2026-12-02': { signups: 3 }, '2026-12-03': { signups: 5, dau: 20 },
  };

  it('puts each day next to the same day one period earlier', () => {
    expect(compareRows(daily, ['signups'], 2, now)).toEqual([
      { label: '2026-12-02', prevLabel: '2026-11-30', signups: 3, prev_signups: 1 },
      { label: '2026-12-03', prevLabel: '2026-12-01', signups: 5, prev_signups: 2 },
    ]);
  });

  it('sums flows with their real day series; averages stocks without inventing a line', () => {
    expect(periodCompare(daily, 'signups', 2, now)).toEqual({
      current: 8, previous: 3, average: false,
      series: [
        { label: '2026-12-02', prevLabel: '2026-11-30', value: 3, prev_value: 1 },
        { label: '2026-12-03', prevLabel: '2026-12-01', value: 5, prev_value: 2 },
      ],
    });
    // Stock snapshots (dau / wau / mau / pro) only feed the badge: no sparkline between rollup nights.
    expect(periodCompare(daily, 'dau', 2, now)).toEqual({ current: 20, previous: 7, average: true });
    expect(periodCompare(undefined, 'dau', 7, now).current).toBeNull();
  });

  it('computes the change only when there is a base', () => {
    expect(pctChange(5, 4)).toBe(0.25);
    expect(pctChange(0, 0)).toBe(0);
    expect(pctChange(3, 0)).toBeNull();
    expect(pctChange(null, 4)).toBeNull();
  });
});

describe('Turkish formatting and labels', () => {
  it('formats changes, durations and days the Turkish way', () => {
    expect(fmtDelta(0.25)).toBe('+%25,0');
    expect(fmtDelta(-0.124)).toBe('-%12,4');
    expect(fmtDuration(226)).toBe('3 dk 46 sn');
    expect(fmtDuration(42)).toBe('42 sn');
    expect(fmtDuration(3900)).toBe('1 sa 5 dk');
    expect(fmtDay('2026-12-02')).toBe('2 Ara 2026');
  });

  it('names PostHog events and screens in Turkish; unknown events still read as a title', () => {
    expect(eventLabel('Application Opened')).toEqual({ label: 'Uygulama Açıldı', group: 'Uygulama' });
    expect(eventLabel('Application Backgrounded').label).toBe('Arka Plana Alındı');
    expect(eventLabel('$screen').label).toBe('Ekran Görüntülendi');
    expect(eventLabel('preference_changed').label).toBe('Ayar Değiştirildi');
    expect(eventLabel('checklist_action').label).toBe('Bavul Öğesi Eklendi / İşaretlendi');
    expect(eventLabel('expense_logged')).toEqual({ label: 'Harcama Kaydedildi', group: 'Bütçe' });
    expect(eventLabel('document_uploaded').label).toBe('Kasa Belgesi Yüklendi');
    expect(eventLabel('trip_created').label).toBe('Seyahat Oluşturuldu');
    // A new app event before it gets a Turkish name: readable, no group colour, raw name kept by the caller.
    expect(eventLabel('brand_new_event')).toEqual({ label: 'Brand New Event', group: null });
    expect(humanize('vault_item_shared')).toBe('Vault Item Shared');
    expect(humanize('tripShareOpened')).toBe('Trip Share Opened');
    expect(humanize('$app-crash.native')).toBe('App Crash Native');
    expect(humanize('item_added')).toBe('Item Added'); // not "İtem"
    expect(humanize('___')).toBe('___');
    expect(eventLabel('admin_action').label).toBe('Yönetici İşlemi');
    expect(eventLabel('Admin Action').label).toBe('Yönetici İşlemi');
    expect(screenLabel('home')).toBe('Ana Sayfa');
    expect(screenLabel('vault')).toBe('Kasa (Belgeler)');
    expect(screenLabel('paywall')).toBe('Pro Satın Alma Ekranı');
    // Root-route records from app versions before named screens.
    expect(screenLabel('/')).toBe('Ana Kök Ekran (Eski Sürüm)');
    expect(screenLabel("root ('/')")).toBe('Ana Kök Ekran (Eski Sürüm)');
    expect(screenLabel('root')).toBe('Ana Kök Ekran (Eski Sürüm)');
    expect(screenLabel('TripScreen')).toBe('TripScreen');
    // Colour slots are fixed per group; 8 validated slots exist.
    expect(EVENT_GROUPS.length).toBeLessThanOrEqual(8);
  });
});

describe('maintenance: consent residue', () => {
  it('flags consent-gated fields only for users without analytics consent', () => {
    expect(isResidue({ liveCity: 'Izmir' })).toBe(true);
    expect(isResidue({ legalAnalyticsConsent: false, sessionCount: 3 })).toBe(true);
    expect(isResidue({ legalAnalyticsConsent: true, liveCity: 'Izmir' })).toBe(false);
    expect(isResidue({ legalAnalyticsConsent: false, sessionCount: 0 })).toBe(false);
  });
});

/** Every live count of the registry, `less` sub-counts included. */
function liveMetrics(): LiveMetric[] {
  const flat = (m: LiveMetric): LiveMetric[] => [m, ...(m.less ? flat(m.less) : [])];
  return featureRegistry.flatMap((f) => [
    ...(f.kpis ?? []).flatMap((k) => [k.value, ...(k.of ? [k.of] : [])]),
    ...(f.charts ?? []).flatMap((c) => ('buckets' in c.source ? c.source.buckets.map((b) => b.value) : [])),
  ]).filter((s): s is LiveMetric => 'live' in s).flatMap(flat);
}

describe('feature registry', () => {
  it('counts Pro live (no nightly summary) with index-free filters only', () => {
    const pro = featureRegistry.flatMap((f) => f.kpis ?? []).find((k) => k.id === 'pro')!;
    expect('live' in pro.value).toBe(true);
    const m = pro.value as LiveMetric;
    expect(m.anyOf?.map((c) => c[0])).toEqual(['adminGrantedPro', 'playSubscription.active']);
    // OR disjuncts and the subtracted count each touch one field: served by automatic single-field indexes.
    expect(m.where ?? []).toEqual([]);
    expect(new Set(m.less!.where!.map((c) => c[0])).size).toBe(1);
  });

  it('has unique ids and valid Remote Config keys', () => {
    const ids = featureRegistry.flatMap((f) => [f.id, ...(f.kpis ?? []).map((k) => `kpi:${k.id}`), ...(f.charts ?? []).map((c) => `chart:${c.id}`)]);
    expect(new Set(ids).size).toBe(ids.length);
    const keys = registryParams().map((p) => p.key);
    expect(new Set(keys).size).toBe(keys.length);
    for (const k of keys) expect(k).toMatch(/^[a-z][a-z0-9_]{0,99}$/);
  });

  it('only counts real collections (no typo can trigger a scan elsewhere)', () => {
    const allowed = new Set(['users', 'trips', 'expenses', 'checklist_items', 'itinerary_items', 'documents', 'settlements', 'friendships',
      'usernames', 'user_feedback', 'admin_audit_logs', 'deleted_accounts_archive', 'broadcast_announcements', 'mail']);
    for (const m of liveMetrics()) expect(allowed).toContain(m.live);
  });

  it('queries only fields the mobile app or the server writes (schema-contract.json)', () => {
    const fields = contract as unknown as Record<string, string[]>;
    const unknown: string[] = [];
    for (const m of liveMetrics()) {
      const known = [...(fields[m.live] ?? []), ...(fields[`${m.live}:server`] ?? [])];
      if (!fields[m.live]) continue; // collections written by functions / the panel itself
      for (const field of [...(m.where ?? []), ...(m.anyOf ?? [])].map((c) => c[0]).concat(m.sum ? [m.sum] : [], m.avg ? [m.avg] : [])) {
        if (!known.includes(field.split('.')[0])) unknown.push(`${m.live}.${field}`);
      }
    }
    expect(unknown).toEqual([]);
  });
});

describe('hosting security headers (firebase.json)', () => {
  it('apply to every panel path and sub-path, only Firebase reserved /__/* URLs excluded', () => {
    const site = (firebaseConfig.hosting as Array<{ target: string; headers: Array<{ source: string; headers: Array<{ key: string; value: string }> }> }>)
      .find((h) => h.target === 'packbuddy-admin')!;
    expect(site.headers.map((h) => h.source)).toEqual(['!/__/**']);
    const headers = Object.fromEntries(site.headers[0].headers.map((h) => [h.key, h.value]));
    expect(headers['Content-Security-Policy']).toContain("frame-ancestors 'none'");
    expect(headers['X-Frame-Options']).toBe('DENY');
    expect(headers['Cache-Control']).toBe('no-cache');
  });
});

describe('U4-A content editor (parseContent)', () => {
  it('accepts the examples and names the first problem', () => {
    for (const set of CONTENT_SETS) expect(parseContent(set.name, JSON.stringify(set.example)).error).toBeUndefined();
    expect(parseContent('airline_baggage', '{').error).toMatch(/Geçersiz JSON/);
    expect(parseContent('airline_baggage', '{"airlines":[]}').error).toMatch(/airlines/);
    expect(parseContent('airline_baggage', '{"airlines":[{"iataCode":"tk"},{"iataCode":"TK"}]}').error).toBe('TK iki kez var.');
    expect(parseContent('arrival_guide', '{"countries":{"tr":{"tip":"5%"}}}').error).toMatch(/"tr"/);
  });
});
