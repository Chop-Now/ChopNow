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

export const Activity = /* @__PURE__ */ wrap(PhPulse, 'Activity');
export const AlertCircle = /* @__PURE__ */ wrap(PhWarningCircle, 'AlertCircle');
export const AlertOctagon = /* @__PURE__ */ wrap(PhWarningOctagon, 'AlertOctagon');
export const AlertTriangle = /* @__PURE__ */ wrap(PhWarning, 'AlertTriangle');
export const Archive = /* @__PURE__ */ wrap(PhArchive, 'Archive');
export const ArrowDownRight = /* @__PURE__ */ wrap(PhArrowDownRight, 'ArrowDownRight');
export const ArrowDownUp = /* @__PURE__ */ wrap(PhArrowsDownUp, 'ArrowDownUp');
export const ArrowUpRight = /* @__PURE__ */ wrap(PhArrowUpRight, 'ArrowUpRight');
export const Award = /* @__PURE__ */ wrap(PhMedal, 'Award');
export const BadgeCheck = /* @__PURE__ */ wrap(PhSealCheck, 'BadgeCheck');
export const BadgeDollarSign = /* @__PURE__ */ wrap(PhCurrencyCircleDollar, 'BadgeDollarSign');
export const BadgeInfo = /* @__PURE__ */ wrap(PhInfo, 'BadgeInfo');
export const Ban = /* @__PURE__ */ wrap(PhProhibit, 'Ban');
export const BarChart3 = /* @__PURE__ */ wrap(PhChartBar, 'BarChart3');
export const Bell = /* @__PURE__ */ wrap(PhBell, 'Bell');
export const Bike = /* @__PURE__ */ wrap(PhBicycle, 'Bike');
export const Building2 = /* @__PURE__ */ wrap(PhBuildings, 'Building2');
export const Calendar = /* @__PURE__ */ wrap(PhCalendarBlank, 'Calendar');
export const Camera = /* @__PURE__ */ wrap(PhCamera, 'Camera');
export const Car = /* @__PURE__ */ wrap(PhCar, 'Car');
export const ChartNoAxesCombined = /* @__PURE__ */ wrap(PhChartLineUp, 'ChartNoAxesCombined');
export const Check = /* @__PURE__ */ wrap(PhCheck, 'Check');
export const CheckCheck = /* @__PURE__ */ wrap(PhChecks, 'CheckCheck');
export const CheckCircle = /* @__PURE__ */ wrap(PhCheckCircle, 'CheckCircle');
export const CheckCircle2 = /* @__PURE__ */ wrap(PhCheckCircle, 'CheckCircle2');
export const CheckSquare = /* @__PURE__ */ wrap(PhCheckSquare, 'CheckSquare');
export const ChevronDown = /* @__PURE__ */ wrap(PhCaretDown, 'ChevronDown');
export const ChevronLeft = /* @__PURE__ */ wrap(PhCaretLeft, 'ChevronLeft');
export const ChevronRight = /* @__PURE__ */ wrap(PhCaretRight, 'ChevronRight');
export const CircleCheck = /* @__PURE__ */ wrap(PhCheckCircle, 'CircleCheck');
export const CircleStar = /* @__PURE__ */ wrap(PhStarFour, 'CircleStar');
export const CircleUserRound = /* @__PURE__ */ wrap(PhUserCircle, 'CircleUserRound');
export const ClipboardList = /* @__PURE__ */ wrap(PhClipboardText, 'ClipboardList');
export const Clock = /* @__PURE__ */ wrap(PhClock, 'Clock');
export const Coins = /* @__PURE__ */ wrap(PhCoins, 'Coins');
export const Copy = /* @__PURE__ */ wrap(PhCopy, 'Copy');
export const CreditCard = /* @__PURE__ */ wrap(PhCreditCard, 'CreditCard');
export const Crop = /* @__PURE__ */ wrap(PhCrop, 'Crop');
export const DollarSign = /* @__PURE__ */ wrap(PhCurrencyDollar, 'DollarSign');
export const Download = /* @__PURE__ */ wrap(PhDownloadSimple, 'Download');
export const Droplet = /* @__PURE__ */ wrap(PhDrop, 'Droplet');
export const ExternalLink = /* @__PURE__ */ wrap(PhArrowSquareOut, 'ExternalLink');
export const Eye = /* @__PURE__ */ wrap(PhEye, 'Eye');
export const EyeOff = /* @__PURE__ */ wrap(PhEyeSlash, 'EyeOff');
export const FileText = /* @__PURE__ */ wrap(PhFileText, 'FileText');
export const Filter = /* @__PURE__ */ wrap(PhFunnel, 'Filter');
export const Globe = /* @__PURE__ */ wrap(PhGlobe, 'Globe');
export const History = /* @__PURE__ */ wrap(PhClockCounterClockwise, 'History');
export const Home = /* @__PURE__ */ wrap(PhHouse, 'Home');
export const Image = /* @__PURE__ */ wrap(PhImage, 'Image');
export const Info = /* @__PURE__ */ wrap(PhInfo, 'Info');
export const LayoutDashboard = /* @__PURE__ */ wrap(PhSquaresFour, 'LayoutDashboard');
export const Leaf = /* @__PURE__ */ wrap(PhLeaf, 'Leaf');
export const List = /* @__PURE__ */ wrap(PhList, 'List');
export const ListFilter = /* @__PURE__ */ wrap(PhFunnelSimple, 'ListFilter');
export const Loader2 = /* @__PURE__ */ wrap(PhCircleNotch, 'Loader2');
export const LogOut = /* @__PURE__ */ wrap(PhSignOut, 'LogOut');
export const Mail = /* @__PURE__ */ wrap(PhEnvelope, 'Mail');
export const MapPin = /* @__PURE__ */ wrap(PhMapPin, 'MapPin');
export const Maximize2 = /* @__PURE__ */ wrap(PhArrowsOut, 'Maximize2');
export const Megaphone = /* @__PURE__ */ wrap(PhMegaphone, 'Megaphone');
export const MenuIcon = /* @__PURE__ */ wrap(PhList, 'MenuIcon');
export const MessageSquare = /* @__PURE__ */ wrap(PhChatCenteredText, 'MessageSquare');
export const MessageSquareReply = /* @__PURE__ */ wrap(PhArrowBendUpLeft, 'MessageSquareReply');
export const MessageSquareText = /* @__PURE__ */ wrap(PhChatText, 'MessageSquareText');
export const Monitor = /* @__PURE__ */ wrap(PhMonitor, 'Monitor');
export const Moon = /* @__PURE__ */ wrap(PhMoon, 'Moon');
export const MoreHorizontal = /* @__PURE__ */ wrap(PhDotsThree, 'MoreHorizontal');
export const MoreVertical = /* @__PURE__ */ wrap(PhDotsThreeVertical, 'MoreVertical');
export const Package = /* @__PURE__ */ wrap(PhPackage, 'Package');
export const PackageX = /* @__PURE__ */ wrap(PhPackage, 'PackageX');
export const Palette = /* @__PURE__ */ wrap(PhPalette, 'Palette');
export const PartyPopper = /* @__PURE__ */ wrap(PhConfetti, 'PartyPopper');
export const Pen = /* @__PURE__ */ wrap(PhPen, 'Pen');
export const Pencil = /* @__PURE__ */ wrap(PhPencilSimple, 'Pencil');
export const Percent = /* @__PURE__ */ wrap(PhPercent, 'Percent');
export const Phone = /* @__PURE__ */ wrap(PhPhone, 'Phone');
export const PieChart = /* @__PURE__ */ wrap(PhChartPie, 'PieChart');
export const Plus = /* @__PURE__ */ wrap(PhPlus, 'Plus');
export const Power = /* @__PURE__ */ wrap(PhPower, 'Power');
export const ReceiptText = /* @__PURE__ */ wrap(PhReceipt, 'ReceiptText');
export const RefreshCw = /* @__PURE__ */ wrap(PhArrowsClockwise, 'RefreshCw');
export const RotateCw = /* @__PURE__ */ wrap(PhArrowClockwise, 'RotateCw');
export const ScanLine = /* @__PURE__ */ wrap(PhScan, 'ScanLine');
export const Search = /* @__PURE__ */ wrap(PhMagnifyingGlass, 'Search');
export const ServerCrash = /* @__PURE__ */ wrap(PhWarning, 'ServerCrash');
export const Settings = /* @__PURE__ */ wrap(PhGear, 'Settings');
export const Shield = /* @__PURE__ */ wrap(PhShield, 'Shield');
export const ShieldAlert = /* @__PURE__ */ wrap(PhShieldWarning, 'ShieldAlert');
export const ShoppingBag = /* @__PURE__ */ wrap(PhShoppingBag, 'ShoppingBag');
export const ShoppingBasket = /* @__PURE__ */ wrap(PhBasket, 'ShoppingBasket');
export const ShoppingCart = /* @__PURE__ */ wrap(PhShoppingCart, 'ShoppingCart');
export const SlidersHorizontal = /* @__PURE__ */ wrap(PhSlidersHorizontal, 'SlidersHorizontal');
export const Smartphone = /* @__PURE__ */ wrap(PhDeviceMobile, 'Smartphone');
export const Sparkles = /* @__PURE__ */ wrap(PhSparkle, 'Sparkles');
export const Star = /* @__PURE__ */ wrap(PhStar, 'Star');
export const Store = /* @__PURE__ */ wrap(PhStorefront, 'Store');
export const Sun = /* @__PURE__ */ wrap(PhSun, 'Sun');
export const ToggleLeft = /* @__PURE__ */ wrap(PhToggleLeft, 'ToggleLeft');
export const Trash2 = /* @__PURE__ */ wrap(PhTrash, 'Trash2');
export const Trees = /* @__PURE__ */ wrap(PhTree, 'Trees');
export const TrendingDown = /* @__PURE__ */ wrap(PhTrendDown, 'TrendingDown');
export const TrendingUp = /* @__PURE__ */ wrap(PhTrendUp, 'TrendingUp');
export const Truck = /* @__PURE__ */ wrap(PhTruck, 'Truck');
export const TruckIcon = /* @__PURE__ */ wrap(PhTruck, 'TruckIcon');
export const Upload = /* @__PURE__ */ wrap(PhUploadSimple, 'Upload');
export const User = /* @__PURE__ */ wrap(PhUser, 'User');
export const UserCheck = /* @__PURE__ */ wrap(PhUserCheck, 'UserCheck');
export const Users = /* @__PURE__ */ wrap(PhUsers, 'Users');
export const UtensilsCrossed = /* @__PURE__ */ wrap(PhForkKnife, 'UtensilsCrossed');
export const Wallet = /* @__PURE__ */ wrap(PhWallet, 'Wallet');
export const Waves = /* @__PURE__ */ wrap(PhWaves, 'Waves');
export const X = /* @__PURE__ */ wrap(PhX, 'X');
export const XCircle = /* @__PURE__ */ wrap(PhXCircle, 'XCircle');
export const XSquare = /* @__PURE__ */ wrap(PhXSquare, 'XSquare');
