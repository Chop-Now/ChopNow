import { assets } from '../../../assets/assets';
import {
  ChartNoAxesCombined,
  ChevronDown,
  CircleStar,
  Coins,
  LayoutDashboard,
  MessageSquareText,
  List,
  ServerCrash,
  Settings,
  ShoppingBasket,
  Store,
  User,
  ExternalLink,
  Bike,
  X,
} from '../../icons';
import React, { useEffect, useState } from 'react';
import { useAppContext } from '../../../context/AppContext';

const shopAdminMenuItems = [
  {
    id: 'dashboard',
    icon: <LayoutDashboard className="w-5 h-5 text-slate-400" />,
    label: 'Dashboard',
  },
  {
    id: 'analytics',
    icon: <ChartNoAxesCombined className="w-5 h-5 text-slate-400" />,
    label: 'Analytics',
    submenu: [
      { id: 'overview', label: 'Overview' },
      { id: 'reports', label: 'Reports' },
      { id: 'insights', label: 'Insights' },
      { id: 'impact', label: 'Impact' },
    ],
  },
  {
    id: 'orders',
    icon: <ShoppingBasket className="w-5 h-5 text-slate-400" />,
    label: 'Orders',
    submenu: [
      { id: 'all-orders', label: 'All Orders' },
      { id: 'pending-orders', label: 'Pending Orders' },
      { id: 'completed-orders', label: 'Completed Orders' },
      { id: 'deliveries', label: 'Deliveries' },
    ],
  },
  {
    id: 'listings',
    icon: <List className="w-5 h-5 text-slate-400" />,
    label: 'Listings',
    submenu: [
      { id: 'all-listings', label: 'All Listings' },
      { id: 'new-listing', label: 'New Listing' },
    ],
  },
  {
    id: 'complaints',
    icon: <ServerCrash className="w-5 h-5 text-slate-400" />,
    label: 'Problems',
  },
  {
    id: 'reviews',
    icon: <MessageSquareText className="w-5 h-5 text-slate-400" />,
    label: 'Reviews',
  },
  {
    id: 'payouts',
    icon: <Coins className="w-5 h-5 text-slate-400" />,
    label: 'Payouts',
  },
  {
    id: 'settings',
    icon: <Settings className="w-5 h-5 text-slate-400" />,
    label: 'Settings',
  },
];

const websiteAdminMenuItems = [
  {
    id: 'dashboard',
    icon: <LayoutDashboard className="w-5 h-5 text-slate-400" />,
    label: 'Dashboard',
  },
  {
    id: 'analytics',
    icon: <ChartNoAxesCombined className="w-5 h-5 text-slate-400" />,
    label: 'Analytics',
    submenu: [
      { id: 'overview', label: 'Overview' },
      { id: 'live', label: 'Live View' },
      { id: 'reports', label: 'Reports' },
      { id: 'insights', label: 'Insights' },
      { id: 'impact', label: 'Impact' },
    ],
  },
  {
    id: 'users',
    icon: <User className="w-5 h-5 text-slate-400" />,
    label: 'Users',
    submenu: [
      { id: 'all-users', label: 'All Users' },
      { id: 'roles', label: 'Roles & Permissions' },
      { id: 'activity', label: 'User Activity' },
    ],
  },
  {
    id: 'orders',
    icon: <ShoppingBasket className="w-5 h-5 text-slate-400" />,
    label: 'Orders',
    submenu: [
      { id: 'all-orders', label: 'All Orders' },
      { id: 'pending-orders', label: 'Pending Orders' },
      { id: 'completed-orders', label: 'Completed Orders' },
      { id: 'deliveries', label: 'Deliveries' },
    ],
  },
  {
    id: 'listings',
    icon: <List className="w-5 h-5 text-slate-400" />,
    label: 'Listings',
    submenu: [{ id: 'all-listings', label: 'All Listings' }],
  },
  {
    id: 'vendors',
    icon: <Store className="w-5 h-5 text-slate-400" />,
    label: 'Vendors',
    submenu: [
      { id: 'all-vendors', label: 'All Vendors' },
      { id: 'vendor-approval', label: 'Vendor Approval' },
    ],
  },
  {
    id: 'riders',
    icon: <Bike className="w-5 h-5 text-slate-400" />,
    label: 'Riders',
    submenu: [
      { id: 'all-riders', label: 'All Riders' },
      { id: 'rider-approval', label: 'Rider Approval' },
    ],
  },
  {
    id: 'disputes',
    icon: <ServerCrash className="w-5 h-5 text-slate-400" />,
    label: 'Disputes',
    submenu: [
      { id: 'complaints', label: 'Complaints' },
      { id: 'refunds', label: 'Refund Requests' },
    ],
  },
  {
    id: 'reviews',
    icon: <MessageSquareText className="w-5 h-5 text-slate-400" />,
    label: 'Reviews',
  },
  {
    id: 'payouts',
    icon: <Coins className="w-5 h-5 text-slate-400" />,
    label: 'Payouts',
  },
  {
    id: 'settings',
    icon: <Settings className="w-5 h-5 text-slate-400" />,
    label: 'Settings',
  },
];

