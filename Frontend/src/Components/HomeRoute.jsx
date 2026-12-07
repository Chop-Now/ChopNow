import React from 'react';
import { Navigate, useLocation } from 'react-router-dom';
import { useAppContext } from '../context/AppContext';
import { homeForRole, storedRole } from '../utils/appMode';

/**
 * "/" is the marketing landing page for visitors. Signed-in users go straight
 * to their app (like opening TikTok: you land in the feed, not on a sales page).
 * Admins are the exception: they need to see the public site as visitors do,
 * so they can reach "/" and use the header link to get back to /admin. So is
 * any link to a section of the page (see below).
 *
 * Never waits on the network. While the session is still being confirmed
 * (two calls to the backend, plus retries when Render is waking up, which can
 * take many seconds) it decides from the user remembered in localStorage:
 * non-admins are sent to their app straight away, everyone else sees the
 * page. If the remembered session turns out to be dead, the app's own pages
 * handle that (protected ones go to /login, /shop is public).
 */
const HomeRoute = ({ children }) => {
  const { isAuthenticated, isLoading, activeRole, user } = useAppContext();
  const { hash } = useLocation();

  const role = isLoading
    ? storedRole()
    : isAuthenticated
      ? activeRole || user?.activeRole || user?.role
      : null;

  // A link to a section ("/#faqs", e.g. Help & FAQ in the account menu) is a
  // deliberate visit to the website: show it, don't bounce to the app.
  if (role && role !== 'admin' && !hash) {
    return <Navigate to={homeForRole(role)} replace />;
  }

  return children;
};

export default HomeRoute;
