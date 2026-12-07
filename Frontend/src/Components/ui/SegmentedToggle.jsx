import React from 'react';
import { motion } from 'motion/react';

/**
 * Pill toggle whose Moringa highlight slides to the chosen option on a spring
 * (motion's shared layoutId), so it looks pulled across rather than jumping.
 * Each instance on a page needs its own `layoutId`, or the pills would fly
 * between toggles.
 */
const sizes = {
  md: {
    wrap: 'rounded-xl p-1.5',
    pill: 'rounded-lg',
    btn: 'px-3 py-2.5 text-sm sm:px-6 sm:text-base',
  },
  sm: { wrap: 'rounded-lg p-1', pill: 'rounded-md', btn: 'px-3 py-1.5 text-xs sm:px-4 sm:text-sm' },
};

const SegmentedToggle = ({ options, value, onChange, layoutId, label, size = 'md' }) => {
  const s = sizes[size];
  return (
    <div
      // One row always; when the options don't fit (a phone) it scrolls sideways.
      className={`glass inline-flex max-w-full gap-1 overflow-x-auto ${s.wrap}`}
      role="group"
      aria-label={label}
    >
      {options.map(({ key, label: text }) => (
        <button
          key={key}
          type="button"
          onClick={() => onChange(key)}
          aria-pressed={value === key}
          className={`relative shrink-0 cursor-pointer whitespace-nowrap font-semibold transition-colors duration-300 ${s.pill} ${s.btn} ${
            value === key ? 'text-fufu' : 'text-moringa-muted hover:text-moringa'
          }`}
        >
          {value === key && (
            <motion.span
              layoutId={layoutId}
              aria-hidden="true"
              className={`absolute inset-0 bg-moringa ${s.pill}`}
              transition={{ type: 'spring', stiffness: 380, damping: 28, mass: 0.9 }}
            />
          )}
          <span className="relative">{text}</span>
        </button>
      ))}
    </div>
  );
};

export default SegmentedToggle;
