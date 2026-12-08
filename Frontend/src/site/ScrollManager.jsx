import { useEffect } from 'react';
import { useLocation, useNavigationType } from 'react-router-dom';

/**
 * Puts the page where the visitor expects it after a link is followed:
 *  - a link to "/#faq" (or any #section) scrolls to that section once it has rendered;
 *  - any other link starts the new page at the top, instead of at the scroll position of the page
 *    the visitor just left;
 *  - the browser's Back and Forward buttons are left to the browser, which remembers where you were.
 * Only the path and the #section matter: changing a filter or a search in the address does not scroll.
 */
const ScrollManager = () => {
  const { pathname, hash } = useLocation();
  const navigationType = useNavigationType();

  useEffect(() => {
    if (navigationType === 'POP' && !hash) return undefined;

    if (!hash) {
      window.scrollTo({ top: 0, left: 0, behavior: 'auto' });
      return undefined;
    }

    // The page may still be loading (the routes load on demand), so look for the section for a moment.
    const id = decodeURIComponent(hash.slice(1));
    let tries = 0;
    let timer;
    let observer;
    let stopSettling;
    const find = () => {
      const el = document.getElementById(id);
      if (el) {
        el.scrollIntoView({ block: 'start', behavior: 'auto' });
        // Images and fonts above the section load after the first scroll and push it down the
        // page. Keep it in place for a moment, until the page stops growing or the visitor scrolls.
        if (typeof ResizeObserver === 'undefined') return;
        const keepInPlace = () => el.scrollIntoView({ block: 'start', behavior: 'auto' });
        observer = new ResizeObserver(keepInPlace);
        observer.observe(document.body);
        const stop = () => {
          observer?.disconnect();
          window.clearTimeout(stopSettling);
          ['wheel', 'touchstart', 'keydown', 'mousedown'].forEach((type) =>
            window.removeEventListener(type, stop)
          );
        };
        ['wheel', 'touchstart', 'keydown', 'mousedown'].forEach((type) =>
          window.addEventListener(type, stop, { passive: true })
        );
        stopSettling = window.setTimeout(stop, 2500);
        cleanup = stop;
        return;
      }
      tries += 1;
      if (tries < 30) timer = window.setTimeout(find, 100);
    };
    let cleanup = () => {};
    find();
    return () => {
      window.clearTimeout(timer);
      cleanup();
    };
  }, [pathname, hash, navigationType]);

  return null;
};

export default ScrollManager;
