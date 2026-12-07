import { useEffect } from 'react';
import { useLocation } from 'react-router-dom';
import { presence, track } from '../services/visitTracker';

/** Sends a page view (and live presence) for every route change. Renders nothing. */
const VisitTracker = () => {
  const { pathname } = useLocation();
  useEffect(() => {
    track('pageview', pathname);
    if (pathname === '/checkout') track('checkout', pathname);
    presence(pathname);
  }, [pathname]);
  return null;
};

export default VisitTracker;
