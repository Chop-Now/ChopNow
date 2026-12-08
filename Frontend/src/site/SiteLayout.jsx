import React from 'react';
import SiteHeader from './SiteHeader';
import SiteFooter from './SiteFooter';

/** Header, page, footer. Every public website page sits inside this. */
const SiteLayout = ({ children }) => (
  <div className="flex min-h-dvh flex-col bg-scaffold">
    <SiteHeader />
    <div className="page-in flex-1">{children}</div>
    <SiteFooter />
  </div>
);

export default SiteLayout;
