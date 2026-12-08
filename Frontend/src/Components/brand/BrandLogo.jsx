import React from 'react';
import logoDark from '../../assets/site/logo-dark.svg';
import logoLight from '../../assets/site/logo-light.svg';

/**
 * The one ChopNow logo used across the web app.
 * `onDark`: yellow mark + yellow wordmark (for Moringa surfaces).
 * Otherwise: Moringa mark + Moringa wordmark (for scaffold, white and Fufu surfaces).
 */
const BrandLogo = ({ onDark = false, height = 30, className = '' }) => (
  <img
    src={onDark ? logoDark : logoLight}
    alt="ChopNow"
    width={Math.round(height * 4.55)}
    height={height}
    className={`w-auto ${className}`}
    style={{ height }}
  />
);

export default BrandLogo;
