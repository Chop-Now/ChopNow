import { assets } from '../assets/assets';
import {
  Bell,
  Search,
  ShoppingCart,
  User,
  X,
  Funnel,
  Store,
  PersonStanding,
  ArrowRightLeft,
  Bike,
  Store as ShopIcon,
  ClipboardList,
  Leaf,
  LogIn,
  CircleHelp,
  Mail,
  FileText,
  Shield,
  Heart,
} from 'lucide-react';
import React, { useEffect } from 'react';
import { Link, NavLink, useNavigate, useLocation } from 'react-router-dom';
import { useAppContext } from '../context/AppContext';
import Avatar from './ui/Avatar';
import useUnreadNotifications from '../utils/useUnreadNotifications';
import SearchPanel from './shop/SearchPanel';

const TABS = [
  { to: '/shop', label: 'Shop', Icon: ShopIcon },
  { to: '/my-orders', label: 'Orders', Icon: ClipboardList },
  { to: '/cart', label: 'Cart', Icon: ShoppingCart },
  { to: '/my-impact', label: 'Impact', Icon: Leaf },
];

// Help and legal pages live here (and in the account menu) instead of a website footer.
const HELP_LINKS = [
  { to: '/#faqs', label: 'Help & FAQ', Icon: CircleHelp },
  { to: '/contact-us', label: 'Contact us', Icon: Mail },
  { to: '/how-we-calculate-impact', label: 'How impact is calculated', Icon: Leaf },
  { to: '/terms-of-service', label: 'Terms & conditions', Icon: FileText },
  { to: '/privacy-policy', label: 'Privacy policy', Icon: Shield },
];

// The current tab sits in a Now Yellow pill with a heavier icon and label, so
// "where am I" is obvious at a glance (dark green vs. muted green was not).
const tabIconClass = (active) =>
  `relative flex h-8 w-14 items-center justify-center rounded-full transition-colors ${
    active ? 'bg-yellow text-moringa' : 'text-moringa-muted'
  }`;
const tabLabelClass = (active) =>
  active ? 'font-semibold text-moringa' : 'font-medium text-moringa-muted';

/** Thumb-reach navigation for phones: the four main destinations plus Account. */
const MobileTabBar = ({ cartCount, accountOpen, onAccount }) => {
  const { pathname } = useLocation();

  useEffect(() => {
    // Pages reserve room for the bar so their last row isn't hidden behind it.
    document.body.classList.add('has-tab-bar');
    return () => document.body.classList.remove('has-tab-bar');
  }, []);

  const tabClass =
    'flex min-h-14 flex-1 flex-col items-center justify-center gap-0.5 text-xs cursor-pointer';
  const onProfile = pathname === '/my-profile';
  const accountActive = accountOpen || onProfile;

  return (
    <nav
      aria-label="Main"
      className="pb-safe fixed inset-x-0 bottom-0 z-30 flex border-t border-surface-border bg-white md:hidden"
    >
      {TABS.map(({ to, label, Icon }) => (
        <NavLink
          key={to}
          to={to}
          className={tabClass}
          aria-label={label === 'Cart' && cartCount > 0 ? `Cart, ${cartCount} items` : label}
        >
          {({ isActive }) => (
            <>
              <span className={tabIconClass(isActive)}>
                <Icon className="h-6 w-6" strokeWidth={isActive ? 2.5 : 2} aria-hidden="true" />
                {label === 'Cart' && cartCount > 0 && (
                  <span className="absolute top-0 right-1 flex h-4 min-w-4 items-center justify-center rounded-full bg-pepper px-1 text-xs font-semibold leading-none text-white">
                    {cartCount > 99 ? '99+' : cartCount}
                  </span>
                )}
              </span>
              <span className={tabLabelClass(isActive)}>{label}</span>
            </>
          )}
        </NavLink>
      ))}
      <button
        type="button"
        onClick={onAccount}
        aria-haspopup="dialog"
        aria-expanded={accountOpen}
        aria-current={onProfile ? 'page' : undefined}
        className={tabClass}
      >
        <span className={tabIconClass(accountActive)}>
          <User className="h-6 w-6" strokeWidth={accountActive ? 2.5 : 2} aria-hidden="true" />
        </span>
        <span className={tabLabelClass(accountActive)}>Account</span>
      </button>
    </nav>
  );
};

