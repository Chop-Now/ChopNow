/**
 * Admin icons: Phosphor (the icon set of the Gameroo admin this dashboard follows),
 * exported under the lucide-react names the admin pages already use, so a page
 * switches by changing one import line: `from 'lucide-react'` -> `from '../icons'`.
 *
 * Lucide-style props keep working: className sizes the icon (w-4 h-4 ...), `size`
 * sets it directly, and `fill` other than 'none' picks Phosphor's filled weight.
 * `strokeWidth` maps to Phosphor weights (thin / regular / bold).
 */
import React from 'react';
import {
  ArchiveIcon as PhArchive,
  ArrowBendUpLeftIcon as PhArrowBendUpLeft,
  ArrowClockwiseIcon as PhArrowClockwise,
  ArrowDownRightIcon as PhArrowDownRight,
  ArrowSquareOutIcon as PhArrowSquareOut,
  ArrowUpRightIcon as PhArrowUpRight,
  ArrowsClockwiseIcon as PhArrowsClockwise,
  ArrowsDownUpIcon as PhArrowsDownUp,
  ArrowsOutIcon as PhArrowsOut,
  BasketIcon as PhBasket,
  BellIcon as PhBell,
  BicycleIcon as PhBicycle,
  BuildingsIcon as PhBuildings,
  CalendarBlankIcon as PhCalendarBlank,
  CameraIcon as PhCamera,
  CarIcon as PhCar,
  CaretDownIcon as PhCaretDown,
  CaretLeftIcon as PhCaretLeft,
  CaretRightIcon as PhCaretRight,
  ChartBarIcon as PhChartBar,
  ChartLineUpIcon as PhChartLineUp,
  ChartPieIcon as PhChartPie,
  ChatCenteredTextIcon as PhChatCenteredText,
  ChatTextIcon as PhChatText,
  CheckIcon as PhCheck,
  CheckCircleIcon as PhCheckCircle,
  CheckSquareIcon as PhCheckSquare,
  ChecksIcon as PhChecks,
  CircleNotchIcon as PhCircleNotch,
  ClipboardTextIcon as PhClipboardText,
  ClockIcon as PhClock,
  ClockCounterClockwiseIcon as PhClockCounterClockwise,
  CoinsIcon as PhCoins,
  ConfettiIcon as PhConfetti,
  CopyIcon as PhCopy,
  CreditCardIcon as PhCreditCard,
  CropIcon as PhCrop,
  CurrencyCircleDollarIcon as PhCurrencyCircleDollar,
  CurrencyDollarIcon as PhCurrencyDollar,
  DeviceMobileIcon as PhDeviceMobile,
  DotsThreeIcon as PhDotsThree,
  DotsThreeVerticalIcon as PhDotsThreeVertical,
  DownloadSimpleIcon as PhDownloadSimple,
  DropIcon as PhDrop,
  EnvelopeIcon as PhEnvelope,
  EyeIcon as PhEye,
  EyeSlashIcon as PhEyeSlash,
  FileTextIcon as PhFileText,
  ForkKnifeIcon as PhForkKnife,
  FunnelIcon as PhFunnel,
  FunnelSimpleIcon as PhFunnelSimple,
  GearIcon as PhGear,
  GlobeIcon as PhGlobe,
  HouseIcon as PhHouse,
  ImageIcon as PhImage,
  InfoIcon as PhInfo,
  LeafIcon as PhLeaf,
  ListIcon as PhList,
  MagnifyingGlassIcon as PhMagnifyingGlass,
  MapPinIcon as PhMapPin,
  MedalIcon as PhMedal,
  MegaphoneIcon as PhMegaphone,
  MonitorIcon as PhMonitor,
  MoonIcon as PhMoon,
  PackageIcon as PhPackage,
  PaletteIcon as PhPalette,
  PenIcon as PhPen,
  PencilSimpleIcon as PhPencilSimple,
  PercentIcon as PhPercent,
  PhoneIcon as PhPhone,
  PlusIcon as PhPlus,
  PowerIcon as PhPower,
  ProhibitIcon as PhProhibit,
  PulseIcon as PhPulse,
  ReceiptIcon as PhReceipt,
  ScanIcon as PhScan,
  SealCheckIcon as PhSealCheck,
  ShieldIcon as PhShield,
  ShieldWarningIcon as PhShieldWarning,
  ShoppingBagIcon as PhShoppingBag,
  ShoppingCartIcon as PhShoppingCart,
  SignOutIcon as PhSignOut,
  SlidersHorizontalIcon as PhSlidersHorizontal,
  SparkleIcon as PhSparkle,
  SquaresFourIcon as PhSquaresFour,
  StarIcon as PhStar,
  StarFourIcon as PhStarFour,
  StorefrontIcon as PhStorefront,
  SunIcon as PhSun,
  ToggleLeftIcon as PhToggleLeft,
  TrashIcon as PhTrash,
  TreeIcon as PhTree,
  TrendDownIcon as PhTrendDown,
  TrendUpIcon as PhTrendUp,
  TruckIcon as PhTruck,
  UploadSimpleIcon as PhUploadSimple,
  UserIcon as PhUser,
  UserCheckIcon as PhUserCheck,
  UserCircleIcon as PhUserCircle,
  UsersIcon as PhUsers,
  WalletIcon as PhWallet,
  WarningIcon as PhWarning,
  WarningCircleIcon as PhWarningCircle,
  WarningOctagonIcon as PhWarningOctagon,
  WavesIcon as PhWaves,
  XIcon as PhX,
  XCircleIcon as PhXCircle,
  XSquareIcon as PhXSquare,
} from '@phosphor-icons/react';

