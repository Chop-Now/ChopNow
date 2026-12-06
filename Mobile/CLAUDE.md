# ChopNow Mobile — always remember

This file is a living list of project-specific facts and conventions for this
Flutter app. Keep entries short and factual. Update it whenever corrected.

## Moringa redesign (Dec 2026) — current UI, supersedes the Stitch notes below

The whole UI was rebuilt again to the designer's 118 PNG frames (`docs/redesign/ref/<ID>.png`;
log, measurements and workflow in `docs/redesign/PROGRESS.md`; branch `feature/moringa-redesign`,
old UI tagged `pre-moringa-redesign`). Where the flow notes below say "Stitch", the frames are the
source of truth now. Facts that are not obvious from the code:

- Fonts are Anton (UPPERCASE headlines and prices, no emoji), Inter (body) and JetBrains Mono (eyebrows);
  Poppins only for the logo wordmark. Tokens are still `lib/ui/cn_tokens.dart` (forest `#0B3B2C`, Now Yellow,
  cream, Pepper for destructive). Shared kit: `CnHeaderPanel`, `CnTopBar`, `CnSheet`/`CnDialog` (+ `showCnChoiceSheet`),
  `CnSwitch`, `CnTextField`, `HairlineCard/Rows` (`features/profile/account_kit.dart`). Every sheet and dialog uses the kit.
- The rider app stays OFF (`AppFeatures.riderApp`); the frames J1-J7 were deliberately not built. Deliveries are the
  courier partner's (see below). The Browse map view (C4) IS built (`home/browse_map_screen.dart`, flutter_map + OpenStreetMap tiles through `cnTileLayer()` in `ui/widgets/shop_location_map.dart`, with the required "© OpenStreetMap contributors" credit `CnMapCredit` on every map; tiles are off under `flutter test` via `mapTilesAllowed`. CARTO's free basemap now demands an API key and paints "API KEY REQUIRED" across the map, so do not go back to it. OSM's tile policy is for light use: if the app grows, switch the one URL in `cnTileLayer()` to a paid host). Shops are drawn as `CnShopPin` (`ui/widgets/cn_shop_pin.dart`): a shop-in-location pin whose TIP is the coordinate (size it with `CnShopPin.sizeFor`, anchor with `CnShopPin.anchorFor` in the flutter_map `Marker`, never centre it). Labels follow zoom like Google Maps (`PinDetail.forZoom`: under 13.5 pin only, 13.5+ name, 15.5+ name and "from RWF" line; the selected pin always shows its name). Shop location during vendor sign-up/verification is a real tap-to-pin map (`ui/widgets/shop_location_map.dart`). Everything opens in-app: legal, help, contact and directions never send a person to the website (`AppLinks.openDirections`; only tel/mailto/sms, the store-update link and the delete-account page for Play stay external). KYC documents are PRIVATE (Cloudinary `authenticated` + signed expiring links, `Backend/utils/kycDocuments.js`; run `Backend/scripts/migrateKycToPrivate.js` for old ones).
- Order status words: a courier order out for delivery reads "On the way" (`order_display.dart`).
- Filters sheet (S02) is one scroll: sort chips (all 5 sorts), category, dietary, allergens, fulfilment cards, distance slider,
  Min/Max price boxes (empty = no limit). Search's "Sort by" opens the S12 choice sheet.
- Layout tests write comparison PNGs only with `--dart-define=SNAP=true --update-goldens` (gitignored `test/ui/goldens/snap/`);
  sheets sit at the bottom and dialogs in the middle of the tall test surface, so crop there when comparing.

## Design system (complete rebrand, in progress)

The app is being rebuilt screen by screen to match the approved Stitch design
("ChopNow Food Rescue App" project, design system "ChopNow Kigali"). This
**replaces** the old green/orange brand and the older Moringa palette in the
root `CLAUDE.md` for everything in `Mobile/`.

- **Tokens:** `lib/ui/cn_tokens.dart` — `CnColors` (exact Stitch tokens),
  `CnText` (Poppins type scale), `CnSpace`, `CnRadius`, `CnShadow`. New
  screens use these and nothing else; no ad-hoc hex values.
- **Widgets:** `lib/ui/widgets/` — `CnButton` (pill: filled / outlined /
  text), `CnLogoMark` / `CnLogoLockup` / `CnAppIconBadge` (logo with rounded
  edges, drawn from `assets/brand/logo_mark.svg`), `CnPageDots`.
- **Fonts:** Poppins is bundled in `assets/fonts` (no runtime font download).
  Icons are Material Symbols via `material_symbols_icons` (same names as the
  Stitch HTML, e.g. `Symbols.arrow_forward`).
- **Light only.** The design has no dark variant; `main.dart` forces light and
  caps system text size at 130%.
- **No legacy design left:** `AppColors`, `AppTypography`, `AppShadows`, `AppSpacing` and the old
  `shared/widgets` kit are deleted. `lib/core/theme/app_theme.dart` builds the Material theme straight
  from `CnColors` / `CnText` (light only). Use `lib/ui` for everything new.
- **Rebuilt so far:** splash, onboarding (3 slides), welcome, and all of flow 2
  (choose role, customer/rider account, vendor step 1 + 2, verify email, email
  verified, log in, 3-step password reset + success). Everything else is still
  the old UI until its flow is rebuilt.
- **Flow 3 (discovery) rebuilt:** Home, Search (suggestions, results, filters
  sheet, no results), Browse (category tiles), category list, Favourites (+
  empty), vendor store (+ guest "log in to add" sheet), and the consumer
  bottom bar. **Browse map: built later (see top of this file).** Originally not done (needed real map tiles and shop
  coordinates). Facts that are not obvious from the code:
  - The consumer bar is `CnBottomNav` (Home, Browse, Orders, Impact, Profile;
    dark forest bar, yellow active tab). Stitch drew it light on some screens
    and dark on others; the app uses dark everywhere. The cart is opened from
    the header bag, not a tab. `/impact` is now a shell route so the bar shows.
  - Data/filters live in `features/home/discovery_providers.dart`
    (`filterListings` is pure; Home, Search, Category and the filters sheet's
    live count all use it). Category chips map to the server's category keys
    (`fruit-veg`, `baked-goods`, `meals`, `dairy`, `beverages`, `pantry`);
    "Organic Veggies" and "Fresh Fruits" share `fruit-veg`.
  - Stitch's Dietary (Vegetarian/Vegan/Halal) and Fulfillment filters were NOT
    built: the backend stores neither. The sheet has "Avoid allergens"
    instead, which only hides deals whose shop lists that allergen. "Trending
    searches" are the titles of deals on offer now (the server has no trend
    data). Recent searches are kept on the phone (SharedPreferences).
  - Add-to-cart and favourite go through `listing_actions.dart`; a signed-out
    visitor gets `showGuestPrompt` (cn_guest_sheet.dart) instead.
  - Category tiles use a brand gradient plus a large emoji because the Stitch
    photos need a Google sign-in; drop real photos into the tile when ready.
  - Tests: `discovery_kit.dart` (fixtures + fake server), `home_test`,
    `search_test`, `browse_test`, `listing_display_test`,
    `discovery_layout_test` (every screen x 6 sizes x text 1.0/1.3),
    `discovery_visual_test` (goldens).
