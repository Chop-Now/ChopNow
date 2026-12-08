import { useCallback, useEffect, useState } from 'react';
import { io } from 'socket.io-client';
import api, { BACKEND_ORIGIN, getAccessToken } from '../../services/api';

/**
 * GET an admin endpoint. Keeps the previous data while refetching so charts
 * don't flash; `loading` is true until the current request answers.
 */
export function useAdminFetch(path) {
  const [state, setState] = useState({ data: null, error: null, key: null });
  const [nonce, setNonce] = useState(0);
  const key = path ? `${path}#${nonce}` : null;
  useEffect(() => {
    if (!path) return undefined;
    const ctrl = new AbortController();
    api
      .get(path, { signal: ctrl.signal })
      .then((res) => setState({ data: res.data, error: null, key }))
      .catch((err) => {
        if (ctrl.signal.aborted) return;
        const message = err?.response?.data?.message || err?.message || 'Request failed';
        setState((s) => ({ ...s, error: { message }, key }));
      });
    return () => ctrl.abort();
  }, [path, key]);
  const reload = useCallback(() => setNonce((n) => n + 1), []);
  return { data: state.data, error: state.error, loading: state.key !== key, reload };
}

export const rangeToQuery = (r) =>
  r.from && r.to ? `from=${r.from}&to=${r.to}` : `days=${r.days}`;

/** Who is on the website right now, pushed over Socket.IO (website admin only). */
export function useLiveVisitors() {
  const [live, setLive] = useState(null);
  useEffect(() => {
    const origin = BACKEND_ORIGIN ? BACKEND_ORIGIN.replace('/api/v1', '') : window.location.origin;
    const socket = io(`${origin}/admin-live`, {
      // Read on every (re)connect, so a refreshed access token is used.
      auth: (cb) => cb({ token: getAccessToken() }),
      transports: ['websocket', 'polling'],
    });
    socket.on('live', setLive);
    return () => socket.close();
  }, []);
  return live;
}
