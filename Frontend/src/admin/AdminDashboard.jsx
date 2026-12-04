import React, { Suspense, useState, useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import useMediaQuery, { DASHBOARD_DRAWER_QUERY } from '../utils/useMediaQuery';
import Sidebar from './components/layout/Sidebar';
import Header from './components/layout/Header';
import StackedTables from './components/layout/StackedTables';
import {
  AdminReviews,
  AllListings,
  AllOrders,
  AllUsers,
  AllVendors,
  CompletedOrders,
  CustomerComplaints,
  DashboardNotifications,
  Deliveries,
  Impact,
  Insights,
  NewListing,
  Overview,
  Payouts,
  PendingOrders,
  RefundRequests,
  Reports,
  Riders,
  RolesPermissions,
  Settings,
  UserActivity,
  VendorApproval,
} from './lazyPages';
import Content from './components/Content/Content';
import { AdminModeProvider } from './context/AdminModeContext';
import { useAppContext } from '../context/AppContext';
import { usePlatformSettings } from '../context/PlatformSettingsContext';
import { userService } from '../services';
// Riders pages

const PageFallback = () => (
  <div
    className="flex min-h-[40dvh] items-center justify-center"
    role="status"
    aria-label="Loading"
  >
    <div className="h-8 w-8 animate-spin rounded-full border-4 border-slate-300 border-t-slate-600" />
  </div>
);

const AdminDashboard = () => {
  const navigate = useNavigate();
  const { user, isAuthenticated, isLoading, switchRole, logout } = useAppContext();
  const { settings } = usePlatformSettings();
  const [authChecked, setAuthChecked] = useState(false);
  const [isAdminRole, setIsAdminRole] = useState(false);
  const [accessDenied, setAccessDenied] = useState(false);

  const [sideBarCollapsed, setSideBarCollapsed] = useState(false);
  const isMobile = useMediaQuery(DASHBOARD_DRAWER_QUERY);
  const [mobileNavOpen, setMobileNavOpen] = useState(false);
  const [currentPage, setCurrentPage] = useState('dashboard');
  const [settingsTab, setSettingsTab] = useState('profile');

  // Check authentication - ADMIN ONLY
  useEffect(() => {
    const checkAccess = async () => {
      // Skip if already checked or still loading
      if (isLoading || authChecked) return;

      // Check if user is logged in
      if (!isAuthenticated || !user) {
        navigate('/admin/login');
        return;
      }

      // Check if user has admin role (either as activeRole or in roles array)
      const currentRole = user.activeRole || user.role;
      const userRoles = user.roles || [user.role];
      const hasAdminRole = userRoles.includes('admin') || currentRole === 'admin';

      if (!hasAdminRole) {
        // If maintenance mode is on, don't redirect - show access denied instead
        // This prevents the loop where redirect leads to maintenance screen
        if (settings.maintenanceMode) {
          setAccessDenied(true);
          setAuthChecked(true);
          return;
        }
        // Non-admins go to their appropriate page (only when not in maintenance mode)
        if (currentRole === 'business_owner' || userRoles.includes('business_owner')) {
          navigate('/dashboard'); // Vendor dashboard
        } else {
          navigate('/shop');
        }
        return;
      }

      // If user has admin role but it's not currently active, switch to admin
      if (currentRole !== 'admin' && userRoles.includes('admin')) {
        try {
          const result = await switchRole('admin');
          // Verify the switch was successful
          if (result?.activeRole === 'admin') {
            setIsAdminRole(true);
          } else {
            throw new Error('Role switch did not return admin role');
          }
        } catch (error) {
          console.error('Failed to switch to admin role:', error);
          // Try direct API call as fallback
          try {
            const result = await userService.switchRole('admin');
            if (result?.activeRole === 'admin') {
              // Update localStorage with the result
              const storedUser = JSON.parse(localStorage.getItem('user') || '{}');
              storedUser.activeRole = 'admin';
              storedUser.role = 'admin';
              if (result.user) {
                Object.assign(storedUser, result.user);
              }
              localStorage.setItem('user', JSON.stringify(storedUser));
              setIsAdminRole(true);
            } else {
              throw new Error('Fallback role switch failed', { cause: error });
            }
          } catch (fallbackError) {
            console.error('Fallback role switch failed:', fallbackError);
            navigate('/admin/login');
            return;
          }
        }
      } else if (currentRole === 'admin') {
        setIsAdminRole(true);
      }

      setAuthChecked(true);
    };

    checkAccess();
  }, [isAuthenticated, isLoading, user, navigate, switchRole]);

  // Show access denied message if user doesn't have admin role
  if (accessDenied) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-slate-50 dark:bg-slate-900">
        <div className="text-center max-w-md p-8">
          <div className="w-16 h-16 bg-red-100 dark:bg-red-900/30 rounded-full flex items-center justify-center mx-auto mb-4">
            <svg
              className="w-8 h-8 text-red-600 dark:text-red-400"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                strokeLinecap="round"
                strokeLinejoin="round"
                strokeWidth={2}
                d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
              />
            </svg>
          </div>
          <h2 className="text-xl font-bold text-slate-800 dark:text-slate-100 mb-2">
            Access Denied
          </h2>
          <p className="text-slate-600 dark:text-slate-400 mb-4">
            You don't have admin privileges to access this page.
            {settings.maintenanceMode && ' The platform is currently in maintenance mode.'}
          </p>
          <button
            onClick={() => logout()}
            className="px-4 py-2 bg-moringa hover:bg-moringa-dark text-white rounded-lg transition-colors"
          >
            Login with Admin Account
          </button>
        </div>
      </div>
    );
  }

  // Show loading while checking auth
  if (isLoading || !authChecked || !isAdminRole) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-slate-50 dark:bg-slate-900">
        <div className="text-center">
          <div className="w-12 h-12 border-4 border-primary border-solid border-t-transparent rounded-full animate-spin mx-auto mb-4"></div>
          <p className="text-slate-600 dark:text-slate-400">Loading admin dashboard...</p>
        </div>
      </div>
    );
  }

  const handleNavigateToSettings = (pageOrTab) => {
    if (['profile', 'business', 'security', 'notifications', 'preferences'].includes(pageOrTab)) {
      setSettingsTab(pageOrTab);
      setCurrentPage('settings');
    } else {
      setCurrentPage(pageOrTab);
    }
  };

  const handlePageChange = (pageId) => {
    setCurrentPage(pageId);
  };

  const renderPage = () => {
    switch (currentPage) {
      case 'dashboard':
        return <Content onNavigate={setCurrentPage} />;
      // Analytics
      case 'overview':
        return <Overview />;
      case 'reports':
        return <Reports />;
      case 'insights':
        return <Insights />;
      case 'impact':
        return <Impact />;
      // Users
      case 'all-users':
        return <AllUsers />;
      case 'roles':
        return <RolesPermissions />;
      case 'activity':
        return <UserActivity />;
      // Orders
      case 'all-orders':
        return <AllOrders />;
      case 'pending-orders':
        return <PendingOrders />;
      case 'completed-orders':
        return <CompletedOrders />;
      case 'deliveries':
        return <Deliveries />;
      // Listings
      case 'all-listings':
        return <AllListings />;
      case 'new-listing':
        return <NewListing />;
      // Vendors
      case 'all-vendors':
        return <AllVendors />;
      case 'vendor-approval':
        return <VendorApproval />;
      // Riders
      case 'all-riders':
        return <Riders defaultStatus="all" />;
      case 'rider-approval':
        return <Riders defaultStatus="pending" />;
      // Disputes
      case 'refunds':
        return <RefundRequests />;
      case 'complaints':
        return <CustomerComplaints />;
      case 'reviews':
        return <AdminReviews />;
      // Other
      case 'payouts':
        return <Payouts />;
      case 'notifications':
        return <DashboardNotifications />;
      case 'settings':
        return <Settings initialTab={settingsTab} />;
      default:
        return <Content />;
    }
  };

  return (
    <AdminModeProvider userRole="admin">
      <div className="min-h-dvh bg-linear-to-br from-slate-50 via-blue-50 to-indigo-50 dark:from-slate-900 dark:via-slate-800 dark:to-slate-900 transition-all duration-500">
        <div className="flex h-dvh overflow-hidden">
          <Sidebar
            collapsed={sideBarCollapsed}
            onToggle={() => setSideBarCollapsed(!sideBarCollapsed)}
            currentPage={currentPage}
            setCurrentPage={setCurrentPage}
            onPageChange={setCurrentPage}
            isAdminDashboard={true}
            isMobile={isMobile}
            mobileOpen={mobileNavOpen}
            onMobileClose={() => setMobileNavOpen(false)}
          />
          <div className="flex min-w-0 flex-1 flex-col overflow-hidden">
            <Header
              onMenuClick={() =>
                isMobile
                  ? setMobileNavOpen((open) => !open)
                  : setSideBarCollapsed(!sideBarCollapsed)
              }
              onNavigateToSettings={handleNavigateToSettings}
              onPageChange={handlePageChange}
              isAdminDashboard={true}
            />

            <div className="flex-1 overflow-y-auto bg-transparent">
              <StackedTables className="p-3 space-y-4 sm:p-4 lg:space-y-6 lg:p-6">
                <h1 className="sr-only">Admin panel</h1>
                <Suspense fallback={<PageFallback />}>{renderPage()}</Suspense>
              </StackedTables>
            </div>
          </div>
        </div>
      </div>
    </AdminModeProvider>
  );
};

export default AdminDashboard;
