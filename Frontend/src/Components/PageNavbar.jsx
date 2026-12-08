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
  ArrowRight,
  ArrowLeft,
  LogOut,
  Menu,
  ShoppingBag,
} from 'lucide-react';
import React, { useEffect } from 'react';
import { Link, NavLink, useNavigate, useLocation } from 'react-router-dom';
import { useAppContext } from '../context/AppContext';
import Avatar from './ui/Avatar';
import { CMark } from './brand/Illustrations';
import useUnreadNotifications from '../utils/useUnreadNotifications';
import SearchPanel from './shop/SearchPanel';
import listingService from '../services/listingService';
import CartDrawer from './cart/CartDrawer';

// Phone menu (hamburger): the main destinations, then account and help.
const MENU_LINKS = [
  { to: '/shop', label: 'Shop', Icon: ShopIcon },
  { to: '/my-orders', label: 'My orders', Icon: ClipboardList, signedIn: true },
  { to: '/my-impact', label: 'My impact', Icon: Leaf, signedIn: true },
  { to: '/favorites', label: 'Saved deals', Icon: Heart, signedIn: true },
  { to: '/notifications', label: 'Notifications', Icon: Bell, signedIn: true, badge: 'unread' },
  { to: '/my-profile', label: 'My profile', Icon: User, signedIn: true },
];

// Help and legal pages live here (and in the account menu) instead of a website footer.
const HELP_LINKS = [
  { to: '/#faqs', label: 'Help & FAQ', Icon: CircleHelp },
  { to: '/contact-us', label: 'Contact us', Icon: Mail },
  { to: '/how-we-calculate-impact', label: 'How impact is calculated', Icon: Leaf },
  { to: '/terms-of-service', label: 'Terms & conditions', Icon: FileText },
  { to: '/privacy-policy', label: 'Privacy policy', Icon: Shield },
];

/**
 * Phone menu: slides in from the left (the hamburger sits left of the logo) over a
 * dimmed page. Everything the old bottom tab bar and account sheet held is here.
 */
const MobileMenu = ({ open, onClose, children }) => {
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

  return (
    <div
      className={`fixed inset-0 z-[60] md:hidden ${open ? 'visible' : 'pointer-events-none invisible'}`}
      aria-hidden={!open}
    >
      <div
        onClick={onClose}
        className={`absolute inset-0 bg-char/50 transition-opacity duration-300 ${open ? 'opacity-100' : 'opacity-0'}`}
      />
      <aside
        id="shop-menu"
        role="dialog"
        aria-modal="true"
        aria-label="Menu"
        className={`absolute inset-y-0 left-0 flex w-[85vw] max-w-sm flex-col bg-moringa text-fufu shadow-2xl transition-transform duration-300 ease-out ${
          open ? 'translate-x-0' : '-translate-x-full'
        }`}
      >
        <div className="flex items-center justify-between border-b border-fufu/10 px-5 py-4">
          <Link
            to="/"
            onClick={onClose}
            aria-label="ChopNow home"
            className="flex items-center gap-2"
          >
            <img src={assets.logomarkyellow} alt="" className="h-7 w-7" />
            <span className="font-wordmark text-xl font-extrabold tracking-tight text-fufu">
              ChopNow
            </span>
          </Link>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close menu"
            className="flex h-10 w-10 cursor-pointer items-center justify-center rounded-md text-fufu hover:bg-fufu/10"
          >
            <X size={22} strokeWidth={2} />
          </button>
        </div>
        <div className="flex-1 overflow-y-auto px-3 py-4">{children}</div>
      </aside>
    </div>
  );
};

const menuRow = (active) =>
  `flex min-h-11 items-center gap-3 rounded-lg px-3 text-[15px] transition-colors ${
    active ? 'bg-fufu/10 font-semibold text-yellow' : 'font-medium text-fufu hover:bg-fufu/10'
  }`;

