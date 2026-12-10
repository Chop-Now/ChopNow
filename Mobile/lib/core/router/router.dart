import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';

// Screen imports
import '../../features/onboarding/splash_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/onboarding/welcome_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/choose_role_screen.dart';
import '../../features/auth/customer_account_screen.dart';
import '../../features/auth/vendor_business_screen.dart';
import '../../features/auth/vendor_location_screen.dart';
import '../../features/auth/verify_email_screen.dart';
import '../../features/auth/email_verified_screen.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/home/search_screen.dart';
import '../../features/home/category_screen.dart';
import '../../features/listings/listing_detail_screen.dart';
import '../../features/cart/cart_screen.dart';
import '../../features/cart/checkout_screen.dart';
import '../../features/payment/mobile_money_screens.dart';
import '../../features/payment/payment_session.dart';
import '../../features/orders/order_confirmation_screen.dart';
import '../../features/orders/order_tracking_screen.dart';
import '../../features/orders/order_history_screen.dart';
import '../../features/orders/order_detail_screen.dart';
import '../../features/orders/review_screen.dart';
import '../../features/orders/dispute_screen.dart';
import '../../features/orders/dispute_submitted_screen.dart';
import '../../features/notifications/notification_detail_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/help/contact_screen.dart';
import '../../features/help/help_screen.dart';
import '../../features/help/legal_screen.dart';
import '../../features/help/message_sent_screen.dart';
import '../../features/help/sell_surplus_screen.dart';
import '../../features/profile/change_password_screen.dart';
import '../../features/profile/edit_profile_screen.dart';
import '../../features/profile/addresses_screen.dart';
import '../../features/impact/badges_screen.dart';
import '../../features/impact/impact_method_screen.dart';
import '../../features/impact/impact_over_time_screen.dart';
import '../../features/impact/impact_screen.dart';
import '../../features/business/business_shell.dart';
import '../../features/system/system_flows.dart';
import '../../features/business/dashboard/vendor_dashboard_screen.dart';
import '../../features/business/listings/listings_screen.dart';
import '../../features/business/listings/new_listing_step1_screen.dart';
import '../../features/business/listings/new_listing_step2_screen.dart';
import '../../features/business/listings/listing_published_screen.dart';
import '../../features/business/listings/edit_listing_screen.dart';
import '../../features/business/orders/vendor_orders_screen.dart';
import '../../features/business/orders/vendor_order_detail_screen.dart';
import '../../features/business/orders/verify_pickup_screen.dart';
import '../../features/business/orders/pickup_confirmed_screen.dart';
import '../../features/business/analytics/vendor_analytics_screen.dart';
import '../../features/business/reports/vendor_reports_screen.dart';
import '../../features/business/reviews/vendor_reviews_screen.dart';
import '../../features/business/more/vendor_more_screen.dart';
import '../../features/business/more/shop_profile_screen.dart';
import '../../features/business/create/create_shop_screen.dart';
import '../../features/business/verification/application_status_screen.dart';
import '../../features/business/verification/verify_details_screen.dart';
import '../../features/business/verification/verify_documents_screen.dart';
import '../../features/business/verification/verify_review_screen.dart';
import '../../features/business/payouts/vendor_payouts_screen.dart';
import '../../features/rider/rider_shell.dart';
import '../utils/app_features.dart';
import '../../features/rider/home/rider_dashboard_screen.dart';
import '../../features/rider/home/rider_deliveries_screen.dart';
import '../../features/rider/home/rider_profile_screen.dart';
import '../../features/rider/home/rider_request_screen.dart';
import '../../features/rider/delivery/rider_delivery_screen.dart';
import '../../features/rider/earnings/rider_earnings_screen.dart';
import '../../features/rider/onboarding/become_rider_screen.dart';
import '../../features/home/browse_map_screen.dart';
import '../../features/home/browse_screen.dart';
import '../../features/profile/settings_screen.dart';
import '../../features/profile/favorites_screen.dart';
import '../../features/listings/business_profile_screen.dart';
import '../../shared/widgets/layout/consumer_shell.dart';