const weightFor = (strokeWidth, fill) => {
  if (fill && fill !== 'none') return 'fill';
  const w = Number(strokeWidth);
  if (!w) return 'regular';
  if (w >= 2.5) return 'bold';
  if (w <= 1.25) return 'light';
  return 'regular';
};

const wrap = (Icon, name) => {
  // eslint-disable-next-line no-unused-vars
  const C = ({ strokeWidth, absoluteStrokeWidth, fill, size = 24, weight, ...rest }) => (
    <Icon size={size} weight={weight || weightFor(strokeWidth, fill)} {...rest} />
  );
  C.displayName = name;
  return C;
};

export const Activity = wrap(PhPulse, 'Activity');
export const AlertCircle = wrap(PhWarningCircle, 'AlertCircle');
export const AlertOctagon = wrap(PhWarningOctagon, 'AlertOctagon');
export const AlertTriangle = wrap(PhWarning, 'AlertTriangle');
export const Archive = wrap(PhArchive, 'Archive');
export const ArrowDownRight = wrap(PhArrowDownRight, 'ArrowDownRight');
export const ArrowDownUp = wrap(PhArrowsDownUp, 'ArrowDownUp');
export const ArrowUpRight = wrap(PhArrowUpRight, 'ArrowUpRight');
export const Award = wrap(PhMedal, 'Award');
export const BadgeCheck = wrap(PhSealCheck, 'BadgeCheck');
export const BadgeDollarSign = wrap(PhCurrencyCircleDollar, 'BadgeDollarSign');
export const BadgeInfo = wrap(PhInfo, 'BadgeInfo');
export const Ban = wrap(PhProhibit, 'Ban');
export const BarChart3 = wrap(PhChartBar, 'BarChart3');
export const Bell = wrap(PhBell, 'Bell');
export const Bike = wrap(PhBicycle, 'Bike');
export const Building2 = wrap(PhBuildings, 'Building2');
export const Calendar = wrap(PhCalendarBlank, 'Calendar');
export const Camera = wrap(PhCamera, 'Camera');
export const Car = wrap(PhCar, 'Car');
export const ChartNoAxesCombined = wrap(PhChartLineUp, 'ChartNoAxesCombined');
export const Check = wrap(PhCheck, 'Check');
export const CheckCheck = wrap(PhChecks, 'CheckCheck');
export const CheckCircle = wrap(PhCheckCircle, 'CheckCircle');
export const CheckCircle2 = wrap(PhCheckCircle, 'CheckCircle2');
export const CheckSquare = wrap(PhCheckSquare, 'CheckSquare');
export const ChevronDown = wrap(PhCaretDown, 'ChevronDown');
export const ChevronLeft = wrap(PhCaretLeft, 'ChevronLeft');
export const ChevronRight = wrap(PhCaretRight, 'ChevronRight');
export const CircleCheck = wrap(PhCheckCircle, 'CircleCheck');
export const CircleStar = wrap(PhStarFour, 'CircleStar');
export const CircleUserRound = wrap(PhUserCircle, 'CircleUserRound');
export const ClipboardList = wrap(PhClipboardText, 'ClipboardList');
export const Clock = wrap(PhClock, 'Clock');
export const Coins = wrap(PhCoins, 'Coins');
export const Copy = wrap(PhCopy, 'Copy');
export const CreditCard = wrap(PhCreditCard, 'CreditCard');
export const Crop = wrap(PhCrop, 'Crop');
export const DollarSign = wrap(PhCurrencyDollar, 'DollarSign');
export const Download = wrap(PhDownloadSimple, 'Download');
export const Droplet = wrap(PhDrop, 'Droplet');
export const ExternalLink = wrap(PhArrowSquareOut, 'ExternalLink');
export const Eye = wrap(PhEye, 'Eye');
export const EyeOff = wrap(PhEyeSlash, 'EyeOff');
export const FileText = wrap(PhFileText, 'FileText');
export const Filter = wrap(PhFunnel, 'Filter');
export const Globe = wrap(PhGlobe, 'Globe');
export const History = wrap(PhClockCounterClockwise, 'History');
export const Home = wrap(PhHouse, 'Home');
export const Image = wrap(PhImage, 'Image');
export const Info = wrap(PhInfo, 'Info');
export const LayoutDashboard = wrap(PhSquaresFour, 'LayoutDashboard');
export const Leaf = wrap(PhLeaf, 'Leaf');
export const List = wrap(PhList, 'List');
export const ListFilter = wrap(PhFunnelSimple, 'ListFilter');
export const Loader2 = wrap(PhCircleNotch, 'Loader2');
export const LogOut = wrap(PhSignOut, 'LogOut');
export const Mail = wrap(PhEnvelope, 'Mail');
export const MapPin = wrap(PhMapPin, 'MapPin');
export const Maximize2 = wrap(PhArrowsOut, 'Maximize2');
export const Megaphone = wrap(PhMegaphone, 'Megaphone');
export const MenuIcon = wrap(PhList, 'MenuIcon');
export const MessageSquare = wrap(PhChatCenteredText, 'MessageSquare');
export const MessageSquareReply = wrap(PhArrowBendUpLeft, 'MessageSquareReply');
export const MessageSquareText = wrap(PhChatText, 'MessageSquareText');
export const Monitor = wrap(PhMonitor, 'Monitor');
export const Moon = wrap(PhMoon, 'Moon');
export const MoreHorizontal = wrap(PhDotsThree, 'MoreHorizontal');
export const MoreVertical = wrap(PhDotsThreeVertical, 'MoreVertical');
export const Package = wrap(PhPackage, 'Package');
export const PackageX = wrap(PhPackage, 'PackageX');
export const Palette = wrap(PhPalette, 'Palette');
export const PartyPopper = wrap(PhConfetti, 'PartyPopper');
export const Pen = wrap(PhPen, 'Pen');
export const Pencil = wrap(PhPencilSimple, 'Pencil');
export const Percent = wrap(PhPercent, 'Percent');
export const Phone = wrap(PhPhone, 'Phone');
export const PieChart = wrap(PhChartPie, 'PieChart');
export const Plus = wrap(PhPlus, 'Plus');
export const Power = wrap(PhPower, 'Power');
export const ReceiptText = wrap(PhReceipt, 'ReceiptText');
export const RefreshCw = wrap(PhArrowsClockwise, 'RefreshCw');
export const RotateCw = wrap(PhArrowClockwise, 'RotateCw');
export const ScanLine = wrap(PhScan, 'ScanLine');
export const Search = wrap(PhMagnifyingGlass, 'Search');
export const ServerCrash = wrap(PhWarning, 'ServerCrash');
export const Settings = wrap(PhGear, 'Settings');
export const Shield = wrap(PhShield, 'Shield');
export const ShieldAlert = wrap(PhShieldWarning, 'ShieldAlert');
export const ShoppingBag = wrap(PhShoppingBag, 'ShoppingBag');
export const ShoppingBasket = wrap(PhBasket, 'ShoppingBasket');
export const ShoppingCart = wrap(PhShoppingCart, 'ShoppingCart');
export const SlidersHorizontal = wrap(PhSlidersHorizontal, 'SlidersHorizontal');
export const Smartphone = wrap(PhDeviceMobile, 'Smartphone');
export const Sparkles = wrap(PhSparkle, 'Sparkles');
export const Star = wrap(PhStar, 'Star');
export const Store = wrap(PhStorefront, 'Store');
export const Sun = wrap(PhSun, 'Sun');
export const ToggleLeft = wrap(PhToggleLeft, 'ToggleLeft');
export const Trash2 = wrap(PhTrash, 'Trash2');
export const Trees = wrap(PhTree, 'Trees');
export const TrendingDown = wrap(PhTrendDown, 'TrendingDown');
export const TrendingUp = wrap(PhTrendUp, 'TrendingUp');
export const Truck = wrap(PhTruck, 'Truck');
export const TruckIcon = wrap(PhTruck, 'TruckIcon');
export const Upload = wrap(PhUploadSimple, 'Upload');
export const User = wrap(PhUser, 'User');
export const UserCheck = wrap(PhUserCheck, 'UserCheck');
export const Users = wrap(PhUsers, 'Users');
export const UtensilsCrossed = wrap(PhForkKnife, 'UtensilsCrossed');
export const Wallet = wrap(PhWallet, 'Wallet');
export const Waves = wrap(PhWaves, 'Waves');
export const X = wrap(PhX, 'X');
export const XCircle = wrap(PhXCircle, 'XCircle');
export const XSquare = wrap(PhXSquare, 'XSquare');