- **Flow 4 (product and cart) rebuilt:** product page (+ sold-out / over
  view with similar deals), the "Added to your cart!" sheet, and the cart in
  Pickup and Delivery modes. Facts that are not obvious from the code:
  - The cart owns the Pickup/Delivery switch (`fulfillmentProvider`) and a
    courier note (`deliveryNotesProvider`); checkout starts on that choice and
    sends the note as `deliveryDetails.instructions` (capped at 200 chars).
    The cart does NOT quote a delivery fee: the courier prices the exact
    address at checkout (see the Courier section), so the cart says so.
  - `/cart` is a root route (own back button and checkout bar), not a shell
    tab, so there is no second bottom bar under the checkout bar.
  - The product page shows only what the server has: allergens, CO2 saved,
    stock ("Only N left" at 5 or fewer), the pickup window. Stitch's
    Ingredients, Vegetarian badge and "Limit per customer" are not built (no
    such fields), and "Notify me when available" is not built (no endpoint).
  - Quantity is capped at the shop's stock; the product stepper adds N copies
    through `CartNotifier.addItem`, which also caps at stock.
  - Tests: `product_cart_test`, `flow4_layout_test`, `flow4_visual_test`.
- **Flow 5 (payment) rebuilt:** the Payment screen (`cart/checkout_screen.dart`,
  route `/checkout`), the Mobile Money number sheet, "Check your phone", the
  failure screen, and the order confirmation (paid pickup / paid delivery /
  pay in person). Facts that are not obvious from the code:
  - A mobile-money payment is one `PaymentSession` (`features/payment/
    payment_session.dart`): it places the order lazily (only after the person
    confirms their number, so closing the sheet creates nothing), asks
    `/payments/deposit` for the prompt, then watches the live order feed plus
    polling for 2 minutes. A retry after a failure reuses the same order; it
    never places a second one. The countdown counts one-second ticks, not the
    wall clock, so it is testable.
  - Only a provider-declined payment says "No amount was charged". A timeout
    says the order will update on its own if they did approve, because an
    approval can still arrive after our wait.
  - The number field refuses a number on the other network (MTN is 78/79,
    Airtel 72/73) before anything is created.
  - Checkout works out the selected address BEFORE building the quote
    signature; the old order priced a courier delivery twice on first open.
  - The old `showMobileMoneyPaymentSheet` is gone. "Complete payment" on an
    unpaid order (order_detail_screen) uses the same session + number sheet.
  - The confirmation reads the order (`orderNumber`, `pickupDetails.pickupCode`,
    `deliveryDetails.estimatedDeliveryTime`). The server has no delivery
    verification code, so Stitch's "Delivery verification code" card is not built.
  - Tests: `payment_checkout_test`, `payment_flow_test`, `flow5_layout_test`,
    `flow5_visual_test`. In widget tests, drive `session.start()` with pumps
    (awaiting HTTP directly hangs under the fake clock) and let a started
    session run out (`pump(3 minutes)`) so no timer is left pending.
- **Flow 6 (orders and tracking) rebuilt:** Order history (Active / Past), Order
  details, Track order, the Cancel sheet, the review ("Order delivered - rate"),
  Report a problem and Report received. Facts that are not obvious from the code:
  - Shared pieces are in `features/orders/widgets/order_kit.dart` (top bar with
    back / Help / profile, status pill, stepper, card, Help sheet). What an order
    prints (number, shop, steps, status words, refund wording, impact) is in
    `core/utils/order_display.dart`; filters and the reorder plan are in
    `core/utils/order_filters.dart`. Both are pure and unit-tested.
  - **The server does not send a listing's pickup window with an order.** It is
    read from the listings (`orderPickupWindowProvider`, one `/listings/:id` per
    item). This also fixes the Flow 5 confirmation, whose pickup window never
    showed in production.
  - The orders list is fetched with `limit=100` (the server default is 10).
    `Order.isActive` now includes `preparing` (such an order used to be in no tab).
  - Stitch features NOT built because the server has nowhere to keep them:
    review "highlight" chips (the server stores a 1-5 rating and a 500-char
    comment), a cancel reason (the server ignores a customer's reason), dispute
    photos (the server wants photo URLs and there is no customer upload route),
    and the rider's live name/number for a courier booking (a courier delivery
    has a booking reference and the delivery help line instead; a name, number
    and live point appear only when the delivery record has them).
  - Stitch's support address `support@chopnow.com` is a placeholder in the
    backend. Support phone/email come from `GET /settings/public`
    (`supportPhone`, `supportEmail`); a line is hidden when the server has none.
  - The cancel sheet only promises a refund for a mobile-money order that was
    really paid, and says "as the payment provider allows" (no time promise);
    the amount shown is "You paid", not a refund figure.
  - "Reorder" adds only what is still on offer (each listing re-read, capped at
    its stock), says what was left out, and opens the shop if nothing is left.
  - `/orders/:id/tracking` shows the order itself for a pickup order; the map
    draws only real points (delivery record or shop/drop-off coordinates), none
    invented. "Pickup QR" encodes the 6-character pickup code.
  - The report's case reference is the last 6 characters of the dispute id (the
    server has no ticket number). Text uses plain "CO2" (no subscript two):
    Poppins has no subscript-2 glyph.
  - Tests: `order_display_test` (pure rules), `orders_test` (behaviour with a fake
    server; uses `helpers/orders_host.dart` / `orders_kit.dart`),
    `flow6_layout_test` (every screen x 6 widths x text 1.0/1.3),
    `flow6_visual_test` (goldens). Behaviour tests use a tall surface because a
    ListView builds only what is on screen.