/// A shop's public page (`/business/<id>/profile`): anyone may open it, signed
/// in or not, whatever their role. The shop OWNER's own screens (`/business/profile`,
/// `/business/orders/...`) are not this.
@visibleForTesting
bool isPublicShopPage(String path) =>
    RegExp(r'^/business/[^/]+/profile/?$').hasMatch(path);

/// Screens a signed-out guest may open: browse and view listings and vendors.
@visibleForTesting
bool isGuestBrowsable(String path) =>
    path == '/home' ||
    path.startsWith('/browse') ||
    path == '/search' ||
    // The first-run "find food near you" question and "Location is off" are
    // asked of guests too; without this they were thrown to the login screen.
    path.startsWith('/location/') ||
    path.startsWith('/listings/') ||
    isPublicShopPage(path) ||
    // Public information anyone may read before signing up: help, contact,
    // privacy and terms (store reviewers open these signed out) and the
    // "sell surplus" pitch.
    path == '/help' ||
    path.startsWith('/contact') ||
    path.startsWith('/legal/') ||
    path == '/sell';

/// Sign-up screens a person must be able to stay on after the account has been
/// created (the sign-up call signs them in, and these screens finish the job:
/// save the shop, verify the email, celebrate). Every other /auth page sends a
/// signed-in person home.
bool _isSignedInAuthFlow(String path) =>
    path == '/auth/register/account' ||
    path == '/auth/register/vendor/location' ||
    path == '/auth/verify-email' ||
    path == '/auth/email-verified';

