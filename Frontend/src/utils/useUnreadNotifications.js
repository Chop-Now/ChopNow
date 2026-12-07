import { useEffect, useState } from 'react';
import { useLocation } from 'react-router-dom';
import notificationService, { NOTIFICATIONS_CHANGED } from '../services/notificationService';

const POLL_MS = 60 * 1000;

/**
 * How many unread notifications the signed-in user has (0 when signed out).
 * The server does not push new notifications, so this re-checks on navigation, when the
 * tab comes back into view, once a minute while it is visible, and right after the user
 * reads or deletes one.
 */
export default function useUnreadNotifications(enabled) {
  const [count, setCount] = useState(0);
  const { pathname } = useLocation();

  useEffect(() => {
    if (!enabled) return undefined;
    let cancelled = false;
    const refresh = () => {
      if (document.visibilityState === 'hidden') return;
      notificationService
        .getUnreadCount()
        .then((data) => !cancelled && setCount(Number(data?.count) || 0))
        .catch(() => {}); // keep the last known state; never block the header
    };
    refresh();
    const timer = setInterval(refresh, POLL_MS);
    window.addEventListener(NOTIFICATIONS_CHANGED, refresh);
    document.addEventListener('visibilitychange', refresh);
    return () => {
      cancelled = true;
      clearInterval(timer);
      window.removeEventListener(NOTIFICATIONS_CHANGED, refresh);
      document.removeEventListener('visibilitychange', refresh);
    };
  }, [enabled, pathname]);

  // Signed out: nothing is unread (a stale count from the last session is ignored)
  return enabled ? count : 0;
}