- **Flow 7 (impact) rebuilt:** My Impact (`/impact`, a shell tab), Impact over
  time (`/impact/over-time`), Your Badges (`/impact/badges`) with the badge
  detail sheet, and How we calculate impact (`/impact/how-it-works`). The old
  `impact_dashboard_screen.dart` is gone. Facts that are not obvious from the code:
  - Data: `GET /analytics/impact/my` (totals + the last 12 months) typed as
    `Impact` (`core/models/impact_model.dart`, `impactProvider`), and the public
    `GET /analytics/impact/methodology` as `ImpactMethod`. A signed-out visitor
    never asks the server (My Impact shows "Log in to see your impact").
  - **The server has no badge system and never records when a badge was earned.**
    Badges are worked out in `core/utils/impact_badges.dart` from the real totals
    (First Rescue 1 meal, Food Waste Warrior 20 meals, Carbon Crusader 50 kg
    CO2e, Kigali Legend 100 meals). A badge is earned when the total passes its
    target; no earned-on date and no "Verified" are shown. Stitch's other badges
    (Kimironko Hero, Weekend Savior...) depend on data we do not have.
  - Impact over time offers Week and Month only. Month = the server's 12 months;
    Week = the last 7 days built from the person's own completed orders
    (`order.impact`, by completion day). Stitch's Year tab is not built: the
    server reports only 12 months, so there is no honest per-year figure.
  - Recent rescues come from the orders list (completed orders with `impact`).
  - **The factor table is the server's**, not Stitch's (Stitch invented
    categories such as "Organic Veggies"/"Instant Food" and numbers). Categories
    the server marks `basis: estimate` get a "*" and a footnote. The text says
    methane avoided from landfill is NOT counted (it is not), unlike Stitch's copy.
  - "Share my impact" uses share_plus with only real totals (`shareText`).
  - Text uses "CO2" (Poppins has no subscript two); `Order` impact figures are
    already net of refunds (`reversedFraction`).
  - Tests: `impact_logic_test` (model, badges, series, formats), `impact_test`
    (behaviour, fake server), `flow7_layout_test` (every screen x 6 widths x text
    1.0/1.3, big numbers, long names), `flow7_visual_test` (goldens).
- **Flow 8 (account, notifications, help) rebuilt:** Notifications (list, detail,
  empty), Profile hub (`/profile`, a shell tab), Account settings, Edit profile,
  Change password, Delete account; Help & FAQ, Contact us + Message sent, Privacy
  Policy, Terms of Service, Sell Surplus. Shared pieces: `features/profile/
  account_kit.dart` (top bar, card, settings row, avatar). Facts that are not
  obvious from the code:
  - **Notification tabs/times/actions are pure rules** in `core/utils/
    notification_display.dart` (server types are `Backend/models/Notification.js`).
    A card only offers an action ("View code", "Receipt", "Review"...) when the
    server linked an order/listing. The list asks for 100 (server default is 20).
    The detail screen reads `GET /notifications/:id` (marks it read) and, for
    `order_ready`, reuses `PickupPassCard` / `OrderShopCard` from the order screen.
  - **Change password has two steps.** Stitch drew one form; the server verifies the
    current password and EMAILS a 6-digit code (`/users/profile/password/request-otp`),
    then takes code + new password. When it succeeds the server invalidates every
    token, so this device signs out and the login screen shows `loginNoticeProvider`.
  - **Delete account is real now** (`DELETE /users/profile`; the old screen only said
    "email us"). Wording is what the server does: profile/cart/favourites/notifications
    are deleted, past orders and payments STAY on record, and it refuses (409, reason
    shown) while an order is in progress or a shop has money owed. Stitch's "all order
    history erased" would have been untrue. Apple's token revocation is still open
    (see Sign in with Apple above).
  - Not built from Stitch: Edit profile's "Country & City" and "Preferred
    Neighborhood" (the server stores neither) and "MoMo Verified"; FAQ "Was this
    helpful?" thumbs (nowhere to store them); the Contact "Priority" row. The old
    "Active sessions / Sign out all" dialog is gone (it only signed out this device).
    Kept beyond Stitch: My addresses and Switch role on Profile.
  - **Privacy and Terms are the website's full text, not Stitch's summary.**
    `tool/gen_legal_content.py` converts `Frontend/src/Pages/{PrivacyPolicy,
    TermsOfService,FAQ}.jsx` into `lib/features/help/legal_content.dart`. After the
    website text changes, run `python tool/gen_legal_content.py` from `Mobile/`;
    `test/legal_content_test.dart` fails until you do. The FAQ also has two payment
    answers written for the app (`faq_data.dart`).
  - Contact posts `{name, email, message, subject, orderNumber}` to `POST /contact`
    (subject and order number are new, optional); the server returns a `reference`
    (MSG-XXXXXXXX) that is also in the support email, shown on "Message sent".
    Support email/phone come from `GET /settings/public` and are hidden when unset.
  - `/help`, `/contact*`, `/legal/*` and `/sell` are open to signed-out visitors
    (store reviewers open the privacy policy). The profile screen shows the app
    version from `AppConstants.appVersion` (a test keeps it equal to pubspec).
  - "Register your business" on Sell Surplus: signed out -> vendor sign-up; a signed-in
    customer confirms, gets `business_owner` (`add-role` + `switch-role`) and goes to
    `/business/create`; a vendor goes to the dashboard.
  - Tests: `notification_display_test`, `legal_content_test` (pure + website sync),
    `flow8_test` (behaviour, fake server), `flow8_layout_test` (every screen x 6
    widths x text 1.0/1.3), `flow8_visual_test` (goldens). In widget tests the helper
    signs in AFTER the screen is built and the app's start-up auth check can sign the
    test user out again, so `flow8_test.dart`'s `open()` re-asserts the sign-in.
