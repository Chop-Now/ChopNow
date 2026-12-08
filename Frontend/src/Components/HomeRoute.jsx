import React from 'react';
import { Navigate, useLocation } from 'react-router-dom';
import { useAppContext } from '../context/AppContext';
import LoadingSpinner from './ui/LoadingSpinner';
import { hasStoredUser, homeForRole } from '../utils/appMode';

// Links into a section of the landing page ("Help & FAQ", "How impact is calculated") must
// open that section, also for someone signed in.
const SECTION_HASHES = ['#how-it-works', '#impact', '#about', '#faq'];

/**
 * "/" is the marketing landing page for visitors. Signed-in users go straight
 * to their app (like opening TikTok: you land in the feed, not on a sales page).
 * Admins are the exception: they need to see the public site as visitors do,
 * so they can reach "/" and use the header link to get back to /admin.
 */
const HomeRoute = ({ children }) => {
  const { isAuthenticated, isLoading, activeRole, user } = useAppContext();
  const { hash } = useLocation();

  const role = activeRole || user?.activeRole || user?.role;

  if (isAuthenticated && role !== 'admin' && !SECTION_HASHES.includes(hash)) {
    return <Navigate to={homeForRole(role)} replace />;
  }

  // Probably signed in, still confirming: wait rather than flash the landing page.
  if (isLoading && hasStoredUser()) {
    return (
      <div className="flex min-h-dvh items-center justify-center">
        <LoadingSpinner />
      </div>
    );
  }

  return children;
};

export default HomeRoute;