/// Where a rider page is sent when the rider app is not in this build; null
/// when the page is open (or is not a rider page).
@visibleForTesting
String? riderGate(String path) {
  if (AppFeatures.riderApp) return null;
  if (path == '/rider' ||
      path.startsWith('/rider/') ||
      path == '/become-rider') {
    return '/home';
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    errorBuilder: (_, __) => const NotFoundRoute(),
    refreshListenable:
        GoRouterRefreshStream(ref.watch(authProvider.notifier).stream),
    redirect: (context, state) async {
      final auth = ref.read(authProvider);
      final path = state.uri.path;

      final publicPaths = [
        '/splash',
        '/onboarding',
        '/welcome',
        '/auth/login',
        '/auth/session-expired',
        '/auth/register',
        '/auth/forgot-password',
        '/auth/verify-email',
        '/auth/email-verified',
      ];

      if (auth is AuthInitial) {
        return path == '/splash' ? null : '/splash';
      }

      // The rider app is not in this build: its pages are closed to everyone.
      final closed = riderGate(path);
      if (closed != null) return closed;

      // The login stopped working mid-session: say so, before anything else.
      if (auth is AuthUnauthenticated &&
          ref.read(sessionExpiredProvider) &&
          path != '/auth/session-expired' &&
          !path.startsWith('/auth/login')) {
        return '/auth/session-expired';
      }

      if (auth is AuthLoading) {
        // If we're already on a public path (like login/register), stay there so the button can show a spinner.
        // Otherwise, go to splash while we load/check auth.
        if (publicPaths.any((p) => path.startsWith(p))) return null;
        return '/splash';
      }

      if (auth is AuthUnauthenticated || auth is AuthError) {
        if (publicPaths.any((p) => path.startsWith(p))) return null;
        // "Continue as guest": browsing is open to everyone, anything that
        // needs an account (cart, orders, profile...) asks for a login.
        if (isGuestBrowsable(path)) return null;
        return '/auth/login';
      }

      if (auth is AuthAuthenticated) {
        if (_isSignedInAuthFlow(path)) return null;
        // Already on auth screen → redirect to home by role
        if (path == '/splash' ||
            path == '/onboarding' ||
            path == '/welcome' ||
            path.startsWith('/auth')) {
          return _homeForRole(auth.user.activeRole);
        }

        // Wrong role shell → redirect
        // (a shop's public page is open to every signed-in role, or a customer
        // tapping a shop would be thrown back to Home)
        if (path.startsWith('/business') &&
            !isPublicShopPage(path) &&
            auth.user.activeRole != 'business_owner') {
          return '/home';
        }
        if (path.startsWith('/rider') && auth.user.activeRole != 'rider') {
          return '/home';
        }
      }
      return null;
    },
    routes: [
      // ── System ──
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(
          path: '/auth/session-expired',
          builder: (_, __) => const SessionExpiredRoute()),
      GoRoute(
          path: '/error', builder: (_, __) => const SomethingWentWrongRoute()),
      GoRoute(
          path: '/location/allow',
          builder: (_, __) => const LocationAllowRoute()),
      GoRoute(
          path: '/location/off', builder: (_, __) => const LocationOffRoute()),
      GoRoute(
          path: '/notifications/allow',
          builder: (_, __) => const NotificationPrimerRoute()),
      GoRoute(
          path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
      GoRoute(path: '/welcome', builder: (_, __) => const WelcomeScreen()),
      GoRoute(
        path: '/browse/category',
        builder: (_, state) => CategoryScreen(
          category: state.extra is String
              ? state.extra as String
              : kCategoryChips.first.label,
        ),
      ),
      GoRoute(
        path: '/search',
        builder: (_, state) =>
            SearchScreen(openFilters: state.extra == 'filters'),
      ),
      GoRoute(
          path: '/become-rider', builder: (_, __) => const BecomeRiderScreen()),
      GoRoute(
          path: '/business/create',
          builder: (_, __) => const CreateShopScreen()),
      GoRoute(
          path: '/business/verify',
          builder: (_, __) => const VerifyDetailsScreen()),
      GoRoute(
          path: '/business/verify/documents',
          builder: (_, __) => const VerifyDocumentsScreen()),
      GoRoute(
          path: '/business/verify/review',
          builder: (_, __) => const VerifyReviewScreen()),
      GoRoute(
          path: '/business/pending-review',
          builder: (_, __) => const ApplicationStatusScreen()),
      GoRoute(
          path: '/business/approved',
          builder: (_, __) => const VendorApprovedScreen()),
      GoRoute(
          path: '/business/listings/new',
          builder: (_, __) => const NewListingStep1Screen()),
      GoRoute(
          path: '/business/listings/new/details',
          builder: (_, __) => const NewListingStep2Screen()),
      GoRoute(
          path: '/business/listings/published',
          builder: (_, state) => ListingPublishedScreen(
              listing: state.extra is Map<String, dynamic>
                  ? state.extra as Map<String, dynamic>
                  : null)),
      GoRoute(
          path: '/business/analytics',
          builder: (_, __) => const VendorAnalyticsScreen()),
      GoRoute(
          path: '/business/reviews',
          builder: (_, __) => const VendorReviewsScreen()),
      GoRoute(
          path: '/business/reports',
          builder: (_, __) => const VendorReportsScreen()),
      GoRoute(
          path: '/business/shop',
          builder: (_, __) => const ShopProfileScreen()),
      GoRoute(
          path: '/business/orders/verify',
          builder: (_, __) => const VerifyPickupScreen()),
      GoRoute(
        path: '/business/orders/pickup-confirmed',
        builder: (_, state) {
          final x = state.extra is Map
              ? Map<String, dynamic>.from(state.extra as Map)
              : <String, dynamic>{};
          final order = x['order'] is Map
              ? Map<String, dynamic>.from(x['order'] as Map)
              : <String, dynamic>{};
          return PickupConfirmedScreen(
              order: order, code: x['code']?.toString());
        },
      ),
      GoRoute(
        path: '/business/orders/:id/verify',
        builder: (_, state) =>
            VerifyPickupScreen(orderId: state.pathParameters['id']),
      ),
      GoRoute(
        path: '/business/orders/:id',
        builder: (_, state) =>
            VendorOrderDetailScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/business/listings/:id/edit',
        builder: (_, state) => EditListingScreen(
          listingId: state.pathParameters['id']!,
          relist: state.uri.queryParameters['relist'] == '1',
        ),
      ),
      GoRoute(
        path: '/listings/:id',
        builder: (_, state) =>
            ListingDetailScreen(listingId: state.pathParameters['id']!),
      ),

      // ── Auth ──
      GoRoute(path: '/auth/login', builder: (_, __) => const LoginScreen()),
      GoRoute(
          path: '/auth/register', builder: (_, __) => const ChooseRoleScreen()),
      GoRoute(
        path: '/auth/register/account',
        builder: (_, state) => CustomerAccountScreen(
          role: state.extra is String ? state.extra as String : 'customer',
        ),
      ),
      GoRoute(
        path: '/auth/register/vendor',
        builder: (_, __) => const VendorBusinessScreen(),
      ),
      GoRoute(
        path: '/auth/register/vendor/location',
        // Step 2 needs step 1's answers; without them (app restored straight
        // onto this page) start the vendor form again.
        builder: (_, state) => state.extra is VendorDraft
            ? VendorLocationScreen(draft: state.extra as VendorDraft)
            : const VendorBusinessScreen(),
      ),
      GoRoute(
        path: '/auth/verify-email',
        builder: (_, state) => VerifyEmailScreen(
          args: state.extra is VerifyEmailArgs
              ? state.extra as VerifyEmailArgs
              : const VerifyEmailArgs(email: ''),
        ),
      ),
      GoRoute(
        path: '/auth/email-verified',
        builder: (_, state) => EmailVerifiedScreen(
          next: state.extra is String ? state.extra as String : '/home',
        ),
      ),
      GoRoute(
          path: '/auth/forgot-password',
          builder: (_, state) => ForgotPasswordScreen(
                initialEmail:
                    state.extra is String ? state.extra as String : '',
              )),

      // ── Consumer Pages (Root Level to prevent duplicate shells & clashing keys) ──
      GoRoute(path: '/cart', builder: (_, __) => const CartScreen()),
      GoRoute(
        path: '/payment/waiting',
        // The session is passed in memory; without one (app restored onto
        // this page) there is nothing to wait for, so go to the orders.
        redirect: (_, state) =>
            state.extra is PaymentSession ? null : '/orders',
        builder: (_, state) =>
            PaymentWaitingScreen(session: state.extra as PaymentSession),
      ),
      GoRoute(path: '/checkout', builder: (_, __) => const CheckoutScreen()),
      GoRoute(
        path: '/orders/:id/confirmation',
        builder: (_, state) =>
            OrderConfirmationScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/orders/:id/tracking',
        builder: (_, state) =>
            OrderTrackingScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/orders/:id',
        builder: (_, state) =>
            OrderDetailScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/orders/:id/review',
        builder: (_, state) => ReviewScreen(
          orderId: state.pathParameters['id']!,
          // The history card passes the stars already tapped.
          initialRating: state.extra is int ? state.extra as int : 0,
        ),
      ),
      GoRoute(
        path: '/orders/:id/dispute',
        builder: (_, state) =>
            DisputeScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(
          path: '/impact/over-time',
          builder: (_, __) => const ImpactOverTimeScreen()),
      GoRoute(path: '/impact/badges', builder: (_, __) => const BadgesScreen()),
      GoRoute(
          path: '/impact/how-it-works',
          builder: (_, __) => const ImpactMethodScreen()),
      GoRoute(
        path: '/orders/:id/dispute/submitted',
        builder: (_, state) => DisputeSubmittedScreen(
          receipt: state.extra is DisputeReceipt
              ? state.extra as DisputeReceipt
              : null,
        ),
      ),
      GoRoute(
          path: '/notifications',
          builder: (_, __) => const NotificationsScreen()),
      GoRoute(
        path: '/notifications/:id',
        builder: (_, state) => NotificationDetailScreen(
            notificationId: state.pathParameters['id']!),
      ),
      GoRoute(
          path: '/profile/edit', builder: (_, __) => const EditProfileScreen()),
      GoRoute(
          path: '/profile/addresses',
          builder: (_, __) => const AddressesScreen()),
      GoRoute(
          path: '/profile/favorites',
          builder: (_, __) => const FavoritesScreen()),
      GoRoute(
          path: '/profile/settings',
          builder: (_, __) => const SettingsScreen()),
      GoRoute(
          path: '/profile/password',
          builder: (_, __) => const ChangePasswordScreen()),
      GoRoute(path: '/help', builder: (_, __) => const HelpScreen()),
      GoRoute(path: '/contact', builder: (_, __) => const ContactScreen()),
      GoRoute(
        path: '/contact/sent',
        builder: (_, state) => MessageSentScreen(
          receipt: state.extra is ContactReceipt
              ? state.extra as ContactReceipt
              : null,
        ),
      ),
      GoRoute(
          path: '/legal/privacy', builder: (_, __) => LegalScreen.privacy()),
      GoRoute(path: '/legal/terms', builder: (_, __) => LegalScreen.terms()),
      GoRoute(path: '/sell', builder: (_, __) => const SellSurplusScreen()),
      GoRoute(
        path: '/business/:id/profile',
        builder: (_, state) =>
            BusinessProfileScreen(businessId: state.pathParameters['id']!),
      ),

      // ── Consumer Shell (Only for Main Navigation Tabs) ──
      ShellRoute(
        builder: (context, state, child) => ConsumerShell(child: child),
        routes: [
          GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
          GoRoute(path: '/browse', builder: (_, __) => const BrowseScreen()),
          GoRoute(
              path: '/browse/map', builder: (_, __) => const BrowseMapScreen()),
          GoRoute(
              path: '/orders', builder: (_, __) => const OrderHistoryScreen()),
          GoRoute(path: '/impact', builder: (_, __) => const ImpactScreen()),
          GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
        ],
      ),

      // ── Business Shell ──
      ShellRoute(
        builder: (context, state, child) => BusinessShell(child: child),
        routes: [
          GoRoute(
              path: '/business/dashboard',
              builder: (_, __) => const VendorDashboardScreen()),
          GoRoute(
              path: '/business/listings',
              builder: (_, __) => const VendorListingsScreen()),
          GoRoute(
              path: '/business/orders',
              builder: (_, __) => const VendorOrdersScreen()),
          GoRoute(
              path: '/business/more',
              builder: (_, __) => const VendorMoreScreen()),
          GoRoute(
              path: '/business/payouts',
              builder: (_, __) => const VendorPayoutsScreen()),
        ],
      ),

      // ── Rider ──
      GoRoute(
        path: '/rider/requests/:id',
        builder: (_, state) =>
            RiderRequestScreen(deliveryId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/rider/deliveries/:id',
        builder: (_, state) =>
            RiderDeliveryScreen(deliveryId: state.pathParameters['id']!),
      ),
      ShellRoute(
        builder: (context, state, child) => RiderShell(child: child),
        routes: [
          GoRoute(
              path: '/rider/dashboard',
              builder: (_, __) => const RiderDashboardScreen()),
          GoRoute(
              path: '/rider/deliveries',
              builder: (_, __) => const RiderDeliveriesScreen()),
          GoRoute(
              path: '/rider/earnings',
              builder: (_, __) => const RiderEarningsScreen()),
          GoRoute(
              path: '/rider/profile',
              builder: (_, __) => const RiderProfileScreen()),
        ],
      ),
    ],
  );
});

String _homeForRole(String role) {
  return switch (role) {
    'business_owner' => '/business/dashboard',
    'rider' => AppFeatures.riderApp ? '/rider/dashboard' : '/home',
    _ => '/home',
  };
}

/// Adapter to make Riverpod stream compatible with GoRouter's refreshListenable
class GoRouterRefreshStream extends ChangeNotifier {
  late final StreamSubscription<dynamic> _sub;

  GoRouterRefreshStream(Stream<dynamic> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