/** Bottom sheet: the phone-friendly replacement for a dropdown or side drawer. */
const AccountSheet = ({ open, onClose, children }) => {
  useEffect(() => {
    if (!open) return undefined;
    const onKey = (e) => e.key === 'Escape' && onClose();
    document.addEventListener('keydown', onKey);
    const previous = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => {
      document.removeEventListener('keydown', onKey);
      document.body.style.overflow = previous;
    };
  }, [open, onClose]);

  if (!open) return null;

  return (
    <div className="fixed inset-0 z-50 md:hidden">
      <button
        type="button"
        aria-label="Close account menu"
        onClick={onClose}
        className="absolute inset-0 h-full w-full bg-black/40"
      />
      <div
        role="dialog"
        aria-modal="true"
        aria-label="Account"
        className="pb-safe absolute inset-x-0 bottom-0 max-h-[85dvh] overflow-y-auto rounded-t-2xl bg-white px-5 pt-3 pb-6 shadow-2xl"
      >
        <div className="mx-auto mb-4 h-1.5 w-10 rounded-full bg-gray-300" aria-hidden="true" />
        {children}
      </div>
    </div>
  );
};

const PageNavbar = ({ onMobileFilterClick, hideTabBar = false, tabBarOnly = false }) => {
  const [open, setOpen] = React.useState(false);
  const [showProfileMenu, setShowProfileMenu] = React.useState(false);
  const navigate = useNavigate();
  const location = useLocation();
  const {
    setSearchQuery,
    searchQuery,
    getTotalCartItems,
    user,
    isAuthenticated,
    logout,
    activeRole,
    availableRoles,
    switchRole,
  } = useAppContext();

  // Check if we're on cart or my-orders or my-impact or notifications page
  const hideSearch =
    location.pathname === '/cart' ||
    location.pathname === '/my-orders' ||
    location.pathname === '/my-impact' ||
    location.pathname === '/favorites' ||
    location.pathname === '/notifications';

  useEffect(() => {
    // Only navigate to shop if we're not already on a shop-related page
    if (searchQuery.length > 0 && !window.location.pathname.startsWith('/shop')) {
      navigate('/shop');
    }
  }, [searchQuery]);

  const onCart = location.pathname === '/cart';
  const onNotifications = location.pathname === '/notifications';
  const onFavorites = location.pathname === '/favorites';
  // Unread count for the bell; 0 (no badge) when signed out or all read.
  const unread = useUnreadNotifications(isAuthenticated);
  const unreadLabel = unread > 99 ? '99+' : String(unread);

  // Desktop search popup (Components/shop/SearchPanel.jsx): open while the box
  // has focus; closes on Escape or a click outside the search area.
  const [searchOpen, setSearchOpen] = React.useState(false);
  const searchRef = React.useRef(null);
  useEffect(() => {
    if (!searchOpen) return undefined;
    const onDown = (e) => !searchRef.current?.contains(e.target) && setSearchOpen(false);
    const onKey = (e) => e.key === 'Escape' && setSearchOpen(false);
    window.addEventListener('mousedown', onDown);
    window.addEventListener('keydown', onKey);
    return () => {
      window.removeEventListener('mousedown', onDown);
      window.removeEventListener('keydown', onKey);
    };
  }, [searchOpen]);
  // Account dropdown: also close on Escape or a click outside it.
  const accountRef = React.useRef(null);
  useEffect(() => {
    if (!showProfileMenu) return undefined;
    const onDown = (e) => !accountRef.current?.contains(e.target) && setShowProfileMenu(false);
    const onKey = (e) => e.key === 'Escape' && setShowProfileMenu(false);
    window.addEventListener('mousedown', onDown);
    window.addEventListener('keydown', onKey);
    return () => {
      window.removeEventListener('mousedown', onDown);
      window.removeEventListener('keydown', onKey);
    };
  }, [showProfileMenu]);

  const pickSearch = (term) => {
    setSearchQuery(term);
    setSearchOpen(false);
    navigate('/shop');
  };
  const desktopLink = ({ isActive }) =>
    `text-[13px] border-b-2 pb-0.5 transition-opacity ${
      isActive ? 'font-semibold border-yellow' : 'font-medium border-transparent hover:opacity-70'
    }`;

  return (
    <>
      {!tabBarOnly && (
        // Shop bar: logo | search | orders, impact, cart, bell, account (or
        // Login). Full width and square: not the floating pill of the design
        // reference. Mobile keeps its own search row and bottom tab bar.
        <nav className="fixed top-0 left-0 right-0 z-30 flex items-center gap-4 border-b border-surface-border bg-white px-4 py-2.5 sm:px-6 md:gap-6 md:px-8 md:py-3 lg:px-12">
          <NavLink
            to="/"
            aria-label="ChopNow home"
            className="flex min-h-11 shrink-0 items-center gap-2"
          >
            <img src={assets.logomarkgreen} alt="" className="h-7 w-7" />
            <span className="font-wordmark text-xl font-extrabold tracking-tight text-moringa">
              ChopNow
            </span>
          </NavLink>

          <span aria-hidden="true" className="hidden h-10 w-px bg-surface-border md:block" />

          {!hideSearch ? (
            <div ref={searchRef} className="relative hidden min-w-0 flex-1 md:block">
              <label className="flex items-center gap-3 rounded-xl bg-moringa/5 px-4 ring-moringa/25 focus-within:ring-2">
                <Search
                  className="h-[18px] w-[18px] shrink-0 text-moringa-muted"
                  aria-hidden="true"
                />
                <input
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                  onFocus={() => setSearchOpen(true)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter') {
                      setSearchOpen(false);
                      navigate('/shop');
                    }
                  }}
                  aria-expanded={searchOpen}
                  // The field's ring shows focus; the site-wide :focus-visible
                  // outline (index.css, unlayered) would draw a box inside it.
                  style={{ outline: 'none' }}
                  className="h-11 w-full min-w-0 bg-transparent text-sm text-char outline-none placeholder:text-moringa-muted"
                  type="search"
                  aria-label="Search food, drinks and groceries"
                  placeholder="Food, drinks, groceries etc"
                />
              </label>
              {searchOpen && (
                <SearchPanel
                  query={searchQuery}
                  onPick={pickSearch}
                  onClose={() => setSearchOpen(false)}
                />
              )}
            </div>
          ) : (
            <span className="hidden flex-1 md:block" />
          )}

          <span aria-hidden="true" className="hidden h-10 w-px bg-surface-border md:block" />

          {/* Desktop actions */}
          <div className="hidden shrink-0 items-center gap-3 md:flex lg:gap-4">
            {isAuthenticated && (
              <>
                <NavLink
                  to="/my-orders"
                  className={desktopLink}
                  style={{ color: 'var(--color-textColor)' }}
                >
                  My orders
                </NavLink>
                <NavLink
                  to="/my-impact"
                  className={desktopLink}
                  style={{ color: 'var(--color-textColor)' }}
                >
                  Impact
                </NavLink>
              </>
            )}

            {isAuthenticated && (
              <Link
                to="/favorites"
                aria-label="Saved deals"
                aria-current={onFavorites ? 'page' : undefined}
                className={`flex h-11 w-11 items-center justify-center rounded-full text-char transition-colors ${
                  onFavorites ? 'bg-yellow' : 'bg-moringa/5 hover:bg-moringa/10'
                }`}
              >
                <Heart className="h-[18px] w-[18px]" aria-hidden="true" />
              </Link>
            )}

            <button
              type="button"
              onClick={() => navigate('/cart')}
              aria-label={`Cart, ${getTotalCartItems()} items`}
              aria-current={onCart ? 'page' : undefined}
              className={`flex h-11 cursor-pointer items-center gap-2 rounded-full px-4 text-sm font-medium text-char transition-colors ${
                onCart ? 'bg-yellow' : 'bg-moringa/5 hover:bg-moringa/10'
              }`}
            >
              <ShoppingCart className="h-[18px] w-[18px]" aria-hidden="true" />
              <span aria-hidden="true">{getTotalCartItems()}</span>
            </button>

            {isAuthenticated && (
              <button
                type="button"
                onClick={() => navigate('/notifications')}
                aria-label={unread > 0 ? `Notifications, ${unread} unread` : 'Notifications'}
                aria-current={onNotifications ? 'page' : undefined}
                className={`relative flex h-11 w-11 cursor-pointer items-center justify-center rounded-full transition-colors ${
                  onNotifications ? 'bg-yellow' : 'bg-moringa/5 hover:bg-moringa/10'
                }`}
              >
                <Bell className="h-[18px] w-[18px] text-char" aria-hidden="true" />
                {unread > 0 && (
                  <span
                    aria-hidden="true"
                    className="absolute -right-1 -top-1 flex h-5 min-w-5 items-center justify-center rounded-full bg-pepper-dark px-1 text-[11px] font-semibold text-white"
                  >
                    {unreadLabel}
                  </span>
                )}
              </button>
            )}

            {isAuthenticated ? (
              <div ref={accountRef} className="relative">
                <button
                  onClick={() => setShowProfileMenu(!showProfileMenu)}
                  aria-label="Account menu"
                  aria-expanded={showProfileMenu}
                  className="flex cursor-pointer items-center justify-center overflow-hidden rounded-full transition-opacity hover:opacity-80"
                >
                  {/* Profile photo, or the first letter of their first name */}
                  <Avatar
                    src={user?.avatar}
                    name={user?.firstName || user?.name || user?.email}
                    className="h-11 w-11 rounded-full"
                    textClassName="text-base"
                  />
                </button>

                {showProfileMenu && (
                  <div
                    className="absolute right-0 top-12 w-48 rounded-lg shadow-lg py-2 z-50"
                    style={{ backgroundColor: 'white', border: '1px solid #E5E5E5' }}
                  >
                    {isAuthenticated && user ? (
                      <>
                        <div className="px-4 py-2 border-b" style={{ borderColor: '#E5E5E5' }}>
                          <p
                            className="text-sm font-semibold"
                            style={{ color: 'var(--color-textColor)' }}
                          >
                            {user.firstName} {user.lastName}
                          </p>
                          <p className="text-xs" style={{ color: 'var(--color-moringa-muted)' }}>
                            {user.email}
                          </p>
                        </div>

                        {/* Role Switcher - Only show if user has multiple roles */}
                        {availableRoles && availableRoles.length > 1 && (
                          <div className="px-4 py-2 border-b" style={{ borderColor: '#E5E5E5' }}>
                            <p
                              className="text-xs font-medium mb-2"
                              style={{ color: 'var(--color-moringa-muted)' }}
                            >
                              Switch Mode
                            </p>
                            <div className="flex flex-col gap-1.5">
                              {availableRoles.includes('consumer') && (
                                <button
                                  onClick={async () => {
                                    if (activeRole !== 'consumer') {
                                      await switchRole('consumer');
                                      setShowProfileMenu(false);
                                      navigate('/shop');
                                    }
                                  }}
                                  className={`w-full flex items-center justify-center gap-1.5 py-1.5 px-3 rounded-lg text-xs font-medium transition-all ${
                                    activeRole === 'consumer'
                                      ? 'text-white'
                                      : 'bg-gray-100 hover:bg-gray-200'
                                  }`}
                                  style={{
                                    backgroundColor:
                                      activeRole === 'consumer' ? 'var(--color-solid)' : undefined,
                                    color:
                                      activeRole === 'consumer'
                                        ? 'white'
                                        : 'var(--color-textColor)',
                                  }}
                                >
                                  <PersonStanding className="w-3.5 h-3.5" />
                                  Buyer Mode
                                </button>
                              )}
                              {availableRoles.includes('business_owner') && (
                                <button
                                  onClick={async () => {
                                    if (activeRole !== 'business_owner') {
                                      await switchRole('business_owner');
                                      setShowProfileMenu(false);
                                      navigate('/dashboard');
                                    }
                                  }}
                                  className={`w-full flex items-center justify-center gap-1.5 py-1.5 px-3 rounded-lg text-xs font-medium transition-all ${
                                    activeRole === 'business_owner'
                                      ? 'text-white'
                                      : 'bg-gray-100 hover:bg-gray-200'
                                  }`}
                                  style={{
                                    backgroundColor:
                                      activeRole === 'business_owner'
                                        ? 'var(--color-solid)'
                                        : undefined,
                                    color:
                                      activeRole === 'business_owner'
                                        ? 'white'
                                        : 'var(--color-textColor)',
                                  }}
                                >
                                  <Store className="w-3.5 h-3.5" />
                                  Business Mode
                                </button>
                              )}
                              {availableRoles.includes('rider') && (
                                <button
                                  onClick={async () => {
                                    if (activeRole !== 'rider') {
                                      await switchRole('rider');
                                      setShowProfileMenu(false);
                                      navigate('/rider-dashboard');
                                    }
                                  }}
                                  className={`w-full flex items-center justify-center gap-1.5 py-1.5 px-3 rounded-lg text-xs font-medium transition-all ${
                                    activeRole === 'rider'
                                      ? 'text-white'
                                      : 'bg-gray-100 hover:bg-gray-200'
                                  }`}
                                  style={{
                                    backgroundColor:
                                      activeRole === 'rider' ? 'var(--color-solid)' : undefined,
                                    color:
                                      activeRole === 'rider' ? 'white' : 'var(--color-textColor)',
                                  }}
                                >
                                  <Bike className="w-3.5 h-3.5" />
                                  Rider Mode
                                </button>
                              )}
                            </div>
                          </div>
                        )}

                        <NavLink
                          to="/my-profile"
                          onClick={() => setShowProfileMenu(false)}
                          className="block px-4 py-2 text-sm hover:bg-moringa/5 transition"
                          style={{ color: 'var(--color-textColor)' }}
                        >
                          My Profile
                        </NavLink>
                        <div className="border-t py-1" style={{ borderColor: '#E5E5E5' }}>
                          {HELP_LINKS.map(({ to, label }) => (
                            <NavLink
                              key={to}
                              to={to}
                              onClick={() => setShowProfileMenu(false)}
                              className="block px-4 py-1.5 text-xs hover:bg-moringa/5 transition"
                              style={{ color: 'var(--color-moringa-muted)' }}
                            >
                              {label}
                            </NavLink>
                          ))}
                        </div>
                        <button
                          onClick={() => {
                            logout();
                            setShowProfileMenu(false);
                            navigate('/login');
                          }}
                          className="block w-full text-left px-4 py-2 text-sm hover:bg-moringa/5 transition cursor-pointer"
                          style={{ color: 'var(--color-solidOne)' }}
                        >
                          Logout
                        </button>
                      </>
                    ) : (
                      <>
                        <NavLink
                          to="/login"
                          onClick={() => setShowProfileMenu(false)}
                          className="block px-4 py-2 text-sm hover:bg-moringa/5 transition"
                          style={{ color: 'var(--color-textColor)' }}
                        >
                          Login
                        </NavLink>
                        <NavLink
                          to="/signup"
                          onClick={() => setShowProfileMenu(false)}
                          className="block px-4 py-2 text-sm hover:bg-moringa/5 transition"
                          style={{ color: 'var(--color-solid)' }}
                        >
                          Sign Up
                        </NavLink>
                      </>
                    )}
                  </div>
                )}
              </div>
            ) : (
              <Link
                to="/login"
                className="flex h-11 items-center gap-2 rounded-full bg-moringa px-5 text-sm font-semibold text-fufu transition hover:bg-moringa-dark active:scale-95"
              >
                <User className="h-[18px] w-[18px]" aria-hidden="true" />
                Login
              </Link>
            )}
          </div>

          {/* Mobile: the main destinations live in the bottom tab bar; only the bell stays up here. */}
          <button
            type="button"
            onClick={() => navigate('/notifications')}
            aria-label={unread > 0 ? `Notifications, ${unread} unread` : 'Notifications'}
            className="relative ml-auto flex items-center justify-center rounded-full md:hidden"
          >
            <Bell className="w-6 h-6" style={{ color: 'var(--color-textColor)' }} />
            {unread > 0 && (
              <span
                aria-hidden="true"
                className="absolute -right-1.5 -top-1.5 flex h-5 min-w-5 items-center justify-center rounded-full bg-pepper-dark px-1 text-[11px] font-semibold text-white"
              >
                {unreadLabel}
              </span>
            )}
          </button>
        </nav>
      )}

      {/* Mobile Search Bar - Below Navbar */}
      {!tabBarOnly && !hideSearch && (
        <div
          className="md:hidden sticky top-16 z-20 px-4 py-2 bg-white border-b"
          style={{ borderColor: '#E5E5E5' }}
        >
          <div
            className="flex items-center text-sm gap-2 pl-4 pr-1 rounded-full w-full"
            style={{ border: '1px solid var(--color-moringa-muted)' }}
          >
            <Search className="w-4 h-4" style={{ color: 'var(--color-moringa-muted)' }} />
            <input
              onChange={(e) => setSearchQuery(e.target.value)}
              value={searchQuery}
              className="w-full bg-transparent outline-none text-sm"
              style={{ color: 'var(--color-textColor)' }}
              type="search"
              enterKeyHint="search"
              aria-label="Search products"
              placeholder="Search products"
            />
            {onMobileFilterClick && (
              <button
                onClick={onMobileFilterClick}
                className="flex items-center justify-center hover:opacity-70 transition-opacity"
                aria-label="Filter and sort"
              >
                <Funnel className="w-4 h-4" style={{ color: 'var(--color-moringa-muted)' }} />
              </button>
            )}
          </div>
        </div>
      )}

      {!hideTabBar && (
        <MobileTabBar
          cartCount={getTotalCartItems()}
          accountOpen={open}
          onAccount={() => setOpen(true)}
        />
      )}

      <AccountSheet open={open} onClose={() => setOpen(false)}>
        {isAuthenticated && user && (
          <div className="mb-4">
            <p className="text-base font-semibold" style={{ color: 'var(--color-textColor)' }}>
              {user.firstName} {user.lastName}
            </p>
            <p className="text-sm break-all" style={{ color: 'var(--color-moringa-muted)' }}>
              {user.email}
            </p>
          </div>
        )}

        {isAuthenticated && availableRoles && availableRoles.length > 1 && (
          <div className="mb-4">
            <p className="text-xs font-medium mb-2" style={{ color: 'var(--color-moringa-muted)' }}>
              Switch mode
            </p>
            <div className="grid gap-2">
              {[
                ['consumer', 'Buyer mode', PersonStanding, '/shop'],
                ['business_owner', 'Business mode', Store, '/dashboard'],
                ['rider', 'Rider mode', Bike, '/rider-dashboard'],
              ]
                .filter(([role]) => availableRoles.includes(role))
                .map(([role, label, Icon, dest]) => (
                  <button
                    key={role}
                    type="button"
                    onClick={async () => {
                      if (activeRole !== role) {
                        await switchRole(role);
                        setOpen(false);
                        navigate(dest);
                      }
                    }}
                    className={`flex items-center gap-2 py-2.5 px-3 rounded-lg text-sm font-medium transition-all ${
                      activeRole === role ? 'text-white' : 'bg-gray-100'
                    }`}
                    style={{
                      backgroundColor: activeRole === role ? 'var(--color-solid)' : undefined,
                      color: activeRole === role ? 'white' : 'var(--color-textColor)',
                    }}
                  >
                    <Icon className="w-4 h-4" />
                    {label}
                  </button>
                ))}
            </div>
          </div>
        )}

        <div className="grid gap-1 border-t pt-3" style={{ borderColor: '#E5E5E5' }}>
          {isAuthenticated ? (
            <>
              <NavLink
                to="/my-profile"
                onClick={() => setOpen(false)}
                className="flex min-h-11 items-center gap-3 text-sm font-medium"
                style={{ color: 'var(--color-textColor)' }}
              >
                <User className="w-5 h-5" />
                My profile
              </NavLink>
              <NavLink
                to="/favorites"
                onClick={() => setOpen(false)}
                className="flex min-h-11 items-center gap-3 text-sm font-medium"
                style={{ color: 'var(--color-textColor)' }}
              >
                <Heart className="w-5 h-5" />
                Saved deals
              </NavLink>
              {HELP_LINKS.map(({ to, label, Icon }) => (
                <NavLink
                  key={to}
                  to={to}
                  onClick={() => setOpen(false)}
                  className="flex min-h-11 items-center gap-3 text-sm"
                  style={{ color: 'var(--color-moringa-muted)' }}
                >
                  <Icon className="w-5 h-5" />
                  {label}
                </NavLink>
              ))}
              <button
                type="button"
                onClick={() => {
                  logout();
                  setOpen(false);
                  navigate('/login');
                }}
                className="flex items-center gap-3 text-sm font-medium"
                style={{ color: 'var(--color-solidOne)' }}
              >
                <LogIn className="w-5 h-5 rotate-180" />
                Log out
              </button>
            </>
          ) : (
            <>
              <NavLink
                to="/login"
                onClick={() => setOpen(false)}
                className="flex min-h-11 items-center gap-3 text-sm font-medium"
                style={{ color: 'var(--color-textColor)' }}
              >
                <LogIn className="w-5 h-5" />
                Log in
              </NavLink>
              <NavLink
                to="/signup"
                onClick={() => setOpen(false)}
                className="flex min-h-11 items-center justify-center rounded-lg text-sm font-semibold text-white"
                style={{ backgroundColor: 'var(--color-solid)' }}
              >
                Create an account
              </NavLink>
            </>
          )}
        </div>
      </AccountSheet>
    </>
  );
};

export default PageNavbar;
