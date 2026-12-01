import { Query, QueryDocumentSnapshot } from 'firebase/firestore';
import { useState } from 'react';
import { Page, pageOf, useAsync } from './reads';

/**
 * Cursor pagination over [q] (25 per page). [key] identifies the query; changing it starts over.
 * Previous pages re-use the stored cursors, so going back costs one page read.
 */
export function usePager<T>(q: Query<T> | null, key: string) {
  const [state, setState] = useState<{ key: string; cursors: Array<QueryDocumentSnapshot<T> | undefined> }>({ key, cursors: [undefined] });
  const cursors = state.key === key ? state.cursors : [undefined];
  if (state.key !== key) setState({ key, cursors });
  const page = cursors.length - 1;
  const res = useAsync<Page<T> | null>(() => (q ? pageOf(q, cursors[page]) : Promise.resolve(null)), [key, page]);
  return {
    ...res,
    docs: res.data?.docs ?? [],
    page,
    hasMore: res.data?.hasMore ?? false,
    next: () => res.data?.last && setState({ key, cursors: [...cursors, res.data.last] }),
    prev: () => page > 0 && setState({ key, cursors: cursors.slice(0, -1) }),
  };
}