const Sidebar = ({
  currentPage,
  onPageChange,
  isAdminDashboard = false,
  isMobile = false,
  mobileOpen = false,
  onMobileClose,
  businessName,
}) => {
  const { user } = useAppContext();
  // For admin dashboard (/admin), always use website admin menu items
  // For vendor dashboard (/dashboard), always use shop admin menu items
  const menuItems = isAdminDashboard ? websiteAdminMenuItems : shopAdminMenuItems;
  const groupOf = (page) => menuItems.find((m) => m.submenu?.some((s) => s.id === page));

  // The group holding the current page opens (also after search jumps there).
  const [openMenus, setOpenMenus] = useState(() => {
    const g = groupOf(currentPage);
    return g ? { [g.id]: true } : {};
  });
  const [shownPage, setShownPage] = useState(currentPage);
  if (shownPage !== currentPage) {
    setShownPage(currentPage);
    const g = groupOf(currentPage);
    if (g) setOpenMenus({ [g.id]: true });
  }

  const toggleMenu = (menuId) => {
    setOpenMenus((prev) => (prev[menuId] ? {} : { [menuId]: true }));
  };

  const handlePage = (id) => {
    onPageChange(id);
    if (isMobile) onMobileClose?.();
  };

  useEffect(() => {
    if (!isMobile || !mobileOpen) return undefined;
    const onKey = (e) => e.key === 'Escape' && onMobileClose?.();
    document.addEventListener('keydown', onKey);
    document.body.style.overflow = 'hidden';
    return () => {
      document.removeEventListener('keydown', onKey);
      document.body.style.overflow = '';
    };
  }, [isMobile, mobileOpen, onMobileClose]);

  // Gameroo-style nav row: small text, bold 16px icon, the current page a white pill.
  const rowClass = (on) =>
    `flex w-full cursor-pointer items-center gap-2.5 rounded-lg px-2.5 py-2 text-left font-medium md:py-1.5 ${
      on
        ? 'bg-white text-char shadow-[0_1px_0_rgba(0,0,0,0.05)] dark:bg-white/[0.1] dark:text-white'
        : 'text-black/80 hover:bg-black/[0.04] dark:text-white/75 dark:hover:bg-white/[0.06]'
    }`;
  const iconOf = (item) =>
    React.isValidElement(item.icon)
      ? React.cloneElement(item.icon, { className: 'h-4 w-4 shrink-0', weight: 'bold' })
      : null;

  const links = (
    <>
      {menuItems.map((item) => {
        const open = !!openMenus[item.id];
        const childActive = item.submenu?.some((s) => s.id === currentPage);
        return (
          <div key={item.id}>
            <button
              type="button"
              onClick={() => (item.submenu ? toggleMenu(item.id) : handlePage(item.id))}
              aria-expanded={item.submenu ? open : undefined}
              aria-current={currentPage === item.id ? 'page' : undefined}
              className={rowClass(currentPage === item.id)}
            >
              {iconOf(item)}
              <span className={`flex-1 ${childActive ? 'font-semibold' : ''}`}>{item.label}</span>
              {item.count && (
                <span className="rounded-full bg-yellow px-1.5 text-[11px] font-semibold text-char">
                  {item.count}
                </span>
              )}
              {item.submenu && (
                <ChevronDown
                  className={`h-3.5 w-3.5 shrink-0 opacity-60 transition-transform ${open ? 'rotate-180' : ''}`}
                />
              )}
            </button>
            {item.submenu && open && (
              <div className="mt-0.5 flex flex-col gap-0.5">
                {item.submenu.map((sub) => (
                  <button
                    key={sub.id}
                    type="button"
                    onClick={() => handlePage(sub.id)}
                    aria-current={currentPage === sub.id ? 'page' : undefined}
                    className={`${rowClass(currentPage === sub.id)} pl-9 text-[12px] font-normal`}
                  >
                    {sub.label}
                  </button>
                ))}
              </div>
            )}
          </div>
        );
      })}
    </>
  );

  const footer = (
    <div className="border-t border-black/10 p-3 text-[12px] text-black/60 dark:border-white/10 dark:text-white/55">
      {!isAdminDashboard && businessName && (
        <p className="truncate font-semibold text-black/80 dark:text-white/85">{businessName}</p>
      )}
      <p className="truncate">{user?.email}</p>
      <a
        href={isAdminDashboard ? '/' : '/shop'}
        target="_blank"
        rel="noreferrer"
        className="mt-2 flex items-center gap-1.5 font-medium text-black/80 hover:text-black dark:text-white/80 dark:hover:text-white"
      >
        <ExternalLink className="h-3.5 w-3.5" />{' '}
        {isAdminDashboard ? 'View website' : 'View storefront'}
      </a>
    </div>
  );

  // Phones / small tablets: slide-out drawer from the hamburger in the top bar.
  if (isMobile) {
    return (
      <>
        <div
          onClick={onMobileClose}
          aria-hidden="true"
          className={`fixed inset-0 z-50 bg-black/40 transition-opacity duration-300 ${mobileOpen ? 'opacity-100' : 'pointer-events-none opacity-0'}`}
        />
        <aside
          id="dashboard-nav"
          aria-label="Main navigation"
          inert={!mobileOpen ? true : undefined}
          className={`fixed inset-y-0 left-0 z-50 flex w-[260px] max-w-[85vw] flex-col bg-[#f3f4f3] text-[13px] shadow-xl transition-transform duration-300 ease-out dark:bg-[#0b1210] ${mobileOpen ? 'translate-x-0' : '-translate-x-full'}`}
        >
          <div className="flex h-12 shrink-0 items-center justify-between bg-moringa px-4 text-fufu dark:bg-[#071a14]">
            <span className="flex items-center gap-2 text-[15px] font-semibold tracking-[-0.04em]">
              <img src={assets.logomarkyellow} alt="" className="h-5 w-5" /> ChopNow{' '}
              <span className="font-normal text-fufu/60">
                {isAdminDashboard ? 'admin' : 'business'}
              </span>
            </span>
            <button
              type="button"
              onClick={onMobileClose}
              aria-label="Close menu"
              className="cursor-pointer rounded-md p-1 hover:bg-white/10"
            >
              <X className="h-[18px] w-[18px]" />
            </button>
          </div>
          <nav className="flex flex-1 flex-col gap-0.5 overflow-y-auto p-2" aria-label="Dashboard">
            {links}
          </nav>
          {footer}
        </aside>
      </>
    );
  }

  return (
    <aside
      id="dashboard-nav"
      aria-label="Main navigation"
      className="sticky top-12 flex h-[calc(100dvh-48px)] w-[220px] shrink-0 flex-col text-[13px]"
    >
      <nav className="flex flex-1 flex-col gap-0.5 overflow-y-auto p-2" aria-label="Dashboard">
        {links}
      </nav>
    </aside>
  );
};

export default Sidebar;
