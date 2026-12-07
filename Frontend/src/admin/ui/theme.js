import { useEffect, useState } from 'react';

/**
 * Admin light / dark mode. The choice is the `dark` class on <html> and the
 * 'theme' key in localStorage (the same key the dashboard has always used), so
 * a saved choice survives the redesign. Charts read `isDark` to pick colours,
 * since SVG attributes can't use CSS variables.
 */
const isDarkNow = () => document.documentElement.classList.contains('dark');

export function applySavedTheme() {
  const saved = localStorage.getItem('theme');
  const dark =
    saved === 'dark' || (!saved && window.matchMedia?.('(prefers-color-scheme: dark)').matches);
  document.documentElement.classList.toggle('dark', !!dark);
}

export function useAdminTheme() {
  const [isDark, setIsDark] = useState(isDarkNow);
  useEffect(() => {
    const mo = new MutationObserver(() => setIsDark(isDarkNow()));
    mo.observe(document.documentElement, { attributes: true, attributeFilter: ['class'] });
    return () => mo.disconnect();
  }, []);
  const toggle = () => {
    const next = !isDarkNow();
    document.documentElement.classList.toggle('dark', next);
    localStorage.setItem('theme', next ? 'dark' : 'light');
  };
  return { isDark, toggle };
}

/** Chart colours, checked for contrast on both grounds. */
export const chartColors = (isDark) =>
  isDark
    ? {
        current: '#B9E07A',
        previous: '#6E9C84',
        grid: 'rgba(255,255,255,0.08)',
        axis: '#9aa8a1',
        cursor: '#5c6b64',
        tooltipBg: '#131c19',
      }
    : {
        current: '#0F3D2E',
        previous: '#7FB79B',
        grid: '#ececec',
        axis: '#6b6b6b',
        cursor: '#9a9a9a',
        tooltipBg: '#ffffff',
      };