const ROLE_MODES = [
  { role: 'consumer', label: 'Buyer', Icon: PersonStanding, to: '/shop' },
  { role: 'business_owner', label: 'Business', Icon: Store, to: '/dashboard' },
  { role: 'rider', label: 'Rider', Icon: Bike, to: '/rider-dashboard' },
];

const PANEL_LINKS = [
  { to: '/my-profile', label: 'My profile', Icon: User, signedIn: true },
  { to: '/#faqs', label: 'Help & FAQ', Icon: CircleHelp },
  { to: '/contact-us', label: 'Contact us', Icon: Mail },
  { to: '/how-we-calculate-impact', label: 'How impact is calculated', Icon: Leaf },
];

/**
 * Desktop account panel under the avatar / Login button: a greeting (photo or
 * the C mark), Log in / Sign up when signed out, the mode switcher when the
 * account has more than one role, a "More" list, legal links and Log out.
 */
const AccountPanel = ({ user, availableRoles, activeRole, onClose, onSwitchRole, onLogout }) => {
  const signedIn = Boolean(user);
  const modes = ROLE_MODES.filter((m) => availableRoles?.includes(m.role));
  return (
    <div className="absolute right-0 top-14 z-50 w-[340px] overflow-hidden rounded-2xl border border-moringa/10 bg-surface shadow-xl">
      <div className="bg-linear-to-b from-mint/60 to-surface px-6 pb-6 pt-7 text-center">
        {signedIn ? (
          <Avatar
            src={user.avatar}
            name={user.firstName || user.name || user.email}
            className="mx-auto h-16 w-16 rounded-full"
            textClassName="text-2xl"
          />
        ) : (
          <CMark fill="var(--color-moringa)" className="mx-auto w-14" />
        )}
        <p className="mt-4 text-lg font-bold text-char">
          {signedIn ? `Hi, ${user.firstName || 'there'}!` : 'Hey there!'}
        </p>
        <p className="mx-auto mt-1 max-w-[16rem] text-sm leading-relaxed text-moringa-muted">
          {signedIn
            ? user.email
            : 'Create an account or log in to save deals, order and track your impact.'}
        </p>

        {!signedIn && (
          <div className="mt-5 grid grid-cols-2 gap-3">
            <Link
              to="/login"
              onClick={onClose}
              className="flex h-11 items-center justify-center rounded-full bg-moringa text-sm font-semibold text-fufu transition hover:bg-moringa-dark"
            >
              Log in
            </Link>
            <Link
              to="/signup"
              onClick={onClose}
              className="flex h-11 items-center justify-center rounded-full bg-moringa/5 text-sm font-semibold text-moringa transition hover:bg-moringa/10"
            >
              Sign up
            </Link>
          </div>
        )}

        {signedIn && modes.length > 1 && (
          <div className="mt-5">
            <p className="mb-2 text-xs font-medium text-moringa-muted">Switch mode</p>
            <div className="flex gap-1 rounded-full bg-moringa/5 p-1">
              {modes.map(({ role, label, Icon, to }) => (
                <button
                  key={role}
                  type="button"
                  onClick={() => onSwitchRole(role, to)}
                  aria-pressed={activeRole === role}
                  className={`flex flex-1 cursor-pointer items-center justify-center gap-1.5 rounded-full py-2 text-xs font-semibold transition-colors ${
                    activeRole === role ? 'bg-moringa text-fufu' : 'text-char hover:bg-moringa/10'
                  }`}
                >
                  <Icon className="h-3.5 w-3.5" aria-hidden="true" />
                  {label}
                </button>
              ))}
            </div>
          </div>
        )}
      </div>

      <p className="px-6 pb-1 pt-2 text-xs font-semibold uppercase tracking-[0.15em] text-moringa">
        More
      </p>
      <ul className="border-t border-moringa/10">
        {PANEL_LINKS.filter((l) => signedIn || !l.signedIn).map(({ to, label, Icon }) => (
          <li key={to} className="border-b border-moringa/10">
            <Link
              to={to}
              onClick={onClose}
              className="flex items-center gap-3 px-6 py-3.5 text-sm font-medium text-char transition-colors hover:bg-moringa/5"
            >
              <Icon className="h-5 w-5 text-char" aria-hidden="true" />
              <span className="flex-1">{label}</span>
              <ArrowRight className="h-4 w-4 text-moringa-muted" aria-hidden="true" />
            </Link>
          </li>
        ))}
      </ul>

      <div className="space-y-4 px-6 py-4">
        <p className="flex items-center gap-2 text-xs text-moringa-muted">
          <Link to="/privacy-policy" onClick={onClose} className="hover:text-char hover:underline">
            Privacy Policy
          </Link>
          <span aria-hidden="true">&bull;</span>
          <Link
            to="/terms-of-service"
            onClick={onClose}
            className="hover:text-char hover:underline"
          >
            Terms of Service
          </Link>
        </p>
        {signedIn && (
          <button
            type="button"
            onClick={onLogout}
            className="flex h-11 w-full cursor-pointer items-center justify-center gap-2 rounded-full border border-pepper-dark/40 text-sm font-semibold text-pepper-dark transition-colors hover:bg-pepper-dark/5"
          >
            <LogOut className="h-4 w-4" aria-hidden="true" />
            Log out
          </button>
        )}
      </div>
    </div>
  );
};

