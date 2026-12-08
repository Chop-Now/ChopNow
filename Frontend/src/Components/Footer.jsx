import React from 'react';
import { useIsAppMode } from '../utils/appMode';
import { useAppContext } from '../context/AppContext';
import SiteFooter from '../site/SiteFooter';

/**
 * The website footer, for pages that sit inside the app (Shop, Cart, Orders...). Signed-in users are in the
 * app, so they do not see the marketing footer; admins are the exception: they browse the public site as
 * visitors see it (see HomeRoute).
 */
const Footer = () => {
  const isApp = useIsAppMode();
  const { activeRole, user } = useAppContext();
  const isAdmin = (activeRole || user?.activeRole || user?.role) === 'admin';
  if (isApp && !isAdmin) return null;
  return <SiteFooter />;
};

export default Footer;
