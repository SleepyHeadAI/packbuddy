import { DocumentData, FieldPath, Query, QueryDocumentSnapshot, Timestamp } from 'firebase-admin/firestore';
import * as logger from 'firebase-functions/logger';
import { db } from '../core/app';

/**
 * U6-A delta rollup for the large content collections (trips, expenses, itinerary_items,
 * documents). Each keeps a compact projection of only the fields the admin stats read, sharded
 * over `admin_stats_index/{collection}-{n}` (a map docId -> row). A night then reads just the
 * documents whose `server_updated_at` passed the collection's `lastRollupAt`, the shards (about
 * one read per TARGET_ROWS documents) and a `count()` (one read per 1000 documents), instead of
 * every document.
 *
 * A delta query cannot see hard deletes: when the projection holds a different number of rows
 * than `count()` reports, the collection is rebuilt in full. A manual `adminRunStatsRollup`, a
 * missing projection, an over-full shard and a projection older than FULL_EVERY_MS rebuild too.
 * The collection is server-only in firestore.rules.
 */
export type Row = (string | number)[];
export type Mode = 'full' | 'delta';

const PAGE = 1000;
const TARGET_ROWS = 4000; // rows per shard after a rebuild (~0.5 MB for trips)
const MAX_ROWS = 6000; // a shard past this re-shards (a Firestore document caps at 1 MiB)
const OVERLAP_MS = 10 * 60_000; // re-read writes committed around the previous run
export const FULL_EVERY_MS = 7 * 86_400_000;
export const INDEX = 'admin_stats_index';

interface State { shards: number; lastRollupAt: number; lastFullAt: number; size: number }

export interface Projection<R extends Row> {
  /** Field paths to read; `toRow` sees only these. */
  fields: string[];
  toRow: (d: DocumentData) => R;
  /** Applied to every stored row on a delta night (e.g. drop data a withdrawn consent covers). */
  scrub?: (row: R) => R;
}

/** Stable shard of a document id (32-bit FNV-1a). */
export function shardOf(id: string, shards: number): number {
  let h = 0x811c9dc5;
  for (let i = 0; i < id.length; i++) {
    h ^= id.charCodeAt(i);
    h = Math.imul(h, 0x01000193);
  }
  return (h >>> 0) % shards;
}

/** Reads [query] in pages of PAGE; returns the reads billed (an empty page still costs one). */
export async function paged(query: Query, each: (d: DocumentData, id: string) => void): Promise<number> {
  let reads = 0;
  let last: QueryDocumentSnapshot | undefined;
  const base = query.limit(PAGE);
  for (;;) {
    const page = await (last ? base.startAfter(last) : base).get();
    reads += Math.max(1, page.size);
    page.docs.forEach((d) => each(d.data(), d.id));
    if (page.size < PAGE) return reads;
    last = page.docs[page.docs.length - 1];
  }
}

const shardRef = (collection: string, n: number) => db().collection(INDEX).doc(`${collection}-${n}`);

/** Every row of [collection], refreshed by a delta read when possible, else by a full scan. */
export async function projectRows<R extends Row>(
  collection: string,
  spec: Projection<R>,
  full: boolean,
): Promise<{ rows: R[]; reads: number; mode: Mode }> {
  const startedAt = Date.now();
  const stateRef = db().collection(INDEX).doc(collection);
  const state = (await stateRef.get()).data() as State | undefined;
  if (!full && state && startedAt - state.lastFullAt < FULL_EVERY_MS) {
    const delta = await readDelta(collection, spec, state, startedAt);
    if (delta) return { ...delta, reads: delta.reads + 1, mode: 'delta' };
  }
  const rebuilt = await rebuild(collection, spec, state, startedAt);
  return { ...rebuilt, reads: rebuilt.reads + 1, mode: 'full' };
}

async function readDelta<R extends Row>(collection: string, spec: Projection<R>, state: State, startedAt: number) {
  const col = db().collection(collection);
  const [counted, snaps] = await Promise.all([
    col.count().get(),
    db().getAll(...Array.from({ length: state.shards }, (_, n) => shardRef(collection, n))),
  ]);
  const total = counted.data().count;
  let reads = Math.max(1, Math.ceil(total / 1000)) + state.shards;
  const shards = snaps.map((s) => ({ ...((s.get('rows') ?? {}) as Record<string, R>) }));
  const dirty = new Set<number>();
  if (spec.scrub) {
    shards.forEach((rows, n) => {
      for (const [id, row] of Object.entries(rows)) {
        const clean = spec.scrub!(row);
        if (JSON.stringify(clean) !== JSON.stringify(row)) {
          rows[id] = clean;
          dirty.add(n);
        }
      }
    });
  }
  const since = Timestamp.fromMillis(state.lastRollupAt - OVERLAP_MS);
  reads += await paged(col.where('server_updated_at', '>', since).orderBy('server_updated_at').select(...spec.fields), (d, id) => {
    const n = shardOf(id, state.shards);
    shards[n][id] = spec.toRow(d);
    dirty.add(n);
  });
  const sizes = shards.map((rows) => Object.keys(rows).length);
  const size = sizes.reduce((s, v) => s + v, 0);
  if (size !== total || sizes.some((v) => v > MAX_ROWS)) {
    logger.info('stats index: full rebuild', { collection, size, total });
    return null;
  }
  await Promise.all([...dirty].map((n) => shardRef(collection, n).set({ rows: shards[n] })));
  await db().collection(INDEX).doc(collection).set({ ...state, lastRollupAt: startedAt, size });
  return { rows: shards.flatMap((rows) => Object.values(rows)), reads };
}

async function rebuild<R extends Row>(collection: string, spec: Projection<R>, state: State | undefined, startedAt: number) {
  const all: [string, R][] = [];
  const reads = await paged(db().collection(collection).select(...spec.fields).orderBy(FieldPath.documentId()), (d, id) => {
    all.push([id, spec.toRow(d)]);
  });
  const count = Math.max(1, Math.ceil(all.length / TARGET_ROWS));
  const shards: Record<string, R>[] = Array.from({ length: count }, () => ({}));
  for (const [id, row] of all) shards[shardOf(id, count)][id] = row;
  await Promise.all(shards.map((rows, n) => shardRef(collection, n).set({ rows })));
  // Shards of a larger earlier layout would otherwise linger.
  await Promise.all(Array.from({ length: Math.max(0, (state?.shards ?? 0) - count) }, (_, i) => shardRef(collection, count + i).delete()));
  const next: State = { shards: count, lastRollupAt: startedAt, lastFullAt: startedAt, size: all.length };
  await db().collection(INDEX).doc(collection).set(next);
  return { rows: all.map(([, row]) => row), reads };
}