/** Phone cart button: bag icon with the item count. Opens the cart drawer. */
const CartIconButton = ({ count, onClick }) => (
  <button
    type="button"
    onClick={onClick}
    aria-haspopup="dialog"
    aria-label={count > 0 ? `Cart, ${count} items` : 'Cart'}
    className="relative flex h-11 w-11 shrink-0 cursor-pointer items-center justify-center rounded-full text-moringa"
  >
    <ShoppingBag className="h-[22px] w-[22px]" strokeWidth={1.75} aria-hidden="true" />
    {count > 0 && (
      <span className="absolute right-0.5 top-0.5 flex h-5 min-w-5 items-center justify-center rounded-full bg-yellow px-1 text-xs font-semibold text-char">
        {count > 99 ? '99+' : count}
      </span>
    )}
  </button>
);

const PageNavbar = ({ tabBarOnly = false }) => {
  const [open, setOpen] = React.useState(false); // phone menu
  const closeMenu = React.useCallback(() => setOpen(false), []);
  const [mobileSearch, setMobileSearch] = React.useState(false);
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
    location.pathname === '/checkout' ||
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

  const onCart = location.pathname === '/checkout';
  const [cartOpen, setCartOpen] = React.useState(false);
  const closeCart = React.useCallback(() => setCartOpen(false), []);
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

  // Trending only learns from searches the backend sees (listingService.recordSearch).
  const pickSearch = (term) => {
    listingService.recordSearch(term);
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
        <nav className="fixed top-0 left-0 right-0 z-30 box-border flex h-16 items-center gap-4 border-b border-surface-border bg-white px-4 sm:px-6 md:h-[72px] md:gap-6 md:px-8 lg:px-12">
          <button
            type="button"
            onClick={() => setOpen(true)}
            aria-label="Open menu"
            aria-controls="shop-menu"
            aria-expanded={open}
            className="-ml-2 flex h-11 w-11 cursor-pointer items-center justify-center rounded-md text-moringa md:hidden"
          >
            <Menu className="h-6 w-6" strokeWidth={2} aria-hidden="true" />
          </button>
          <NavLink
            to="/"
            aria-label="ChopNow home"
            className="-ml-2 flex min-h-11 shrink-0 items-center gap-2 md:ml-0"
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
                      listingService.recordSearch(searchQuery);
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
                  onOpen={(term) => listingService.recordSearch(term)}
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
              onClick={() => setCartOpen(true)}
              aria-haspopup="dialog"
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
                    className="absolute -right-1 -top-1 flex h-5 min-w-5 items-center justify-center rounded-full bg-pepper-dark px-1 text-xs font-semibold text-white"
                  >
                    {unreadLabel}
                  </span>
                )}
              </button>
            )}

            {/* Account: avatar (signed in) or Login (signed out) opens the account panel. */}
            <div ref={accountRef} className="relative">
              {isAuthenticated ? (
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
              ) : (
                <button
                  type="button"
                  onClick={() => setShowProfileMenu(!showProfileMenu)}
                  aria-expanded={showProfileMenu}
                  className="flex h-11 cursor-pointer items-center gap-2 rounded-full bg-moringa px-5 text-sm font-semibold text-fufu transition hover:bg-moringa-dark active:scale-95"
                >
                  <User className="h-[18px] w-[18px]" aria-hidden="true" />
                  Login
                </button>
              )}

              {showProfileMenu && (
                <AccountPanel
                  user={isAuthenticated ? user : null}
                  availableRoles={availableRoles}
                  activeRole={activeRole}
                  onClose={() => setShowProfileMenu(false)}
                  onSwitchRole={async (role, to) => {
                    if (activeRole !== role) {
                      await switchRole(role);
                      setShowProfileMenu(false);
                      navigate(to);
                    }
                  }}
                  onLogout={() => {
                    logout();
                    setShowProfileMenu(false);
                    navigate('/login');
                  }}
                />
              )}
            </div>
          </div>

          {/* Phones: search and cart on the right; everything else is in the menu. */}
          <div className="ml-auto flex items-center gap-1 md:hidden">
            <button
              type="button"
              onClick={() => setMobileSearch(true)}
              aria-label="Search"
              className="flex h-11 w-11 cursor-pointer items-center justify-center rounded-full text-moringa"
            >
              <Search className="h-[22px] w-[22px]" strokeWidth={2} aria-hidden="true" />
            </button>
            <CartIconButton count={getTotalCartItems()} onClick={() => setCartOpen(true)} />
          </div>

          {/* Phones: the search icon turns the whole bar into a search field. */}
          {mobileSearch && (
            <div className="absolute inset-0 z-10 flex items-center gap-1 bg-white px-2 md:hidden">
              <button
                type="button"
                onClick={() => {
                  setMobileSearch(false);
                  setSearchQuery('');
                }}
                aria-label="Close search"
                className="flex h-11 w-11 shrink-0 cursor-pointer items-center justify-center rounded-full text-moringa"
              >
                <ArrowLeft className="h-6 w-6" strokeWidth={1.75} aria-hidden="true" />
              </button>
              <input
                autoFocus
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                onKeyDown={(e) => {
                  if (e.key === 'Enter') {
                    listingService.recordSearch(searchQuery);
                    e.currentTarget.blur();
                    setMobileSearch(false);
                    navigate('/shop');
                  }
                }}
                type="search"
                enterKeyHint="search"
                aria-label="Search food, drinks and groceries"
                placeholder="Type to search"
                style={{ outline: 'none' }}
                className="h-11 min-w-0 flex-1 bg-transparent text-[17px] text-char placeholder:text-moringa-muted/70 [&::-webkit-search-cancel-button]:appearance-none"
              />
              <CartIconButton count={getTotalCartItems()} onClick={() => setCartOpen(true)} />
              <div className="absolute left-0 right-0 top-full px-3">
                <SearchPanel
                  query={searchQuery}
                  onPick={(term) => {
                    pickSearch(term);
                    setMobileSearch(false);
                  }}
                  onOpen={(term) => {
                    listingService.recordSearch(term);
                    setMobileSearch(false);
                  }}
                  onClose={() => setMobileSearch(false)}
                />
              </div>
            </div>
          )}
        </nav>
      )}

      <CartDrawer open={cartOpen} onClose={closeCart} />

      <MobileMenu open={open} onClose={closeMenu}>
        {isAuthenticated && user ? (
          <div className="mb-3 flex items-center gap-3 px-3 pb-3">
            <Avatar
              src={user?.avatar}
              name={user?.firstName || user?.name || user?.email}
              className="h-11 w-11 rounded-full"
              textClassName="text-base"
            />
            <div className="min-w-0">
              <p className="truncate text-[15px] font-semibold">
                {user.firstName} {user.lastName}
              </p>
              <p className="truncate text-xs text-fufu/70">{user.email}</p>
            </div>
          </div>
        ) : (
          <div className="mb-3 grid grid-cols-2 gap-2 px-3 pb-3">
            <Link
              to="/login"
              onClick={closeMenu}
              className="flex h-11 items-center justify-center rounded-lg border border-fufu/40 text-[14px] font-semibold"
            >
              Log in
            </Link>
            <Link
              to="/signup"
              onClick={closeMenu}
              className="flex h-11 items-center justify-center rounded-lg bg-yellow text-[14px] font-semibold text-char"
            >
              Sign up
            </Link>
          </div>
        )}

        <nav aria-label="Main" className="grid gap-0.5">
          {MENU_LINKS.filter((l) => !l.signedIn || isAuthenticated).map(
            ({ to, label, Icon, badge }) => (
              <NavLink
                key={to}
                to={to}
                onClick={closeMenu}
                className={({ isActive }) => menuRow(isActive)}
              >
                <Icon className="h-5 w-5" aria-hidden="true" />
                <span className="flex-1">{label}</span>
                {badge === 'unread' && unread > 0 && (
                  <span className="flex h-5 min-w-5 items-center justify-center rounded-full bg-pepper px-1.5 text-xs font-semibold text-white">
                    {unreadLabel}
                  </span>
                )}
              </NavLink>
            )
          )}
        </nav>

        {isAuthenticated && availableRoles && availableRoles.length > 1 && (
          <div className="mt-4 border-t border-fufu/10 px-3 pt-4">
            <p className="mb-2 font-mono text-xs uppercase tracking-[0.15em] text-fufu/60">
              Switch mode
            </p>
            <div className="grid gap-1.5">
              {ROLE_MODES.filter(({ role }) => availableRoles.includes(role)).map(
                ({ role, label, Icon, to }) => (
                  <button
                    key={role}
                    type="button"
                    onClick={async () => {
                      if (activeRole !== role) {
                        await switchRole(role);
                        closeMenu();
                        navigate(to);
                      }
                    }}
                    aria-pressed={activeRole === role}
                    className={`flex h-10 cursor-pointer items-center gap-2 rounded-lg px-3 text-[14px] font-medium ${
                      activeRole === role ? 'bg-yellow text-char' : 'bg-fufu/10 text-fufu'
                    }`}
                  >
                    <Icon className="h-4 w-4" aria-hidden="true" />
                    {label}
                  </button>
                )
              )}
            </div>
          </div>
        )}

        <div className="mt-4 grid gap-0.5 border-t border-fufu/10 pt-3">
          {HELP_LINKS.map(({ to, label, Icon }) => (
            <NavLink
              key={to}
              to={to}
              onClick={closeMenu}
              className="flex min-h-10 items-center gap-3 rounded-lg px-3 text-[14px] text-fufu/80 hover:bg-fufu/10"
            >
              <Icon className="h-4 w-4" aria-hidden="true" />
              {label}
            </NavLink>
          ))}
          {isAuthenticated && (
            <button
              type="button"
              onClick={() => {
                logout();
                closeMenu();
                navigate('/login');
              }}
              className="mt-2 flex min-h-11 cursor-pointer items-center gap-3 rounded-lg px-3 text-[14px] font-semibold text-yellow hover:bg-fufu/10"
            >
              <LogOut className="h-4 w-4" aria-hidden="true" />
              Log out
            </button>
          )}
        </div>
      </MobileMenu>
    </>
  );
};

export default PageNavbar;