- **Flow 9 (vendor) rebuilt:** verification (9A), dashboard + listings (9B), orders,
  payouts, reviews, analytics, More & Settings (9C). The old vendor screens, `biz_ui.dart`
  and the old create-business screen are gone. The vendor bottom bar is `CnBottomNav` with
  `kVendorTabs` (Home, Listings, Orders, Payouts, More); `BusinessShell` wraps those five.
  Reviews, Analytics, Shop profile, order details, the scanner and the listing forms are
  ROOT routes (own back button, no bar). Facts that are not obvious from the code:
  - **Numbers are worked out on the phone from the server's lists.** Dashboard = newest 100
    orders (`vendorOrdersProvider`) + the shop's listings (`vendorListingsProvider`, limit 500),
    pure rules in `core/utils/vendor_dashboard.dart` (Kigali = UTC+2, "today" is Kigali's day).
    Monthly impact on the dashboard is therefore limited to those 100 orders. Analytics is the
    exception: it asks `GET /analytics/business/series?range=week|month|year` (server buckets).
  - `vendorOrderFeedProvider` keeps orders live (socket `new_order` / `order_status_updated`, joins
    the shop room, plus a 45 s poll); watch it on any vendor order screen. Tests dispose it by
    unmounting (`closeOrderSocket`), so no timer is left pending.
  - **Store hours** (`businessHours`) drive "Store Open / Closed" (`storeState`). Stitch's "Store
    Controls" is the weekly-hours editor (`store_hours_sheet.dart`); opening hours alone do not
    stop orders. The separate "Take new orders" switch (`Business.acceptingOrders`, backend checkout
    guard) does: see "Security hardening facts".
  - **Listings:** statuses are `draft` (new, backend-added), `active`, `inactive` (= Paused),
    `sold_out`, `expired`, `deleted`. A card's tab is worked out by `tabOf` (an "active" listing
    past its window or with 0 stock shows as Expired / Sold out). New listing = create as a DRAFT
    first, upload the live camera photo, then PUT status `active`; a failure part-way leaves a
    draft and a retry reuses `ListingDraft.createdId` (never a second listing). The photo comes
    only from the camera (the server wants live photos). Stitch's "Repeat daily" is NOT built
    (no server field). The pickup window is the server's `timeWindow`: customers see the listing
    only inside it. "N left of M" shows "N left" (the server keeps no starting quantity).
  - **Orders:** four tabs (Pending / Preparing / Ready / History) from `ordersTabOf`; an order
    awaiting mobile-money payment is hidden. The pickup window comes from each item's populated
    `listing.timeWindow` (`orderWindow`). The packing checklist is local only (the server has no
    such state); marking ready with unticked items asks first. Delivery buttons, courier
    booking warning, "ChopNow marks it delivered" and the help line are the Courier-section rules.
  - **Pickup codes are 6 hex characters** (`crypto.randomBytes(4).hex.slice(0,6)`), not Stitch's
    "KGL" + digits. The scanner is behind `PickupScanner` (`pickupScannerFactoryProvider`) so tests
    stand in for the camera; a scanned QR counts only if it is EXACTLY 6 letters/digits
    (`pickupCodeFromScan`, never cut down from a longer string).
  - **Payouts** follow the server, not Stitch's "weekly settlement": the shop REQUESTS a payout
    (`POST /payouts/request {amount, method}`) subject to the minimum, one request per interval,
    and a hold period after each order (all from `GET /payouts/me`). The destination is only
    "complete" by the server's own rule (`destinationOf`); changing it needs the emailed 6-digit code
    (`/users/request-sensitive-change-otp` then `/verify-sensitive-change-otp`, then PUT `payoutInfo`,
    keeping the other method's saved details). "Download statement" shares a CSV of
    `GET /payouts/ledger` through the share sheet (`statementSharerProvider`).
  - **Reviews** list `GET /reviews/business/:id?limit=200` (average and bars come from those
    loaded; the total is the server's) and reply with `POST /reviews/:id/response {comment}`
    (max 500, a second reply overwrites the first = "Edit reply").
  - Shop profile edits name, description, phone and logo; the ADDRESS and map point are not
    editable (the server ignores them), so the screen points to support.
  - Sell Surplus / "Add your shop" (`/business/create`, `CreateShopScreen`) makes the shop record
    (no map point) and continues to verification, which collects the point and document.
  - Tests: `vendor_*_test` (pure rules), `ui/flow9a_*`, `flow9b_*`, `flow9c_*` (behaviour with a
    fake server + layout at 6 sizes x text 1.0/1.3), `create_shop_test`. Backend:
    `Backend/tests/salesSeries.test.js` runs without a database
    (`npx jest --config '{"testEnvironment":"node","testMatch":["**/tests/salesSeries.test.js"]}' --rootDir .`).
- **Flow 11 (system states) rebuilt:** offline, page not found, something went wrong,
  maintenance, update required, session ended, the first-run location question, "Location is
  off" (with a typed-address fallback) and the notification question. Screens are plain widgets in
  `features/system/system_screens.dart`; the logic is `features/system/system_flows.dart` and
  `core/system/system_state.dart`. Facts that are not obvious from the code:
  - `SystemGate` (in `MaterialApp.builder`) covers the whole app with Offline / Maintenance /
    Update. The state comes from `SystemNotifier`: connectivity_plus (offline only when the PHONE
    has no connection, never because Render is cold-starting), `GET /settings/public`
    (`maintenanceMode`, `minimumAppVersion`), and `SystemEvents` hooks the API client fires on a
    503 + `maintenanceMode` or a connection error. Offline lifts by itself when the phone is back.
  - **Forced update** = `PlatformSettings.minimumAppVersion` ("1.2.0", empty = none, backend-added,
    editable through the admin settings). The app compares with `AppConstants.appVersion`
    (`versionIsOlder`). "Update now" opens `AppLinks.storePage` (Play Store link; iOS opens the
    website until the App Store listing id exists: set it there when the app is listed).
  - **Session ended:** the API client ends a session ONLY when the server rejects the refresh token
    (401/403 from `/refresh`) on a request that carried a token. A network failure or a real error on
    the retried request never signs anyone out (it used to wipe the login on any retry error).
    `AuthNotifier` then goes unauthenticated and sets `sessionExpiredProvider`; the router sends the
    person to `/auth/session-expired` until they log in. At start-up an expired login goes to the
    normal login screen instead.
  - **Location:** the phone's own prompt is shown only by the "Find surplus food near you" screen
    (`/location/allow`, first Home visit, once). `currentPositionProvider` never prompts by itself
    any more; a typed address (`manualLocationProvider`, saved in SharedPreferences, geocoded and
    kept inside Rwanda) wins over GPS. "Location is off" on Home opens `/location/off`.
  - **Notifications:** `NotificationService.initialize()` no longer asks at start-up. The "Stay in the
    loop" screen (`/notifications/allow`, signed-in, once, only if the status is `notDetermined`)
    calls `askPermission()`. iOS still has no push (no paid Apple account), so it is never asked.
  - Unknown routes show "page not found" (`errorBuilder`); in release a widget that fails to build
    shows a kind message instead of the grey box (`friendlyErrorWidget`).
  - Tests: `system_state_test` (versions, state machine, API client events), `ui/flow11_test`
    (behaviour), `ui/flow11_layout_test` (every screen x 6 phone sizes x text 1.0/1.3).
- **Flow 10 (rider) rebuilt:** onboarding (10A: landing, vehicle, identity, photos, pending,
  not approved), and the rider app (10B: Home, new request, the five delivery pages, Earnings,
  Deliveries, Profile). The old rider screens and `active_delivery_screen` are gone. Facts that are
  not obvious from the code:
  - The rider bar is `CnBottomNav` with `kRiderTabs` (Home, Deliveries, Earnings, Profile).
    New request (`/rider/requests/:id`) and the delivery (`/rider/deliveries/:id`, by DELIVERY id,
    not order id) are root routes.
  - `/become-rider` is ONE screen that follows `user.riderStatus` (none -> landing + 3 steps,
    pending, rejected -> "Update my details", approved -> opens the rider home, adding/switching
    the role). The server's `apply-rider` needs BOTH photos again on a re-application, and asks for
    the account phone (the screen only asks when the account has none). NIDA = 16 digits; plate only
    for motorcycle/car (`core/utils/rider_application.dart`).
  - **Server model:** a delivery is `pending` (no rider) -> the rider self-assigns
    (`PATCH /deliveries/:id/assign`, 409 if someone was quicker) -> `assigned` -> `picked_up` ->
    `in_transit` -> `delivered`, one step at a time (so "Picked up & Start Delivery" sends two
    PATCHes). There is no decline on the server: Decline/time-out only hides the request on this phone
    (`declinedRequestsProvider`); the 45 s countdown is local. Online/offline is
    `PUT /rider/availability`; lists are polled every 15 s while online (`riderFeedProvider`).
  - **Not built (no server basis):** the 4-digit "customer confirmation code" on Complete Delivery
    (the server has none; the rider hands over and confirms, with an optional proof photo via
    `POST /deliveries/:id/proof`), turn-by-turn guidance (the page shows straight-line distance and
    time and opens the phone's map app for directions), a pickup photo, "Active hours", and a rider
    rating (the server reports none).
  - Location: while a delivery is open the rider's position is posted to
    `PATCH /deliveries/:id/location` at most every 15 s; if the position stream fails a banner says
    the customer cannot follow the delivery. Tests inject the stream (`riderPositionStreamProvider`);
    tests that load Home or the request page must install `FakeGeolocatorPlatform` because the
    position provider otherwise waits forever under `flutter test`.
  - Earnings reuse the vendor payout machinery (`/payouts/me`, the request sheet, payout rules); a
    rider is paid to the phone on their rider profile (the server decides), so there is no "Change
    method" row. `GET /rider/earnings` gives today / this week / Monday-first daily bars.
  - Tests: `rider_application_test`, `rider_delivery_test` (pure), `ui/flow10a_test`,
    `ui/flow10b_test` (behaviour), `ui/flow10b_layout_test` (every screen x 6 sizes x 1.0/1.3).
- **Flow 2 facts that are not obvious from the code:**
  - Sign-up screens are in `lib/features/auth/`. Rider signs up on the same
    form as a customer, then `addRiderRole()` and `/become-rider`.
  - The sign-up call signs the person in immediately, so the router
    (`_isSignedInAuthFlow`) lets a signed-in person stay on
    `/auth/register/account`, `/auth/register/vendor/location`,
    `/auth/verify-email` and `/auth/email-verified`. Any other `/auth/*` path
    sends a signed-in person home. Add new post-sign-up screens to that list.
  - Email verification is by emailed **link** (not a typed code); the verify
    screen resends it and re-reads the profile ("I have verified my email").
  - Vendor sign-up = `registerAsBusinessOwner` (adds the role with
    `switchToNew: true`, otherwise the server keeps them on "consumer" and
    `/business/*` bounces to `/home`) then `createBusiness`. If the account is
    made but the shop fails, the screen stays signed in and the button becomes
    "Save my shop", which retries only the shop. A shop is sent a map point
    only if a real one was found (GPS or geocoded inside Rwanda); never a guess.
  - Password reset checks the code with `/users/verify-reset-otp` (does not use
    the code up) before the new-password step; the server also requires a
    lowercase letter, so the checklist has a fourth row beyond Stitch's three.
  - Login dropped the old "who's chopping" role step and the phone-OTP tab (not
    in the Stitch design); the server's active role decides where you land.
  - `CnTextField` switches every `InputDecoration` border off explicitly: the
    app theme sets enabled/focused borders and `InputDecoration.collapsed`
    does not override them, which drew a second outline inside each field.
- **Deliberate deviations from Stitch (flow 2):** type cards and role subtitles
  wrap instead of truncating; the verify-email envelope is Now Yellow (Stitch's
  dark gold nearly vanishes on the forest tile); the vendor map preview is a
  drawn street map, not a photo; the logo mark has rounded edges (requested).
- **Tests:** `test/ui/auth_flow_test.dart` (behaviour, fake server),
  `auth_layout_test.dart` (every screen x 6 phone sizes x text 1.0/1.3),
  `auth_visual_test.dart` (goldens, `--run-skipped --tags golden`). Tests that
  sign in must close the real Socket.IO client (`testAuth` helper), or the test
  ends with a pending 20 s timer.
- **Git safety:** tag `pre-stitch-ui-replacement` marks the last commit with
  the old UI (`git checkout pre-stitch-ui-replacement -- Mobile/lib` to see it).
- **Visual snapshots:** `flutter test --run-skipped --tags golden
  --update-goldens test/ui` writes PNGs to `test/ui/goldens/` for comparison
  with Stitch. They are skipped in normal runs (font rendering differs by OS).
- **Stitch reference:** a screen's exact HTML/CSS can be copied from Stitch
  with Export → Code to Clipboard (one screen at a time, max 16 per export).
  The hero photos in Stitch need a Google sign-in; capture them from the
  canvas instead of downloading the links.

## The rider app is NOT in this build (Dec 2026)

Deliveries use the outside courier partner (Moving Man), same as the website.
`AppFeatures.riderApp` (`lib/core/utils/app_features.dart`) is **false**:

- No rider option on sign-up, no "Become a rider" card on Profile, no Rider in the
  role switcher; `/rider/*` and `/become-rider` are closed (`riderGate` in the router
  sends them to `/home`); a rider account lands on the customer home and the splash
  switches it back to the customer role.
- The courier has no tracking or status API. What the app shows for a delivery is the
  courier booking reference, the ETA the courier quoted, the delivery help line
  (`courierHelpPhone`) and the address; the shop "sends it out" (books the rider) and
  ChopNow marks it delivered. Do not build a live rider map for courier orders.
- The rider screens, models and tests stay in the code behind the switch for a later
  build. Tests that need them call `AppFeatures.setRiderApp(true)` and reset it.
  `test/app_features_test.dart` covers the gating.
- iOS permission texts and the privacy answers do not mention riders any more.

## Stack

- Flutter, Riverpod for state, GoRouter-style router in `lib/core/router`.
- Backend: Node/Express + MongoDB (Mongoose) + JWT auth — **not** Supabase,
  **not** Firebase Auth. Firebase is used only for FCM push notifications.
- Payments: pawaPay (MTN MoMo / Airtel Money, Rwanda). No card numbers or
  MoMo PINs ever pass through the app or backend — pawaPay handles that via
  the mobile money USSD/push flow. Webhook is verified with RFC-9421
  cryptographic signatures (`Backend/utils/pawapaySignatures.js`).
- Image/doc uploads go to Cloudinary via the backend (`multer` in memory,
  never written to disk). Client uses `image_picker` with `imageQuality`
  compression only — no explicit post-compression byte-size cap yet.

## Backend connection

- Default `apiBaseUrl`/`socketUrl` (`lib/core/utils/constants.dart`) point at
  the **production API on our own domain** (`https://api.chopnow.app`, switched 6 Dec 2026), not a
  local server. `api.chopnow.app` is a CNAME to the Render service (`chopnow-backend.onrender.com`)
  with a valid certificate; `/ready`, the API, Socket.IO and CORS all answer through it. `flutter run`
  works with zero local setup — no backend needs to be started on the dev machine. It shares one
  MongoDB Atlas DB with the web app and every teammate's mobile build, so data added by anyone
  shows up for everyone. The pawaPay callback is NOT this URL: it stays on `onrender.com` (set in the
  pawaPay dashboard). The website is unaffected: it reaches the API through the Vercel `/api` rewrite
  (same-origin on purpose) and only uses `VITE_API_URL` for Socket.IO.
- Render free tier cold-starts after inactivity (~30-50s to wake up on first
  request) — a "timeout" on the very first request after a while can just be
  that, not a real bug. `connectTimeout`/`receiveTimeout` are 30s each.
- To point at a local backend instead (e.g. testing backend changes before
  they're deployed): run the backend with `npm run dev` in `Backend/` (it
  uses port 5001, not 5000 — 5000 conflicts with macOS's AirPlay Receiver),
  then launch the app with:
  ```
  flutter run --dart-define=API_BASE_URL=http://<your-lan-ip>:5001/api/v1 \
              --dart-define=SOCKET_URL=http://<your-lan-ip>:5001
  ```
  Use your Mac's LAN IP (`ipconfig getifaddr en0`), not `10.0.2.2` — that
  alias only works on the Android emulator, not iOS. LAN IP is DHCP-assigned
  and can change across reconnects.
- **This local override works on iOS but is blocked on Android.**
  `android/app/src/main/AndroidManifest.xml` sets
  `android:usesCleartextTraffic="false"`, so any plain `http://` URL fails
  silently on Android. To test a local backend from Android you must either
  put the backend behind HTTPS (e.g. an ngrok/Cloudflare tunnel — preferred),
  or temporarily flip that flag to `true` and never commit that change.
  This is also why the old `http://10.0.2.2:5000` default could never have
  worked on Android as shipped.

## Auth / secure storage

- Access token, refresh token, userId, active role: **always**
  `flutter_secure_storage` (`lib/core/services/auth_service.dart`), never
  `SharedPreferences`.
- `LocalStorageService` (SharedPreferences) is explicitly for non-sensitive
  data only: cart, theme, FCM token cache, notif prefs, last known location.

## iOS push notifications (FCM)

- Currently **disabled on iOS** via `_fcmSupported` flag in
  `lib/core/services/notification_service.dart` — the project has no paid
  Apple Developer Program membership, so the Push Notifications capability
  can't be provisioned (Apple blocks it for free/personal team accounts).
- `ios/Runner/Runner.entitlements` (aps-environment) and
  `UIBackgroundModes: remote-notification` in `Info.plist` are already wired
  up in the Xcode project (`CODE_SIGN_ENTITLEMENTS` set for all 3 build
  configs) — ready for whenever a paid account is added. At that point,
  remove/relax the `_fcmSupported` iOS gate to re-enable.
- Android push is unaffected and works normally.
- Notification setup (`NotificationService.initialize()` in `main.dart`) must
  **never throw uncaught** — it's awaited directly in `main()` before
  `runApp()`, so an unhandled exception there hangs the app on the splash
  screen forever. Always wrap risky calls (`getToken`, `getAPNSToken`, etc.)
  in try/catch.

## iOS project

- Always open `ios/Runner.xcworkspace` in Xcode, never `Runner.xcodeproj` —
  the project uses CocoaPods, and opening the bare `.xcodeproj` skips Pods
  integration.
- `mobile_scanner` is pinned to `^7.4.0` (bumped from `^5.2.2`) — the old
  version's GoogleMLKit dependency conflicted with `firebase_messaging`'s
  required `GoogleDataTransport` version in CocoaPods dependency resolution.
  Don't downgrade it without checking that conflict is still resolved.

## Android project

- `MainActivity` **must** extend `FlutterFragmentActivity`, not
  `FlutterActivity` — `local_auth`'s biometric prompt requires a
  `FragmentActivity` host and fails at runtime otherwise. Don't "simplify"
  it back. (`USE_BIOMETRIC` needs no app-level declaration; the plugin's own
  manifest merges it in.)
- `android/gradle.properties` carries `android.builtInKotlin=false` and
  `android.newDsl=false`, added by Flutter's migrator. These are
  load-bearing: several plugins (`mobile_scanner`, `local_auth_android`,
  `camera_android_camerax`, `share_plus`, `shared_preferences_android`) still
  apply the Kotlin Gradle Plugin, and the build warns that future Flutter
  versions will reject that. Don't delete these lines until those plugins
  ship Built-in Kotlin support.
- `usesCleartextTraffic="false"` — see the Backend connection section; all
  Android traffic must be HTTPS.

## GoRouter + ShellRoute + dialogs (crash class, fixed but stay alert)

- Bottom-nav tab switches (`ConsumerShell`, and the Rider/Business shells) use
  `context.go(tab.path)`, which **replaces** GoRouter's whole page stack
  rather than pushing. So a bottom-nav tab is frequently the _only_ page
  GoRouter knows about (`currentConfiguration` has exactly 1 entry).
- `showDialog` / `showCupertinoDialog` default to `useRootNavigator: true`,
  which pushes onto GoRouter's own Pages-API navigator. GoRouter tracks every
  route on that navigator to keep its internal page list in sync — closing
  such a dialog when the stack has only 1 page confuses GoRouter into
  thinking its last real page was removed, and it crashes with:
  `_AssertionError ('currentConfiguration.isNotEmpty': You have popped the
last page off of the stack...)`.
- Fix applied everywhere in the app: every `showDialog`/`showCupertinoDialog`
  call now passes `useRootNavigator: false`, so dialogs live on the local
  (shell) navigator instead. `showModalBottomSheet` already defaults to
  `useRootNavigator: false`, which is why the role-switcher bottom sheet
  never had this bug.
- **Always pass `useRootNavigator: false` on any new `showDialog` /
  `showCupertinoDialog` call added anywhere in this app** — this isn't
  optional style, it's what prevents this crash class from coming back.
- Separately, `ConsumerShell` is wrapped in `PopScope(canPop: false, ...)` to
  stop system back gestures (iOS edge-swipe, Android back button) from
  reaching GoRouter's pop with nothing left to pop to — a related but
  distinct mechanism from the dialog issue above; both are needed.
- Any route reached via `context.go(...)` (not `.push(...)`) from inside a
  tab screen has this same latent single-page-stack risk even outside the
  shell (e.g. `/impact` used to be `.go()`'d and had no working back button —
  fixed by switching its callers to `.push('/impact')` instead).

## Logging / PII

- Every `debugPrint`/log call must be gated behind `if (kDebugMode)` — this
  is the project's actual mechanism for "no logs in production" (Dart tree-shakes
  the dead branch in release builds), not manual removal before shipping.
- Never log raw email, phone, password, token, OTP, or payment details, even
  behind `kDebugMode` — log an event name / boolean / length instead.

## Input sanitization (backend)

- `Backend/middleware/sanitizeInput.js` runs globally on every request body
  string field via `sanitize-html` with an empty allowlist (strips all HTML
  tags from everything, not just specific fields like review text).
- `Backend/middleware/auth.js` — `protect` (JWT verify) + `authorize(...roles)`
  gate every sensitive route. Payment/payout routes are already `protect` +
  role-gated; don't add new sensitive routes without both.

## Known gaps / open items (not yet fixed)

- Business verification documents (ID, business license) uploaded via
  `Backend/middleware/uploadDocs.js` go to Cloudinary through the same
  upload path as public images — no evidence of `type: 'private'` /
  `access_mode: 'authenticated'` / signed delivery URLs. These are
  potentially sensitive KYC documents living at guessable-but-unlisted
  public Cloudinary URLs. Worth revisiting if this becomes a compliance
  concern.
- No explicit max-file-size-after-compression check on the client (only
  `imageQuality` percentage via `image_picker`); server caps raw upload at
  5MB (images) / 10MB (docs) via `multer`, which is the real enforcement
  point, but there's no guaranteed post-compression byte target.

## Sign in with Apple + public links

- Apple requires Sign in with Apple wherever another third-party login (Google) is offered.
  iOS only: `lib/core/services/apple_auth_service.dart` + `AppleAuthButton`, shown under the Google
  button on the login and sign-up screens. The app sends Apple's identity token and the raw nonce to
  `POST /users/apple-login`; the backend (`Backend/utils/appleAuth.js`) verifies signature, issuer,
  audience (`APPLE_CLIENT_ID`, the bundle id `com.chopnow.chopnow`), expiry and nonce. With
  `APPLE_CLIENT_ID` unset the route answers 503, so the feature is off until it is set on the server.
- `ios/Runner/Runner.entitlements` carries `com.apple.developer.applesignin`. Like push, it needs a
  PAID Apple Developer team to provision; builds on a free personal team will not sign.
- **Not done yet:** when an account that signed in with Apple is deleted, Apple wants its token
  revoked through their REST API (needs a Sign-in-with-Apple key `.p8`, Key ID and Team ID from the
  paid account). Until then deletion removes our data but does not call Apple.
- All website links live in `lib/core/utils/app_links.dart`. `test/app_links_test.dart` reads
  `../Frontend/src/App.jsx` and fails if a link points at a page the website does not serve (the app
  used to link `/privacy` and `/terms`, which 404; store reviewers open the privacy link).

## Courier deliveries, vendor rules, money (brought up to date with the server, Nov 2026)

The server changed a lot after the app's last update (Oct 6); these are the rules the app now follows.
Backend commits: b3a0e54 (Moving Man courier), d07e8fd (vendor requirements), 1f1e86b (money kept apart),
19a066f (ChopNow confirms courier deliveries, help line).

- **A delivery is priced and booked for an exact map spot.** `checkout_screen.dart` sends the selected
  address's real coordinates with the quote (the server returns the courier's price, distance and time)
  and the checkout, plus a Rwandan mobile the rider can call (`recipientPhone`, `+250…` form).
  **Never guess a location.** The app used to save a made-up Kigali point when an address could not be
  found (customer addresses and shops); `lib/core/utils/delivery_spot.dart` now refuses it, and also
  flags addresses already saved with the old made-up points (`legacyFallbackCoordinates`,
  `legacyShopFallbackCoordinates`). A courier quote can take ~10 s per shop, so delivery quotes and
  checkouts use a 90 s timeout.
- **Phone rules** are a port of `Backend/utils/phone.js` (`rwanda_phone.dart`);
  `test/rwanda_phone_test.dart` holds a table generated by running the server's own function.
- **Orders:** the server sends `fulfillmentType` (not `deliveryType`) and `pricing.total` (not `total`).
  `lib/core/utils/order_helpers.dart` reads orders and decides which buttons a shop sees
  (`vendorActionsFor`) and which tab an order belongs in (`vendorTabFor`).
- **Shops:** a delivery is "sent out" (this books the courier rider; once booked the order can no longer be
  cancelled) and then ChopNow, not the shop, marks it delivered (`ADMIN_CONFIRMS_DELIVERY`); a shop sees
  only its food money (`pricing.vendorAmount`), never the delivery fee. Declining/cancelling uses
  `PUT /orders/:id/cancel` with an optional reason; `'cancelled'` cannot be set through the status route
  (the old Reject button tried, and was refused). `out_for_delivery` orders stay visible under Active.
- **Customers:** `DeliveryInfoCard` shows the address, the courier booking reference, the delivery help line
  (`courierHelpPhone` from `GET /settings/public`, default +250 781 727 394) and a "Call shop" button.
- **Vendor sign-up:** a shop needs a document, a REAL map location in Rwanda and a Rwandan mobile before it
  can be reviewed (server: `Backend/utils/businessReadiness.js`). `shopLocationProblem` uses the server's
  own wording. Creating a shop sends no location unless a real one was found.
- **Payout details:** changing them needs a 6-digit code emailed to the owner
  (`/users/request-sensitive-change-otp` then `/users/verify-sensitive-change-otp`, then the save);
  without it the server answers 403 `PAYOUT_CHANGE_NEEDS_CODE`.
- **Errors:** show the server's own message with `ApiException.fromDioError(e).message`, never
  `e.toString()` (that is Dio's raw text).
- **Not done / still to check on a real device:** the rider role's screens were left as they were (a courier
  delivery has no app rider); the new screens were tested with fakes, not on a phone.

## Backend additions for the app (Nov 2026) - these REPLACE the "not built" notes above

The Stitch features that were left out because the server could not store them
are now built. Every backend change is additive (new optional fields and
endpoints, nothing renamed or retyped), so the web app is unaffected.

| Feature | Backend | App |
| ------- | ------- | --- |
| Dietary tags, ingredients, limit per customer | `Listing.dietary` (vegetarian, vegan, halal, gluten-free), `.ingredients` (500), `.limitPerCustomer` (1-100); limit enforced in `checkoutService.buildQuote` across a person's non-cancelled orders | Filters sheet "Dietary preferences" (client-side, vegan counts as vegetarian); product page badges, Ingredients card, "Limit N per customer" stepper cap; cart cap (`Listing.maxPerCart`) |
| Fulfillment filter | the existing vendor-set `Listing.fulfillment`; checkout already refuses delivery for a "pickup" listing | Pickup (= everything) / Delivery (= `fulfillment == delivery`) cards |
| Notify me when available | `StockAlert` + `GET/POST/DELETE /listings/:id/notify-me`; fired (once) when a shop restocks/reactivates or a cancelled order puts items back; new notification type `listing_back_in_stock` | button inside the sold-out product card |
| Trending searches | `SearchTerm` (cleaned words + a daily count, no user data, 30-day TTL), `GET /listings/trending` (a word needs 3+ searches) | Search "Trending searches in Kigali" (hidden until the server has some) |
| Cancel reason | `Order.cancellation {by, reason, at}`, saved by `PUT /orders/:id/cancel` | reason list on the cancel sheet (none preselected, optional) |
| Dispute photos + ticket number | `POST /disputes/evidence` (images, max 3 x 5 MB, Cloudinary), `evidence` accepts only our Cloudinary https links; `Dispute.ticketNumber` (TKT-XXXXXXXX) | add-photos grid (image_picker), receipt shows the ticket |
| Review highlights | `Review.tags` from `config/reviewTags.js`, `GET /reviews/tags` | highlight chips ("Fast Delivery" only for delivery orders) |
| Pickup window on orders | `timeWindow` added to the order listing populate | used first; `orderPickupWindowProvider` is the fallback for an older server |
| Browse map point | shop `location` added to the listing populate | used by the Browse map view (built) |
| Badges with dates, Week/Year impact | `GET /analytics/impact/badges` (earned-on date worked out from counted orders, nothing stored), `GET /analytics/impact/series?range=week\|month\|year` (Kigali time) | server badges ("Earned 12 Oct"); Week/Month/Year; both fall back to the old local logic on an older server |

Not built, because they depend on the courier (Moving Man has no tracking or
handover-code API): a rider name/number/live point for courier deliveries, and a
delivery verification code. Real support contact details are set in the admin
platform settings (`supportEmail`, `supportPhone`), not in code.

Known limit: the per-customer limit is checked when a quote/checkout is built,
not inside the stock-reserving transaction, so two requests fired at the same
instant could together pass it. A shop that needs a hard cap should also keep
`inventory.quantity` small.

Running the backend tests: they need a MongoDB on `localhost:27017` and must run
one suite at a time (`npx cross-env NODE_ENV=test jest --runInBand`): the suites
share one database. Checkout uses transactions, so use a replica set (a
single-node `--replSet` instance works); the test setup refuses any URI that
contains `replicaSet` or is not clearly a test database.

## Security hardening facts (Dec 2026)

- **Refresh tokens rotate.** The server returns a new `refreshToken` on every refresh and refuses
  the old one. `ApiClient._renewLogin` shares ONE in-flight refresh between concurrent 401s, saves
  the new refresh token (`AuthService`) and, when Face ID / fingerprint sign-in is on, the biometric
  copy too (a stale copy would be a spent token). A request whose token differs from the stored one
  just retries with the stored one. Never add a second place that calls `/users/refresh-token`
  without saving the rotated token. Tests: `test/refresh_rotation_test.dart`.
- `AuthNotifier.logout()` does a best-effort `DELETE /users/sessions/current {refreshToken}` (5 s
  limit, errors ignored) before clearing local data, so a kept copy of the token is dead.
- **Pause orders:** `Business.acceptingOrders` (absent = true). The vendor "Store controls" sheet
  has a "Take new orders" switch that saves immediately (undone if the server refuses). `storeState(...,
  acceptingOrders:)` returns `paused` (headline "Orders paused"), shown on the dashboard, More and
  Shop profile; the public shop page shows a notice; the cart/checkout show the server's own
  refusal text. Existing orders are not affected.
- **Release signing:** any release `assemble*`/`bundle*` Gradle task needs `android/key.properties`
  (the debug-key fallback is gone). Escape hatch for a throwaway local build:
  `-PallowDebugSigning=true` or `ALLOW_DEBUG_SIGNING=true`. `flutter run --profile` for daily work.
- `test/logging_guard_test.dart` fails if a `debugPrint`/`print` in `lib/` is not behind `kDebugMode`.
- Tappable `GestureDetector`s are wrapped in `Semantics(button: true, ...)`; icon-only ones need a label.
- CI (`.github/workflows/ci.yml`) has a Flutter job: `flutter analyze --no-fatal-infos` + `flutter test`.
  `dart format` is not enforced; avoid running it over whole directories (it reflows untouched files).

## Launch audit facts (Nov 2026)

- **Real end-to-end run (3 Dec 2026, Android emulator vs production, real MTN MoMo, RWF 20 order):** vendor
  listing (photo, draft, publish) -> customer search -> cart -> MoMo payment -> shop accept / preparing / ready
  -> pickup code verified -> notifications, payout "on hold" (7 days), impact all worked. It found three bugs,
  all fixed, with these rules to keep:
  - `CnText.antonCustom(tracking:)` is in **em** (it is multiplied by the font size). `tracking: 6` meant 240 px
    of letter spacing and wrapped the vendor pickup code one character per line. Use ~0.1.
  - **Session-long caches go stale.** `ordersProvider`, `vendorListingsProvider` and the order detail are read
    while another person (the shop, the customer) changes them. Order detail is `autoDispose` (read again on every
    open); the orders list is invalidated when the tab opens; the vendor order feed (socket + 45 s poll) also
    invalidates `vendorListingsProvider`, because a new order reserves stock. A stale listing screen showing
    "10 left" while the server had 9 would, on Save, have written 10 back over the real stock.
  - Not run live (cost / courier): delivery orders (real courier fee), cancel + refund, Airtel.
- **Opening links:** use `AppLinks.open` (it launches directly and returns a bool). Never gate on `canLaunchUrl`:
  on Android 11+ it is false for any scheme not in the manifest `<queries>` (https, tel, sms, mailto, geo are
  declared). A new scheme needs a `<queries>` entry AND, on iOS, an `LSApplicationQueriesSchemes` entry.
- **`ios/Runner/GoogleService-Info.plist` was once truncated to 0 bytes by a merge**; check it is not empty after
  a merge. Google Sign-In also receives the iOS client id in code (`google_auth_service.dart`).
- **Android Google Sign-In needs SHA-1/SHA-256 fingerprints** (debug, release, Play App Signing) registered in Firebase,
  then a fresh `google-services.json` (it must contain a `client_type: 1` entry). Without them sign-in fails.
- **Notification small icon** is `@drawable/ic_stat_chopnow` (flat mark). Do not point it at the launcher mipmap
  (Android draws that as a white square).
- `ios/Runner/PrivacyInfo.xcprivacy` must list every data type the app collects; update it with new features
  (rider ID photos, payment phone numbers, crash reports are covered by UserID/DeviceID/PurchaseHistory/CrashData/
  OtherUserContent/Name/Email/PhoneNumber/PreciseLocation/PhotosOrVideos).
- Keep `pubspec.yaml` free of packages `lib/` does not import (a check: grep `package:<name>/`); unused ones add
  native code and size.
- **Reviews are one system across web, app and admin (Dec 2026).** A customer reviews a completed order
  (`POST /reviews`); the shop sees it on the vendor Reviews screen / web dashboard and replies
  (`POST /reviews/:id/response`, the customer is notified); the public shop page has a **Reviews tab**
  (`businessReviewsProvider`: summary bars, cards, the shop's reply) and the customer's order screen shows
  the reply (`myReviewRepliesProvider`). The public list is ALWAYS `status: active` and shows customers as
  first name + last initial (`reviewerLabel`, `Backend/utils/reviewAdmin.js` `publicCustomer`). A platform admin
  moderates on the web (Admin > Reviews): hide / restore (`PATCH /reviews/:id/moderate`, recalculates the
  shop rating, audit-logged) or delete. Hidden reviews vanish from the app on the next load. Backend tests for
  this (`tests/reviews.test.js`) need a local MongoDB; `tests/reviewAdmin.test.js` runs without one.
- **A shop's public page is `/business/<id>/profile` and is open to every role** (`isPublicShopPage` in `router.dart`).
  The "wrong role shell" guard matches every `/business*` path, so before 4 Dec 2026 a signed-in customer tapping a
  shop was bounced to Home (only signed-out guests could open shops; no test went through the real router). If you add a
  customer-facing page under `/business/`, exempt it there too. The owner's own screens (`/business/profile`,
  `/business/orders/...`) stay owner-only.

