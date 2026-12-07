import {
  Bell,
  ChevronDown,
  MenuIcon,
  Moon,
  Search,
  SlidersHorizontal,
  Sun,
  CircleUserRound,
  Settings,
  BadgeInfo,
  LogOut,
  X,
  Package,
  TrendingUp,
  AlertCircle,
  CheckCircle,
  Building2,
  Store,
  LayoutDashboard,
  ChartNoAxesCombined,
  FileText,
  Leaf,
  ShoppingBasket,
  Clock,
  Truck,
  List,
  Plus,
  Coins,
  User,
  Shield,
  Activity,
  Ban,
  MessageSquare,
  ShoppingCart,
  Star,
  Megaphone,
  PartyPopper,
} from '../../icons';
import React, { useState, useEffect, useRef } from 'react';
import { useNavigate } from 'react-router-dom';
import { useAdminMode } from '../../context/AdminModeContext';
import { useAppContext } from '../../../context/AppContext';
import { assets } from '../../../assets/assets';
import ConfirmationModal from '../ConfirmationModal';
import notificationService from '../../../services/notificationService';

const Header = ({ onMenuClick, onNavigateToSettings, onPageChange, isAdminDashboard = false }) => {
  const { toggleAdminMode } = useAdminMode();
  const { user, logout, availableRoles, switchRole } = useAppContext();
  const navigate = useNavigate();
  const [isDarkMode, setIsDarkMode] = useState(false);
  const [isProfileOpen, setIsProfileOpen] = useState(false);
  const [isNotificationOpen, setIsNotificationOpen] = useState(false);
  const [showLogoutModal, setShowLogoutModal] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const [isSearchOpen, setIsSearchOpen] = useState(false);
  const [searchResults, setSearchResults] = useState([]);
  const [notifications, setNotifications] = useState([]);
  const [unreadCount, setUnreadCount] = useState(0);
  const [notifLoading, setNotifLoading] = useState(false);
  const profileRef = useRef(null);
  const notificationRef = useRef(null);
  const searchRef = useRef(null);

  // Shop Admin searchable items
  const shopAdminSearchItems = [
    // Pages
    {
      id: 'dashboard',
      label: 'Dashboard',
      path: 'Pages',
      icon: 'LayoutDashboard',
      keywords: ['home', 'main', 'overview', 'welcome', 'start', 'summary', 'quick stats'],
    },
    // Analytics
    {
      id: 'overview',
      label: 'Analytics Overview',
      path: 'Analytics > Overview',
      icon: 'ChartNoAxesCombined',
      keywords: [
        'sales',
        'revenue',
        'stats',
        'metrics',
        'performance',
        'charts',
        'graphs',
        'data',
        'analytics',
        'today',
        'weekly',
        'monthly',
        'total sales',
        'order count',
      ],
    },
    {
      id: 'reports',
      label: 'Analytics Reports',
      path: 'Analytics > Reports',
      icon: 'FileText',
      keywords: [
        'revenue',
        'cost',
        'category',
        'peak hours',
        'fulfillment',
        'export',
        'download',
        'csv',
        'pdf',
        'breakdown',
        'analysis',
        'income',
        'expenses',
        'profit',
        'margin',
        'best selling',
        'top products',
      ],
    },
    {
      id: 'insights',
      label: 'Analytics Insights',
      path: 'Analytics > Insights',
      icon: 'TrendingUp',
      keywords: [
        'customer behavior',
        'conversion',
        'growth',
        'opportunities',
        'retention',
        'trends',
        'patterns',
        'recommendations',
        'suggestions',
        'improve',
        'optimize',
      ],
    },
    {
      id: 'impact',
      label: 'Analytics Impact',
      path: 'Analytics > Impact',
      icon: 'Leaf',
      keywords: [
        'meals rescued',
        'co2',
        'carbon',
        'water saved',
        'environmental',
        'ranking',
        'sustainability',
        'food waste',
        'green',
        'eco',
        'impact score',
        'saved meals',
      ],
    },
    // Orders
    {
      id: 'all-orders',
      label: 'All Orders',
      path: 'Orders > All Orders',
      icon: 'ShoppingBasket',
      keywords: [
        'view orders',
        'order list',
        'order management',
        'purchases',
        'transactions',
        'order history',
        'customer orders',
        'search order',
        'find order',
      ],
    },
    {
      id: 'pending-orders',
      label: 'Pending Orders',
      path: 'Orders > Pending',
      icon: 'Clock',
      keywords: [
        'awaiting',
        'processing',
        'new orders',
        'incoming',
        'waiting',
        'unconfirmed',
        'accept order',
        'confirm order',
      ],
    },
    {
      id: 'completed-orders',
      label: 'Completed Orders',
      path: 'Orders > Completed',
      icon: 'CheckCircle',
      keywords: [
        'fulfilled',
        'delivered',
        'finished',
        'done',
        'successful',
        'past orders',
        'order history',
      ],
    },
    {
      id: 'deliveries',
      label: 'Deliveries',
      path: 'Orders > Deliveries',
      icon: 'Truck',
      keywords: [
        'shipping',
        'delivery tracking',
        'dispatch',
        'rider',
        'in transit',
        'on the way',
        'track',
        'driver',
        'courier',
      ],
    },
    // Listings
    {
      id: 'all-listings',
      label: 'All Listings',
      path: 'Listings > All',
      icon: 'List',
      keywords: [
        'products',
        'inventory',
        'catalog',
        'items',
        'menu',
        'food items',
        'stock',
        'available',
        'active listings',
        'manage products',
      ],
    },
    {
      id: 'new-listing',
      label: 'New Listing',
      path: 'Listings > New',
      icon: 'Plus',
      keywords: [
        'add product',
        'create listing',
        'new item',
        'upload',
        'add food',
        'new product',
        'add menu item',
        'post',
        'sell',
      ],
    },
    // Finance
    {
      id: 'complaints',
      label: 'Problems reported',
      path: 'Problems',
      icon: 'AlertCircle',
      keywords: ['problems', 'complaints', 'disputes', 'issues', 'refund', 'missing item'],
    },
    {
      id: 'payouts',
      label: 'Payouts',
      path: 'Finance > Payouts',
      icon: 'Coins',
      keywords: [
        'payments',
        'bank',
        'mtn',
        'earnings',
        'payment settings',
        'withdrawal',
        'money',
        'funds',
        'balance',
        'transfer',
        'bank account',
        'mobile money',
        'airtel',
        'cashout',
        'get paid',
      ],
    },
    // Settings - Main
    {
      id: 'settings',
      label: 'Settings',
      path: 'Settings',
      icon: 'Settings',
      keywords: ['preferences', 'configuration', 'account', 'options', 'customize', 'setup'],
    },
    // Settings - Profile Tab
    {
      id: 'settings',
      label: 'Profile Settings',
      path: 'Settings > Profile',
      icon: 'CircleUserRound',
      tab: 'profile',
      keywords: [
        'edit profile',
        'profile picture',
        'avatar',
        'name',
        'email',
        'phone number',
        'contact info',
        'personal information',
        'update profile',
        'business name',
        'business logo',
        'tagline',
        'contact person',
      ],
    },
    // Settings - Business Tab (Shop Admin)
    {
      id: 'settings',
      label: 'Business Details',
      path: 'Settings > Business',
      icon: 'ReceiptText',
      tab: 'business',
      keywords: [
        'business hours',
        'opening hours',
        'closing time',
        'working hours',
        'schedule',
        'location',
        'address',
        'map',
        'physical address',
        'certificates',
        'license',
        'health certificate',
        'tax registration',
        'documents',
        'special hours',
        'holidays',
      ],
    },
    // Settings - Security Tab
    {
      id: 'settings',
      label: 'Security Settings',
      path: 'Settings > Security',
      icon: 'Shield',
      tab: 'security',
      keywords: [
        'two factor',
        'two-factor',
        '2fa',
        'authentication',
        'password',
        'change password',
        'reset password',
        'active sessions',
        'login activity',
        'logout all devices',
        'security',
        'protect account',
        'verification',
        'otp',
      ],
    },
    // Profile Menu Actions
    {
      id: 'profile',
      label: 'Edit Profile',
      path: 'Profile Menu > Edit Profile',
      icon: 'CircleUserRound',
      keywords: [
        'profile',
        'edit',
        'personal info',
        'update profile',
        'my profile',
        'account info',
      ],
      type: 'action',
      action: 'profile',
    },
    {
      id: 'security',
      label: 'Account Settings',
      path: 'Profile Menu > Settings',
      icon: 'Settings',
      keywords: ['security', 'password', 'account settings', 'privacy'],
      type: 'action',
      action: 'security',
    },
    {
      id: 'support',
      label: 'Support',
      path: 'Profile Menu > Support',
      icon: 'BadgeInfo',
      keywords: [
        'help',
        'assistance',
        'contact support',
        'customer service',
        'faq',
        'question',
        'issue',
        'problem',
      ],
      type: 'action',
      action: 'support',
    },
    {
      id: 'logout',
      label: 'Sign Out',
      path: 'Profile Menu > Sign Out',
      icon: 'LogOut',
      keywords: ['logout', 'sign out', 'exit', 'log out', 'leave', 'end session'],
      type: 'action',
      action: 'logout',
    },
    {
      id: 'dark-mode',
      label: 'Toggle Dark Mode',
      path: 'Header > Theme',
      icon: 'Moon',
      keywords: [
        'dark mode',
        'light mode',
        'theme',
        'appearance',
        'night mode',
        'display',
        'brightness',
        'color scheme',
      ],
      type: 'action',
      action: 'dark-mode',
    },
    {
      id: 'notifications',
      label: 'View Notifications',
      path: 'Header > Notifications',
      icon: 'Bell',
      keywords: ['notifications', 'alerts', 'updates', 'messages', 'inbox', 'new', 'unread'],
      type: 'action',
      action: 'notifications',
    },
    {
      id: 'switch-admin',
      label: 'Switch to Website Admin',
      path: 'Header > Admin Mode',
      icon: 'Building2',
      keywords: ['switch mode', 'admin mode', 'website admin', 'change mode', 'toggle admin'],
      type: 'action',
      action: 'switch-admin',
    },
    {
      id: 'storefront',
      label: 'View Storefront',
      path: 'Sidebar > Storefront',
      icon: 'Store',
      keywords: [
        'shop',
        'storefront',
        'view shop',
        'my store',
        'preview',
        'customer view',
        'public page',
      ],
      type: 'action',
      action: 'storefront',
    },
  ];

  // Website Admin searchable items
  const websiteAdminSearchItems = [
    // Pages
    {
      id: 'dashboard',
      label: 'Dashboard',
      path: 'Pages',
      icon: 'LayoutDashboard',
      keywords: [
        'home',
        'main',
        'overview',
        'welcome',
        'start',
        'summary',
        'quick stats',
        'platform overview',
      ],
    },
    // Analytics
    {
      id: 'overview',
      label: 'Analytics Overview',
      path: 'Analytics > Overview',
      icon: 'ChartNoAxesCombined',
      keywords: [
        'co2',
        'meals',
        'water',
        'vendor leaderboard',
        'environmental',
        'platform stats',
        'total users',
        'total vendors',
        'charts',
        'graphs',
        'data',
      ],
    },
    {
      id: 'reports',
      label: 'Analytics Reports',
      path: 'Analytics > Reports',
      icon: 'FileText',
      keywords: [
        'revenue',
        'expenses',
        'category',
        'peak hours',
        'fulfillment',
        'export',
        'download',
        'csv',
        'pdf',
        'breakdown',
        'income',
        'profit',
        'platform revenue',
        'commission',
      ],
    },
    {
      id: 'insights',
      label: 'Analytics Insights',
      path: 'Analytics > Insights',
      icon: 'TrendingUp',
      keywords: [
        'user growth',
        'vendor metrics',
        'regional',
        'demographics',
        'trends',
        'patterns',
        'analysis',
        'growth rate',
        'retention',
      ],
    },
    {
      id: 'live',
      label: 'Live View',
      path: 'Analytics > Live View',
      icon: 'Activity',
      keywords: [
        'live',
        'visitors',
        'who is online',
        'right now',
        'traffic',
        'visits',
        'history',
        'pages',
        'sessions',
        'devices',
        'countries',
      ],
    },
    {
      id: 'impact',
      label: 'Analytics Impact',
      path: 'Analytics > Impact',
      icon: 'Leaf',
      keywords: [
        'meals rescued',
        'co2',
        'carbon',
        'water saved',
        'environmental',
        'monthly impact',
        'sustainability',
        'food waste',
        'green',
        'eco',
        'platform impact',
      ],
    },
    // Users
    {
      id: 'all-users',
      label: 'All Users',
      path: 'Users > All Users',
      icon: 'User',
      keywords: [
        'customers',
        'user list',
        'accounts',
        'members',
        'registered users',
        'customer list',
        'search user',
        'find user',
        'user management',
      ],
    },
    {
      id: 'roles',
      label: 'Roles & Permissions',
      path: 'Users > Roles',
      icon: 'Shield',
      keywords: [
        'permissions',
        'access',
        'roles',
        'authorization',
        'admin roles',
        'user roles',
        'access control',
        'privileges',
        'restrict access',
      ],
    },
    {
      id: 'activity',
      label: 'User Activity',
      path: 'Users > Activity',
      icon: 'Activity',
      keywords: [
        'logs',
        'activity log',
        'user behavior',
        'tracking',
        'audit log',
        'history',
        'actions',
        'user actions',
        'recent activity',
      ],
    },
    // Vendors
    {
      id: 'all-vendors',
      label: 'All Vendors',
      path: 'Vendors > All Vendors',
      icon: 'Store',
      keywords: [
        'shops',
        'merchants',
        'sellers',
        'vendor list',
        'pending',
        'active',
        'suspended',
        'all shops',
        'vendor management',
        'search vendor',
        'find vendor',
      ],
    },
    {
      id: 'vendor-approval',
      label: 'Vendor Approval',
      path: 'Vendors > Approval',
      icon: 'CheckCircle',
      keywords: [
        'awaiting approval',
        'pending',
        'verification',
        'approve vendors',
        'new vendors',
        'review vendors',
        'accept vendor',
        'reject vendor',
        'onboarding',
      ],
    },
    // Disputes
    {
      id: 'refunds',
      label: 'Refund Requests',
      path: 'Disputes > Refunds',
      icon: 'AlertCircle',
      keywords: [
        'disputes',
        'refunds',
        'money back',
        'returns',
        'refund request',
        'customer refund',
        'cancel order',
        'chargeback',
        'reimburse',
      ],
    },
    {
      id: 'complaints',
      label: 'Customer Complaints',
      path: 'Disputes > Complaints',
      icon: 'MessageSquare',
      keywords: [
        'complaints',
        'issues',
        'problems',
        'customer service',
        'report',
        'feedback',
        'negative review',
        'bad experience',
        'resolve issue',
      ],
    },
    // Finance
    {
      id: 'payouts',
      label: 'Payouts',
      path: 'Finance > Payouts',
      icon: 'Coins',
      keywords: [
        'payments',
        'bank',
        'mtn',
        'vendor payouts',
        'release payout',
        'pay vendors',
        'withdrawal',
        'transfer',
        'mobile money',
        'airtel',
        'funds',
        'balance',
        'pending payouts',
      ],
    },
    // Settings - Main
    {
      id: 'settings',
      label: 'Settings',
      path: 'Settings',
      icon: 'Settings',
      keywords: ['preferences', 'configuration', 'account', 'options', 'customize', 'setup'],
    },
    // Settings - Profile Tab
    {
      id: 'settings',
      label: 'Profile Settings',
      path: 'Settings > Profile',
      icon: 'CircleUserRound',
      tab: 'profile',
      keywords: [
        'edit profile',
        'profile picture',
        'avatar',
        'name',
        'email',
        'phone number',
        'contact info',
        'personal information',
        'update profile',
        'admin profile',
      ],
    },
    // Settings - Security Tab
    {
      id: 'settings',
      label: 'Security Settings',
      path: 'Settings > Security',
      icon: 'Shield',
      tab: 'security',
      keywords: [
        'two factor',
        'two-factor',
        '2fa',
        'authentication',
        'password',
        'change password',
        'reset password',
        'active sessions',
        'login activity',
        'logout all devices',
        'security',
        'protect account',
        'verification',
        'otp',
      ],
    },
    // Profile Menu Actions
    {
      id: 'profile',
      label: 'Edit Profile',
      path: 'Profile Menu > Edit Profile',
      icon: 'CircleUserRound',
      keywords: [
        'profile',
        'edit',
        'personal info',
        'update profile',
        'my profile',
        'account info',
      ],
      type: 'action',
      action: 'profile',
    },
    {
      id: 'security',
      label: 'Account Settings',
      path: 'Profile Menu > Settings',
      icon: 'Settings',
      keywords: ['security', 'password', 'account settings', 'privacy'],
      type: 'action',
      action: 'security',
    },
    {
      id: 'support',
      label: 'Support',
      path: 'Profile Menu > Support',
      icon: 'BadgeInfo',
      keywords: [
        'help',
        'assistance',
        'contact support',
        'customer service',
        'faq',
        'question',
        'issue',
        'problem',
      ],
      type: 'action',
      action: 'support',
    },
    {
      id: 'logout',
      label: 'Sign Out',
      path: 'Profile Menu > Sign Out',
      icon: 'LogOut',
      keywords: ['logout', 'sign out', 'exit', 'log out', 'leave', 'end session'],
      type: 'action',
      action: 'logout',
    },
    {
      id: 'dark-mode',
      label: 'Toggle Dark Mode',
      path: 'Header > Theme',
      icon: 'Moon',
      keywords: [
        'dark mode',
        'light mode',
        'theme',
        'appearance',
        'night mode',
        'display',
        'brightness',
        'color scheme',
      ],
      type: 'action',
      action: 'dark-mode',
    },
    {
      id: 'notifications',
      label: 'View Notifications',
      path: 'Header > Notifications',
      icon: 'Bell',
      keywords: ['notifications', 'alerts', 'updates', 'messages', 'inbox', 'new', 'unread'],
      type: 'action',
      action: 'notifications',
    },
    {
      id: 'switch-admin',
      label: 'Switch to Shop Admin',
      path: 'Header > Admin Mode',
      icon: 'Store',
      keywords: [
        'switch mode',
        'admin mode',
        'shop admin',
        'change mode',
        'toggle admin',
        'vendor mode',
      ],
      type: 'action',
      action: 'switch-admin',
    },
  ];

  // Get current search items based on dashboard type

  // Get current search items based on dashboard type
  // For admin dashboard (/admin), always use website admin search items
  // For vendor dashboard (/dashboard), use shop admin search items
  const baseSearchItems = isAdminDashboard ? websiteAdminSearchItems : shopAdminSearchItems;
  // Filter out admin mode toggle for dedicated dashboards
  const currentSearchItems = baseSearchItems.filter((item) => item.action !== 'switch-admin');

  // Map backend notification type to icon config
  const getNotifIconConfig = (type) => {
    switch (type) {
      case 'order_confirmed':
      case 'order_ready':
      case 'order_completed':
        return {
          icon: CheckCircle,
          iconBg: 'bg-green-100 dark:bg-green-900/30',
          iconColor: 'text-green-600 dark:text-green-400',
        };
      case 'order_cancelled':
        return {
          icon: AlertCircle,
          iconBg: 'bg-red-100 dark:bg-red-900/30',
          iconColor: 'text-red-600 dark:text-red-400',
        };
      case 'new_order':
      case 'order_status_changed':
        return {
          icon: Package,
          iconBg: 'bg-orange-100 dark:bg-orange-900/30',
          iconColor: 'text-orange-600 dark:text-orange-400',
        };
      case 'order_out_for_delivery':
      case 'delivery_assigned':
      case 'delivery_completed':
        return {
          icon: Truck,
          iconBg: 'bg-blue-100 dark:bg-blue-900/30',
          iconColor: 'text-blue-600 dark:text-blue-400',
        };
      case 'new_review':
      case 'review_response':
        return {
          icon: Star,
          iconBg: 'bg-yellow-100 dark:bg-yellow-900/30',
          iconColor: 'text-yellow-600 dark:text-yellow-400',
        };
      case 'impact_milestone':
        return {
          icon: PartyPopper,
          iconBg: 'bg-emerald-100 dark:bg-emerald-900/30',
          iconColor: 'text-emerald-600 dark:text-emerald-400',
        };
      case 'promotion':
        return {
          icon: Megaphone,
          iconBg: 'bg-purple-100 dark:bg-purple-900/30',
          iconColor: 'text-purple-600 dark:text-purple-400',
        };
      default:
        return {
          icon: Bell,
          iconBg: 'bg-slate-100 dark:bg-slate-700',
          iconColor: 'text-slate-600 dark:text-slate-400',
        };
    }
  };

  const formatNotifTime = (dateString) => {
    if (!dateString) return '';
    const date = new Date(dateString);
    const now = new Date();
    const diffMs = now - date;
    const diffMins = Math.floor(diffMs / 60000);
    const diffHours = Math.floor(diffMs / 3600000);
    const diffDays = Math.floor(diffMs / 86400000);
    if (diffMins < 1) return 'Just now';
    if (diffMins < 60) return `${diffMins}m ago`;
    if (diffHours < 24) return `${diffHours}h ago`;
    if (diffDays < 7) return `${diffDays}d ago`;
    return date.toLocaleDateString('en-US', { month: 'short', day: 'numeric' });
  };

  const fetchNotifications = async () => {
    try {
      setNotifLoading(true);
      const data = await notificationService.getNotifications({ limit: 8 });
      setNotifications(data.notifications || []);
      setUnreadCount(data.unreadCount || 0);
    } catch (error) {
      console.error('Failed to fetch notifications:', error);
    } finally {
      setNotifLoading(false);
    }
  };

  const handleMarkNotifRead = async (notifId) => {
    try {
      await notificationService.markAsRead(notifId);
      setNotifications((prev) => prev.map((n) => (n._id === notifId ? { ...n, read: true } : n)));
      setUnreadCount((prev) => Math.max(0, prev - 1));
    } catch (error) {
      console.error('Failed to mark notification as read:', error);
    }
  };

  const handleMarkAllRead = async () => {
    try {
      await notificationService.markAllAsRead();
      setNotifications((prev) => prev.map((n) => ({ ...n, read: true })));
      setUnreadCount(0);
    } catch (error) {
      console.error('Failed to mark all as read:', error);
    }
  };

  // Fetch real notifications on mount
  useEffect(() => {
    fetchNotifications();
  }, []);

  // Check for saved theme preference or default to light mode
  // eslint-disable-next-line react-hooks/set-state-in-effect
  useEffect(() => {
    const savedTheme = localStorage.getItem('theme');
    const isDark =
      savedTheme === 'dark' ||
      (!savedTheme && window.matchMedia('(prefers-color-scheme: dark)').matches);
    setIsDarkMode(isDark);
    if (isDark) {
      document.documentElement.classList.add('dark');
    } else {
      document.documentElement.classList.remove('dark');
    }
  }, []);

  const toggleDarkMode = () => {
    const newDarkMode = !isDarkMode;
    setIsDarkMode(newDarkMode);

    if (newDarkMode) {
      document.documentElement.classList.add('dark');
      localStorage.setItem('theme', 'dark');
    } else {
      document.documentElement.classList.remove('dark');
      localStorage.setItem('theme', 'light');
    }
  };

  // Close dropdowns when clicking outside
  useEffect(() => {
    const handleClickOutside = (event) => {
      if (profileRef.current && !profileRef.current.contains(event.target)) {
        setIsProfileOpen(false);
      }
      if (notificationRef.current && !notificationRef.current.contains(event.target)) {
        setIsNotificationOpen(false);
      }
      if (searchRef.current && !searchRef.current.contains(event.target)) {
        setIsSearchOpen(false);
      }
    };

    document.addEventListener('mousedown', handleClickOutside);
    return () => {
      document.removeEventListener('mousedown', handleClickOutside);
    };
  }, []);

  // Handle search input change
  const handleSearchChange = (e) => {
    const query = e.target.value;
    setSearchQuery(query);

    if (query.trim().length > 0) {
      setIsSearchOpen(true);
      // Filter search items based on query - search in label, path, and keywords
      const filtered = currentSearchItems.filter((item) => {
        const searchText = query.toLowerCase();
        return (
          item.label.toLowerCase().includes(searchText) ||
          item.path.toLowerCase().includes(searchText) ||
          (item.keywords && item.keywords.some((keyword) => keyword.includes(searchText)))
        );
      });
      setSearchResults(filtered);
    } else {
      setIsSearchOpen(false);
      setSearchResults([]);
    }
  };

  // Handle search result click
  const handleSearchResultClick = (item) => {
    // Handle different action types
    if (item.type === 'action') {
      // Close search modal first for actions
      setSearchQuery('');
      setIsSearchOpen(false);
      setSearchResults([]);

      switch (item.action) {
        case 'logout':
          setShowLogoutModal(true);
          break;
        case 'dark-mode':
          toggleDarkMode();
          break;
        case 'notifications':
          setIsNotificationOpen(true);
          break;
        case 'switch-admin':
          toggleAdminMode();
          break;
        case 'profile':
          handleEditProfile();
          break;
        case 'security':
          handleAccountSettings();
          break;
        case 'support':
          window.open('/contact-us', '_blank');
          break;
        case 'storefront':
          window.open('/shop', '_blank');
          break;
        default:
          break;
      }
    } else {
      // Navigate to page - call the function first
      const pageId = item.id;

      // Close modal
      setSearchQuery('');
      setIsSearchOpen(false);
      setSearchResults([]);

      // Navigate using the page change function
      if (onPageChange) {
        onPageChange(pageId);
      }
    }
  };

  // Close search when pressing Escape
  useEffect(() => {
    const handleEscape = (e) => {
      if (e.key === 'Escape' && isSearchOpen) {
        setIsSearchOpen(false);
        setSearchQuery('');
        setSearchResults([]);
      }
    };

    document.addEventListener('keydown', handleEscape);
    return () => {
      document.removeEventListener('keydown', handleEscape);
    };
  }, [isSearchOpen]);

  const handleEditProfile = () => {
    setIsProfileOpen(false);
    onNavigateToSettings('profile');
  };

  const handleAccountSettings = () => {
    setIsProfileOpen(false);
    onNavigateToSettings('security');
  };

  const handleSignOut = () => {
    setIsProfileOpen(false);
    setShowLogoutModal(true);
  };

  const handleConfirmLogout = () => {
    setShowLogoutModal(false);
    logout();
    navigate('/login');
  };

  const menuRow =
    'flex w-full cursor-pointer items-center gap-2.5 rounded-lg px-2.5 py-2 text-left hover:bg-black/[0.04] dark:hover:bg-white/[0.06]';

  return (
    <>
      <header className="sticky top-0 z-40 flex h-12 shrink-0 items-center justify-between gap-3 bg-moringa px-3 text-white sm:px-4 dark:bg-[#071a14]">
        {/* Left: menu (phones/tablets), brand */}
        <span className="flex shrink-0 items-center gap-2 text-[15px] font-semibold tracking-[-0.04em]">
          <button
            type="button"
            onClick={onMenuClick}
            aria-label="Open menu"
            aria-controls="dashboard-nav"
            className="-ml-1 mr-1 rounded-md p-1.5 text-white/80 hover:bg-white/10 hover:text-white cursor-pointer lg:hidden"
          >
            <MenuIcon size={20} />
          </button>
          <img src={assets.logomarkyellow} alt="" className="h-5 w-5" />
          ChopNow{' '}
          <span className="font-normal text-white/55">
            {isAdminDashboard ? 'admin' : 'business'}
          </span>
        </span>

        {/* Middle: search (same index and results as before) */}
        <div className="relative hidden max-w-[420px] flex-1 sm:block" ref={searchRef}>
          <Search className="pointer-events-none absolute left-2.5 top-1/2 h-4 w-4 -translate-y-1/2 text-white/55" />
          <input
            type="text"
            placeholder="Search or type command..."
            aria-label="Search the dashboard"
            value={searchQuery}
            onChange={handleSearchChange}
            onFocus={() => {
              if (searchQuery.trim().length > 0) {
                setIsSearchOpen(true);
              }
            }}
            className="h-8 w-full rounded-lg border border-white/15 bg-white/10 pl-8 pr-8 text-[13px] text-white placeholder:text-white/55 focus:border-white/30 focus:bg-white/15 focus:outline-none"
          />
          {searchQuery && (
            <button
              type="button"
              aria-label="Clear search"
              onClick={() => {
                setSearchQuery('');
                setIsSearchOpen(false);
                setSearchResults([]);
              }}
              className="absolute right-1.5 top-1/2 -translate-y-1/2 cursor-pointer rounded p-1 text-white/60 hover:text-white"
            >
              <X className="h-3.5 w-3.5" />
            </button>
          )}
        </div>

        {/* Right */}
        <div className="flex shrink-0 items-center gap-1 text-[12px] sm:gap-2">
          <button
            type="button"
            onClick={() => setIsSearchOpen(true)}
            aria-label="Search"
            className="rounded-md p-1.5 text-white/80 hover:bg-white/10 hover:text-white cursor-pointer sm:hidden"
          >
            <Search className="h-[18px] w-[18px]" />
          </button>

          {/* Shop as Buyer - only if the user also has the consumer role */}
          {availableRoles && availableRoles.includes('consumer') && (
            <button
              type="button"
              onClick={async () => {
                try {
                  await switchRole('consumer');
                  navigate('/shop');
                } catch (error) {
                  console.error('Failed to switch role:', error);
                }
              }}
              className="hidden cursor-pointer items-center gap-1.5 rounded-md px-2 py-1.5 text-white/80 hover:bg-white/10 hover:text-white lg:flex"
            >
              <ShoppingCart className="h-4 w-4" /> Shop as Buyer
            </button>
          )}

          <a
            href={isAdminDashboard ? '/' : '/shop'}
            target="_blank"
            rel="noreferrer"
            className="hidden items-center gap-1.5 rounded-md px-2 py-1.5 text-white/80 hover:bg-white/10 hover:text-white md:flex"
          >
            <Store className="h-4 w-4" /> {isAdminDashboard ? 'View website' : 'View store'}
          </a>

          <button
            type="button"
            onClick={toggleDarkMode}
            aria-label={isDarkMode ? 'Switch to light mode' : 'Switch to dark mode'}
            className="rounded-md p-1.5 text-white/80 hover:bg-white/10 hover:text-white cursor-pointer"
          >
            {isDarkMode ? (
              <Sun className="h-[18px] w-[18px]" />
            ) : (
              <Moon className="h-[18px] w-[18px]" />
            )}
          </button>

          {/* Notifications */}
          <div className="relative" ref={notificationRef}>
            <button
              type="button"
              onClick={() => {
                setIsNotificationOpen(!isNotificationOpen);
                if (!isNotificationOpen) fetchNotifications();
              }}
              aria-label={
                unreadCount > 0 ? `Notifications, ${unreadCount} unread` : 'Notifications'
              }
              className="relative rounded-md p-1.5 text-white/80 hover:bg-white/10 hover:text-white cursor-pointer"
            >
              <Bell className="h-[18px] w-[18px]" />
              {unreadCount > 0 && (
                <span className="absolute right-0.5 top-0.5 h-2 w-2 rounded-full bg-yellow ring-2 ring-moringa dark:ring-[#071a14]" />
              )}
            </button>

            {isNotificationOpen && (
              <div className="fixed inset-x-3 top-14 max-h-[80dvh] overflow-y-auto sm:absolute sm:inset-x-auto sm:right-0 sm:top-full sm:mt-2 sm:max-h-none sm:overflow-visible rounded-xl border border-black/[0.08] bg-white text-[13px] text-char shadow-xl dark:border-white/[0.1] dark:bg-[#131c19] dark:text-white z-9999 sm:w-[340px]">
                <div className="flex items-center justify-between border-b border-black/[0.06] px-4 py-2.5 dark:border-white/[0.08]">
                  <h3 className="flex items-center gap-2 text-[13px] font-semibold">
                    Notifications
                    {unreadCount > 0 && (
                      <span className="rounded-full bg-yellow px-1.5 text-[11px] font-semibold text-char">
                        {unreadCount}
                      </span>
                    )}
                  </h3>
                  <div className="flex items-center gap-1">
                    {unreadCount > 0 && (
                      <button
                        type="button"
                        onClick={handleMarkAllRead}
                        className="min-h-9 cursor-pointer px-2 text-[12px] font-medium text-moringa hover:underline dark:text-[#B9E07A]"
                      >
                        Mark all read
                      </button>
                    )}
                    <button
                      type="button"
                      onClick={() => setIsNotificationOpen(false)}
                      aria-label="Close notifications"
                      className="cursor-pointer rounded-md p-2 hover:bg-black/[0.04] dark:hover:bg-white/[0.06]"
                    >
                      <X className="h-4 w-4 opacity-60" />
                    </button>
                  </div>
                </div>

                <div className="max-h-80 overflow-y-auto">
                  {notifLoading ? (
                    <div className="flex items-center justify-center py-8">
                      <div className="h-5 w-5 animate-spin rounded-full border-2 border-moringa border-t-transparent dark:border-white dark:border-t-transparent" />
                    </div>
                  ) : notifications.length === 0 ? (
                    <div className="flex flex-col items-center justify-center px-4 py-8 text-center">
                      <Bell className="mb-2 h-8 w-8 opacity-25" />
                      <p className="text-black/55 dark:text-white/55">No notifications yet</p>
                    </div>
                  ) : (
                    notifications.map((notif) => {
                      const { icon: Icon, iconBg, iconColor } = getNotifIconConfig(notif.type);
                      return (
                        <div
                          key={notif._id}
                          onClick={() => {
                            if (!notif.read) handleMarkNotifRead(notif._id);
                          }}
                          className={`cursor-pointer border-b border-black/[0.05] px-4 py-3 last:border-0 hover:bg-black/[0.03] dark:border-white/[0.06] dark:hover:bg-white/[0.04] ${
                            !notif.read ? 'bg-yellow/10' : ''
                          }`}
                        >
                          <div className="flex items-start gap-3">
                            <div className={`relative shrink-0 rounded-full p-2 ${iconBg}`}>
                              <Icon className={`h-4 w-4 ${iconColor}`} />
                              {!notif.read && (
                                <span className="absolute -right-0.5 -top-0.5 h-2 w-2 rounded-full bg-pepper" />
                              )}
                            </div>
                            <div className="min-w-0 flex-1">
                              <p
                                className={`truncate ${!notif.read ? 'font-semibold' : 'font-medium'}`}
                              >
                                {notif.title}
                              </p>
                              <p className="mt-0.5 line-clamp-2 text-[12px] text-black/60 dark:text-white/60">
                                {notif.message}
                              </p>
                              <p className="mt-1 text-[11px] text-black/45 dark:text-white/45">
                                {formatNotifTime(notif.createdAt)}
                              </p>
                            </div>
                          </div>
                        </div>
                      );
                    })
                  )}
                </div>

                <div className="border-t border-black/[0.06] p-2 dark:border-white/[0.08]">
                  <button
                    type="button"
                    onClick={() => {
                      setIsNotificationOpen(false);
                      if (onPageChange) onPageChange('notifications');
                    }}
                    className="w-full cursor-pointer rounded-lg py-2 text-center font-medium hover:bg-black/[0.04] dark:hover:bg-white/[0.06]"
                  >
                    View all notifications
                  </button>
                </div>
              </div>
            )}
          </div>

          {/* Account */}
          <div className="relative" ref={profileRef}>
            <button
              type="button"
              onClick={() => setIsProfileOpen(!isProfileOpen)}
              aria-label="Account menu"
              aria-expanded={isProfileOpen}
              className="ml-1 flex min-h-9 cursor-pointer items-center gap-2 rounded-md py-1 pl-1 pr-1.5 hover:bg-white/10"
            >
              <img
                src={
                  user?.avatar ||
                  `https://api.dicebear.com/7.x/avataaars/svg?seed=${user?.email || 'default'}`
                }
                alt=""
                className="h-7 w-7 shrink-0 rounded-full bg-white/15 object-cover"
              />
              <span className="hidden max-w-[120px] truncate text-white/85 md:block">
                {user?.firstName || 'User'}
              </span>
              <ChevronDown
                className={`hidden h-3.5 w-3.5 shrink-0 text-white/60 transition-transform md:block ${isProfileOpen ? 'rotate-180' : ''}`}
              />
            </button>

            {isProfileOpen && (
              <div className="fixed inset-x-3 top-14 max-h-[80dvh] overflow-y-auto sm:absolute sm:inset-x-auto sm:right-0 sm:top-full sm:mt-2 sm:max-h-none sm:overflow-visible rounded-xl border border-black/[0.08] bg-white text-[13px] text-char shadow-xl dark:border-white/[0.1] dark:bg-[#131c19] dark:text-white z-9999 p-1.5 sm:w-64">
                <div className="border-b border-black/[0.06] px-2.5 pb-2.5 pt-1.5 dark:border-white/[0.08]">
                  <p className="font-semibold">
                    {user?.firstName} {user?.lastName}
                  </p>
                  <p className="mt-0.5 truncate text-[12px] text-black/55 dark:text-white/55">
                    {user?.email}
                  </p>
                  <p className="mt-1 text-[11px] font-medium uppercase tracking-wide text-black/45 dark:text-white/45">
                    {user?.activeRole === 'admin'
                      ? 'Administrator'
                      : user?.activeRole === 'business_owner'
                        ? 'Vendor'
                        : 'Member'}
                  </p>
                </div>
                <div className="py-1">
                  <button type="button" onClick={handleEditProfile} className={menuRow}>
                    <CircleUserRound className="h-4 w-4 opacity-70" /> Edit Profile
                  </button>
                  <button type="button" onClick={handleAccountSettings} className={menuRow}>
                    <Settings className="h-4 w-4 opacity-70" /> Account Settings
                  </button>
                  {!isAdminDashboard && (
                    <a href="/contact-us" target="_blank" rel="noreferrer" className={menuRow}>
                      <BadgeInfo className="h-4 w-4 opacity-70" /> Help & support
                    </a>
                  )}
                </div>
                <div className="border-t border-black/[0.06] pt-1 dark:border-white/[0.08]">
                  <button
                    type="button"
                    onClick={handleSignOut}
                    className={`${menuRow} font-medium text-red-700 dark:text-red-400`}
                  >
                    <LogOut className="h-4 w-4" /> Sign Out
                  </button>
                </div>
              </div>
            )}
          </div>
        </div>

        {/* Logout Confirmation Modal */}
        <ConfirmationModal
          isOpen={showLogoutModal}
          onClose={() => setShowLogoutModal(false)}
          onConfirm={handleConfirmLogout}
          type="logout"
          title="Sign Out?"
          message="Do you really want to sign out from your account?"
        />
      </header>

      {/* Search Results Overlay and Modal */}
      {isSearchOpen && (
        <>
          {/* Dark Overlay */}
          <div
            className="fixed inset-0 bg-black/50 backdrop-blur-sm z-9998"
            onMouseDown={() => {
              setIsSearchOpen(false);
              setSearchQuery('');
              setSearchResults([]);
            }}
          />

          {/* Search Results Modal */}
          <div
            className="fixed top-16 left-1/2 transform -translate-x-1/2 w-full max-w-2xl z-9999"
            onMouseDown={(e) => e.stopPropagation()}
          >
            <div className="bg-white dark:bg-[#131c19] rounded-xl shadow-2xl border border-black/[0.08] dark:border-white/[0.1] overflow-hidden mx-4 text-[13px]">
              {/* Search Input in Modal */}
              <div className="px-6 py-4 border-b border-black/[0.06] dark:border-white/[0.08]">
                <div className="relative">
                  <Search className="w-5 h-5 absolute left-3 top-1/2 transform -translate-y-1/2 text-slate-600 dark:text-slate-400" />
                  <input
                    type="text"
                    placeholder="Search or type command..."
                    value={searchQuery}
                    onChange={handleSearchChange}
                    autoFocus
                    className="w-full pl-10 pr-10 py-3 bg-[#f3f4f3] dark:bg-[#0b1210] border border-black/[0.08] dark:border-white/[0.1] rounded-lg text-char dark:text-white placeholder:text-black/45 dark:placeholder:text-white/45 focus:outline-none focus:ring-2 focus:ring-moringa/40 transition-all"
                  />
                  {searchQuery && (
                    <button
                      onClick={() => {
                        setSearchQuery('');
                        setSearchResults([]);
                      }}
                      className="absolute right-3 top-1/2 transform -translate-y-1/2 p-1.5 text-slate-400 hover:text-slate-600 dark:hover:text-slate-300 hover:bg-slate-200 dark:hover:bg-slate-700 rounded-lg transition-colors"
                    >
                      <X className="w-4 h-4" />
                    </button>
                  )}
                </div>
              </div>

              {/* Header */}
              <div className="px-6 py-3 border-b border-black/[0.06] dark:border-white/[0.08] bg-[#f7f8f7] dark:bg-white/[0.03]">
                <div className="flex items-center justify-between">
                  <h3 className="text-sm font-semibold text-slate-600 dark:text-slate-400">
                    {searchResults.length > 0 ? (
                      <>
                        {searchResults.length} {searchResults.length === 1 ? 'result' : 'results'}{' '}
                        found
                      </>
                    ) : (
                      'No results'
                    )}
                  </h3>
                  <button
                    onClick={() => {
                      setIsSearchOpen(false);
                      setSearchQuery('');
                      setSearchResults([]);
                    }}
                    className="p-1.5 rounded-lg hover:bg-slate-200 dark:hover:bg-slate-700 transition-colors"
                  >
                    <X className="w-4 h-4 text-slate-500 dark:text-slate-400" />
                  </button>
                </div>
              </div>

              {/* Results List */}
              <div className="max-h-96 overflow-y-auto">
                {searchResults.length > 0 ? (
                  <div className="py-2">
                    {searchResults.map((item) => {
                      const IconComponent = {
                        LayoutDashboard,
                        ChartNoAxesCombined,
                        FileText,
                        TrendingUp,
                        Leaf,
                        ShoppingBasket,
                        Clock,
                        CheckCircle,
                        Truck,
                        List,
                        Plus,
                        Coins,
                        Settings,
                        User,
                        Shield,
                        Activity,
                        Store,
                        Ban,
                        AlertCircle,
                        MessageSquare,
                        CircleUserRound,
                        BadgeInfo,
                        LogOut,
                        Moon,
                        Bell,
                        Building2,
                      }[item.icon];

                      return (
                        <div
                          key={item.id}
                          role="button"
                          tabIndex={0}
                          onMouseDown={(e) => {
                            e.preventDefault();
                            e.stopPropagation();

                            // Handle different action types
                            if (item.type === 'action') {
                              setSearchQuery('');
                              setIsSearchOpen(false);
                              setSearchResults([]);

                              switch (item.action) {
                                case 'logout':
                                  setShowLogoutModal(true);
                                  break;
                                case 'dark-mode':
                                  toggleDarkMode();
                                  break;
                                case 'notifications':
                                  setIsNotificationOpen(true);
                                  break;
                                case 'switch-admin':
                                  toggleAdminMode();
                                  break;
                                case 'profile':
                                  handleEditProfile();
                                  break;
                                case 'security':
                                  handleAccountSettings();
                                  break;
                                case 'storefront':
                                  window.open('/shop', '_blank');
                                  break;
                                case 'support':
                                  window.open('/contact-us', '_blank');
                                  break;
                                default:
                                  break;
                              }
                            } else {
                              // Navigate to page
                              const pageId = item.id;
                              const tabId = item.tab;

                              // Check if this is a settings tab navigation
                              if (tabId && onNavigateToSettings) {
                                // Navigate to specific settings tab
                                onNavigateToSettings(tabId);
                              } else if (onPageChange) {
                                // Navigate to regular page
                                onPageChange(pageId);
                              }

                              // Then close modal
                              setSearchQuery('');
                              setIsSearchOpen(false);
                              setSearchResults([]);
                            }
                          }}
                          className="w-full px-6 py-3 flex items-center space-x-4 hover:bg-black/[0.03] dark:hover:bg-white/[0.05] transition-colors text-left border-b border-black/[0.05] dark:border-white/[0.08] last:border-0 cursor-pointer"
                        >
                          <div className="p-2 bg-moringa/10 dark:bg-white/[0.08] rounded-lg shrink-0">
                            {IconComponent && (
                              <IconComponent className="w-4 h-4 text-moringa dark:text-[#B9E07A]" />
                            )}
                          </div>
                          <div className="flex-1 min-w-0">
                            <p className="text-sm font-medium text-char dark:text-white truncate">
                              {item.label}
                            </p>
                            <p className="text-xs text-slate-500 dark:text-slate-400 truncate">
                              {item.path}
                            </p>
                          </div>
                          <ChevronDown className="w-4 h-4 text-slate-400 -rotate-90 shrink-0" />
                        </div>
                      );
                    })}
                  </div>
                ) : (
                  <div className="py-12 px-6 text-center">
                    <Search className="w-12 h-12 text-slate-300 dark:text-slate-600 mx-auto mb-3" />
                    <p className="text-sm font-medium text-slate-600 dark:text-slate-400">
                      No results found for "{searchQuery}"
                    </p>
                    <p className="text-xs text-slate-500 dark:text-slate-500 mt-1">
                      Try searching with different keywords
                    </p>
                  </div>
                )}
              </div>

              {/* Footer Hint */}
              {searchResults.length > 0 && (
                <div className="px-6 py-3 bg-[#f7f8f7] dark:bg-white/[0.03] border-t border-black/[0.06] dark:border-white/[0.08]">
                  <div className="flex items-center justify-between text-xs text-slate-500 dark:text-slate-400">
                    <span>Press ESC to close</span>
                    <span className="flex items-center gap-1">
                      <kbd className="px-2 py-1 bg-white dark:bg-slate-800 border border-black/[0.06] dark:border-slate-600 rounded text-xs">
                        ↑
                      </kbd>
                      <kbd className="px-2 py-1 bg-white dark:bg-slate-800 border border-black/[0.06] dark:border-slate-600 rounded text-xs">
                        ↓
                      </kbd>
                      <span className="ml-1">to navigate</span>
                    </span>
                  </div>
                </div>
              )}
            </div>
          </div>
        </>
      )}
    </>
  );
};

export default Header;
