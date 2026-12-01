import {
  AggregateField,
  average,
  count,
  DocumentReference,
  DocumentSnapshot,
  getAggregateFromServer,
  getCountFromServer,
  getDoc,
  getDocs,
  limit,
  Query,
  query,
  QueryDocumentSnapshot,
  startAfter,
  sum,
} from 'firebase/firestore';
import { useEffect, useState, useSyncExternalStore } from 'react';

/**
 * Blaze cost guard — the only module that reads Firestore (ESLint enforces it):
 *  - lists are `limit(PAGE_SIZE)` pages with a cursor, never a whole collection;
 *  - numbers are server-side count()/sum()/average() aggregations;
 *  - no live listeners; results are cached per session with a TTL until "Yenile";
 *  - every read is added to the session read counter shown in the top bar.
 */
export const PAGE_SIZE = 25;
export const DEFAULT_TTL_MS = 10 * 60_000;

/** Firestore billing: a query costs its documents (min 1); an aggregation 1 read per 1000 index entries (min 1). */
export const queryReads = (docs: number) => Math.max(1, docs);
export const aggregationReads = (matched: number) => Math.max(1, Math.ceil(matched / 1000));

// ---- tiny external stores (read counter, data version) --------------------------------------
function store(initial: number) {
  let value = initial;
  const listeners = new Set<() => void>();
  return {
    get: () => value,
    set(next: number) {
      value = next;
      listeners.forEach((l) => l());
    },
    subscribe(l: () => void) {
      listeners.add(l);
      return () => listeners.delete(l);
    },
  };
}

const readCount = store(0);
const dataVersion = store(0);

export const addReads = (n: number) => readCount.set(readCount.get() + n);
export const useReadCount = () => useSyncExternalStore(readCount.subscribe, readCount.get);
export const useDataVersion = () => useSyncExternalStore(dataVersion.subscribe, dataVersion.get);

// ---- session TTL cache ----------------------------------------------------------------------
const cache = new Map<string, { at: number; value: Promise<unknown> }>();

export function cached<T>(key: string, load: () => Promise<T>, ttlMs = DEFAULT_TTL_MS, now = Date.now()): Promise<T> {
  const hit = cache.get(key);
  if (hit && now - hit.at < ttlMs) return hit.value as Promise<T>;
  const value = load();
  cache.set(key, { at: now, value });
  value.catch(() => cache.delete(key)); // failures are retried on the next call
  return value;
}

export function invalidate(prefix = ''): void {
  for (const k of [...cache.keys()]) if (k.startsWith(prefix)) cache.delete(k);
}

/** "Yenile": drop the cache and re-run every mounted loader. */
export function refreshAll(): void {
  invalidate();
  dataVersion.set(dataVersion.get() + 1);
}

// ---- Firestore wrappers ---------------------------------------------------------------------
export async function countOf(q: Query): Promise<number> {
  const n = (await getCountFromServer(q)).data().count;
  addReads(aggregationReads(n));
  return n;
}

export async function aggregateOf(q: Query, op: 'sum' | 'avg', field: string): Promise<{ count: number; value: number }> {
  const spec: { n: AggregateField<number>; v: AggregateField<number | null> } = {
    n: count(),
    v: op === 'sum' ? sum(field) : average(field),
  };
  const data = (await getAggregateFromServer(q, spec)).data();
  addReads(aggregationReads(data.n));
  return { count: data.n, value: data.v ?? 0 };
}

export interface Page<T> {
  docs: QueryDocumentSnapshot<T>[];
  last?: QueryDocumentSnapshot<T>;
  hasMore: boolean;
}

export async function pageOf<T>(q: Query<T>, after?: QueryDocumentSnapshot<T>, size = PAGE_SIZE): Promise<Page<T>> {
  const n = Math.min(size, PAGE_SIZE);
  const snap = await getDocs(after ? query(q, startAfter(after), limit(n)) : query(q, limit(n)));
  addReads(queryReads(snap.size));
  return { docs: snap.docs, last: snap.docs[snap.docs.length - 1], hasMore: snap.size === n };
}

export async function getOne<T>(ref: DocumentReference<T>): Promise<DocumentSnapshot<T>> {
  const snap = await getDoc(ref);
  addReads(1);
  return snap;
}

// ---- React loader -----------------------------------------------------------------------------
export interface AsyncState<T> {
  data?: T;
  error?: unknown;
  loading: boolean;
}

/**
 * Runs [load] on mount, when [deps] (strings / numbers) change and after "Yenile". The previous
 * data stays visible while the next load runs.
 */
export function useAsync<T>(load: () => Promise<T>, deps: unknown[]): AsyncState<T> & { reload: () => void } {
  const version = useDataVersion();
  const [nonce, setNonce] = useState(0);
  const key = JSON.stringify([version, nonce, ...deps]);
  const [state, setState] = useState<{ key?: string; data?: T; error?: unknown }>({});
  useEffect(() => {
    let alive = true;
    load().then(
      (data) => alive && setState({ key, data }),
      (error) => alive && setState({ key, error }),
    );
    return () => {
      alive = false;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [key]);
  return {
    data: state.data,
    error: state.key === key ? state.error : undefined,
    loading: state.key !== key,
    reload: () => setNonce((n) => n + 1),
  };
}
