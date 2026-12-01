import { useSyncExternalStore } from 'react';

/** Hash routing (`#/users/<uid>`): static hosting needs no rewrites for deep links. */
const subscribe = (cb: () => void) => {
  window.addEventListener('hashchange', cb);
  return () => window.removeEventListener('hashchange', cb);
};
const current = () => decodeURI(window.location.hash.replace(/^#/, '')) || '/';

export const useRoute = () => useSyncExternalStore(subscribe, current);

export const navigate = (path: string) => {
  window.location.hash = path;
};
