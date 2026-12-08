import React, { useEffect, useRef, useState } from 'react';

/* Small, dependency-free motion helpers for the public website. The look lives in `index.css`
   (the `.reveal*` / `.rise` / `.marquee*` rules, all switched off under prefers-reduced-motion);
   these hooks only say WHEN something has come into view. Nothing here touches layout: elements
   fade and slide with transform + opacity, so there is no layout shift and no scroll jank. */

const canObserve = typeof window !== 'undefined' && 'IntersectionObserver' in window;
const join = (...parts) => parts.filter(Boolean).join(' ');

/**
 * Becomes true (once) when the element nears the viewport. An element that is already ABOVE the
 * viewport (the visitor jumped to "#faq", say) also counts as seen, otherwise it would stay hidden
 * when they scroll back up. Without IntersectionObserver everything is simply shown.
 */
export const useInView = ({ rootMargin = '0px 0px -8% 0px' } = {}) => {
  const ref = useRef(null);
  const [seen, setSeen] = useState(!canObserve);

  useEffect(() => {
    if (seen) return undefined;
    const node = ref.current;
    if (!node) return undefined;
    const io = new IntersectionObserver(
      ([entry]) => {
        if (entry.isIntersecting || entry.boundingClientRect.top < 0) {
          setSeen(true);
          io.disconnect();
        }
      },
      { rootMargin, threshold: 0 }
    );
    io.observe(node);
    return () => io.disconnect();
  }, [seen, rootMargin]);

  return [ref, seen];
};

/** True while the element is on screen (and false again when it leaves). Used to pause loops. */
export const useOnScreen = () => {
  const ref = useRef(null);
  const [on, setOn] = useState(true);

  useEffect(() => {
    const node = ref.current;
    if (!node || !canObserve) return undefined;
    const io = new IntersectionObserver(([entry]) => setOn(entry.isIntersecting), {
      rootMargin: '80px 0px',
    });
    io.observe(node);
    return () => io.disconnect();
  }, []);

  return [ref, on];
};

/**
 * Fades and slides its content in the first time it scrolls into view.
 * `variant`: "up" (default), "scale" (grows a little as it rises) or "fade".
 * `delay` is in milliseconds, for staggering siblings.
 */
export const Reveal = ({
  as: Tag = 'div',
  variant = 'up',
  delay = 0,
  className,
  style,
  children,
  ...rest
}) => {
  const [ref, seen] = useInView();
  return (
    <Tag
      ref={ref}
      data-reveal={variant}
      data-in={seen ? 'true' : undefined}
      style={delay ? { ...style, '--reveal-delay': `${delay}ms` } : style}
      className={join('reveal', className)}
      {...rest}
    >
      {children}
    </Tag>
  );
};

/**
 * A group whose `.reveal-child` descendants pop in one after another (set `--i` on each child, or
 * use `revealIndex(i)`) once the group scrolls into view.
 */
export const RevealGroup = ({ as: Tag = 'div', className, children, ...rest }) => {
  const [ref, seen] = useInView();
  return (
    <Tag
      ref={ref}
      data-in={seen ? 'true' : undefined}
      className={join('reveal-group', className)}
      {...rest}
    >
      {children}
    </Tag>
  );
};

export const revealIndex = (i) => ({ '--i': i });
