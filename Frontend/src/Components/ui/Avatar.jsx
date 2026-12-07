import React, { useState } from 'react';

/**
 * A person's profile photo, or the first letter of their name when there is no photo or it
 * fails to load (never a broken image).
 *
 * Google sign-in photos (lh3.googleusercontent.com) are often refused when the request
 * carries our site as the referrer, hence referrerPolicy="no-referrer".
 */
const Avatar = ({ src, name, className = 'w-11 h-11', textClassName = 'text-lg', alt = '' }) => {
  const [failedSrc, setFailedSrc] = useState(null);
  const initial = (String(name || '').trim()[0] || '?').toUpperCase();

  if (src && failedSrc !== src) {
    return (
      <img
        src={src}
        alt={alt}
        referrerPolicy="no-referrer"
        decoding="async"
        onError={() => setFailedSrc(src)}
        className={`${className} object-cover shrink-0`}
      />
    );
  }

  return (
    <span
      role={alt ? 'img' : undefined}
      aria-label={alt || undefined}
      aria-hidden={alt ? undefined : 'true'}
      className={`${className} ${textClassName} shrink-0 flex items-center justify-center bg-yellow text-moringa font-bold leading-none select-none`}
    >
      {initial}
    </span>
  );
};

export default Avatar;
