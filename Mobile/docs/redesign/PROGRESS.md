# Moringa redesign: progress log

Goal (user, 2026-11-30): replace the app's UI with the new design (118 frames, `docs/redesign/ref/<ID>.png`,
IDs A1..M = section letter + number, S = sheets, X = dialogs). Ship quality on Android + iOS: every screen tested
(flow, responsiveness, animation, spacing, notch / dynamic island / status bar, borders).

Decisions
- Safety tag `pre-moringa-redesign` = last commit with the old UI. Work is on branch `feature/moringa-redesign`.
- The data/logic layers (`lib/core/*`: api, models, providers, services, router, system, utils) are KEPT: they hold the
  tested backend integration (auth, payments, courier, sockets). Every screen and widget in `lib/features/*` and
  `lib/ui/*` is re-skinned/rebuilt to the new design. Nothing in the design needs different backend data except where noted below.
- References are the designer's PNGs (3x, full scroll length). Measured palette: Moringa #0B3B2C, ground #FCF8EF, white,
  Now Yellow #FBC22D, cream #F7EFDD, borders #EFE5CF/#E6D9BC, Pepper #B93C12, text-muted #4F5F57, deep #062319, mid #1E4A3C.
- Fonts bundled (OFL, from google/fonts): Anton (headlines/prices, UPPERCASE), Inter 400-800 (static instances), JetBrains Mono 400/500/700
  (eyebrows/badges). Poppins Bold/ExtraBold kept only for the logo wordmark.

Workflow per screen
1. Read `docs/redesign/ref/<ID>.png`.
2. Edit the screen under `lib/features/...`.
3. Regenerate its golden: `flutter test --run-skipped --tags golden --update-goldens test/ui/<file>`.
4. `python tool/compare.py <ID> test/ui/goldens/<golden>.png` -> `docs/redesign/cmp/<ID>.png`, read it, iterate.
5. Layout tests (`*_layout_test.dart`: every screen x 6 sizes x text 1.0/1.3) and behaviour tests must stay green.

Status (update as you go)
- [x] Tokens (`lib/ui/cn_tokens.dart`), fonts, bottom nav, logo font
- [x] Shared: CnButton (.cta yellow / .dark moringa+yellow arrow / .outlined), CnTextField (white, 1px sand, r14), CnFormPage (coloured header panel + eyebrow + Anton headline + step bars), CnBanner (.success yellow / .error / .info cream), CnRuleGrid, CnCheckBox, CnCodeInput, CnRings, CnHeroPhoto, CnPageDots
- [x] Shared: listing cards (CnDealCard/CnNearbyCard/CnResultCard/CnPriceRow/CnDiscountBadge), CnHeaderPanel (+CnHeaderCircle: tall Moringa header), CnTopBar (compact bar: back + logo + mono caption), DiscoveryHeader/OrderTopBar/AccountTopBar/ImpactTopBar/VendorTopBar/RiderTopBar now render those
- [ ] Shared still to do: CnGuestSheet, sheet kit (L), dialog kit (M)
- [x] A start (A1-A3)  [x] B auth (B1-B8; B9 Session ended is with Flow K)  [x] C discovery (C1,C3,C5,C6,C7,C8 done; C2 search + C4 map still old layout but re-skinned)  [x] D cart+payment (D1,D2,D4,D5; D3 number sheet re-skinned only)  [~] E orders (E1 header/tabs done; E2-E6 re-skinned, layouts not yet like the frames)  [ ] F impact  [ ] G notifications
- [ ] H profile+help  [ ] I vendor  [ ] J rider  [ ] K system  [ ] L sheets  [ ] M dialogs
- [ ] Final: full test suite, flutter analyze, release builds (Android appbundle, iOS config), device checks, store readiness

Lessons / gotchas (read before continuing)
- Shell heredocs with big Dart text break (`unexpected EOF`): write patch scripts + Dart tails with the Write tool into `tool/_x.py` /
  `tool/_x.dart.txt`, run them, delete them. In Python, a Dart `
` must be built with `chr(92)+'n'` (or a `@@NL@@` placeholder).
- Anton text is UPPERCASE in the design: pass literal uppercase strings (tests find them uppercase, e.g. `find.text('GOOD FOOD,
NOT WASTE.')`).
  Anton has NO emoji glyphs: never put an emoji in Anton text.
- Tests: `tester.ensureVisible` does not pump; every use is now followed by `await t.pump();` (long forms put buttons below the fold).
- Golden tests need hero photos pre-decoded: `test/helpers/precache.dart` -> `precacheBrandImages(tester)`.
- Measure the design with `python tool/rows.py <ID> x0 x1 y0 y1` (content bands in 390-wide px) and `python tool/anton.py "TEXT"`
  (Anton em width; font size = measured width / em). Compare with `python tool/compare.py <ID> <golden.png>`.
- Measured sizes: display headline 50px (onboarding/welcome 58), auth header headline 46 (42 on account steps) lh .956, Home hero 36/34,
  eyebrow = JetBrains Mono 11px tracking .2em, body 16/24, buttons 54 tall r16, inputs 52 tall r14 border #E6D9BC.
- CnFormPage `fillBody:true` only for short pages (choose role, verify email); long forms scroll normally.

Status log
- 2026-11-30: full suite after the re-skin: 3854 pass / 235 fail, nearly all layout overflow + uppercase text; flows A,B,C fixed. Remaining screens (D..M) are re-skinned by tokens + kits but NOT yet laid out like the frames: D2 payment, D3-D5, E1-E6, F1-F4, G, H, I, J, K, L, M, B9.
- Deliberate deviations: Favourites rows carry a small heart (design has none) so a saved deal can be removed; Google/Apple buttons keep their brand logos (store rules).
- 2026-11-30 (later): dialogs: AppTheme has dialogTheme + bottomSheetTheme; AlertDialog titles are Anton uppercase (text buttons, not the frame's filled buttons yet). Sheets (S01-S19) and dialogs (X01-X12) still need per-frame layout (Anton titles with round close button, filled cream/pepper buttons).

Checkpoint 2026-11-30 (end of session 1)
- Full suite: all ~4,100 tests green; `flutter analyze` clean; `flutter build apk --debug` succeeds (8 min).
- Frame-level rebuilt (match the PNG): A1-A3, B1-B8, C1,C3,C5,C6,C7,C8, D1(header/toggle),D2,D4,D5, E1(header/tabs).
- Re-skinned only (tokens, fonts, bars, Anton titles; layout still the old arrangement): C2 search, C4 map, D3, E2-E6, F1-F4, G1-G2,
  H1-H11, I1-I21 (vendor), J1-J7 (rider), K1-K8 + B9 (system), L S01-S19 (sheets), M X01-X12 (dialogs).
- NEXT: rebuild those screens one by one against `docs/redesign/ref/<ID>.png` (see workflow above); then device checks
  (notch/dynamic island/Android system bars/gesture bar, large text), release builds (appbundle, iOS archive), store assets.

Checkpoint 2026-12-01
- Added since the last checkpoint: Impact header + stats (F1), Profile header (H1), system states K1-K8 + B9 (shared dark/cream layout),
  guest prompt + white sheets, vendor dashboard header/sales card (I7), search/top bars, pickup pass card (E2), safe-area tests
  (`test/ui/safe_area_test.dart`: 59px top / 34px bottom insets x 6 sizes x text 1.0/1.3), native splash colour #0B3B2C.
- Still re-skin only (layout = old arrangement, correct colours/fonts/bars): C2 results, C4 map, D3, E3-E6, F2-F4, G, H2-H11, I1-I6/I8-I21, J1-J7, L (most sheets), M (dialogs use text buttons).
- Not done / needs a person: real-device checks (Android + iOS), iOS build (needs Mac), store listing assets, signed release bundle (key.properties exists locally).
- 2026-12-01: full suite green (4233 pass, 9 golden skipped, 0 fail). Rebuilt to frame fidelity: E2 order details + pickup pass, E3 tracking, E4 review, E5 report, E6 report received, F1-F4 impact flow, G1 notifications, G2 notification detail. Next: H2 edit profile, H3 addresses, H4 settings, H5-H11, vendor I*, rider J*, sheets S*, dialogs X*.
- 2026-12-03: rider app switched OFF for this build (AppFeatures.riderApp); courier-delivery screens (E3 tracking, send-out dialogs, delivery buttons) are the delivery experience. Shared CnSheet/CnDialog kit done: every sheet and dialog on it. Vendor: dashboard I7, orders I13 and listings I8 headers/tabs/compact rows done. Still to do: vendor verification I1-I6, create/edit listing I9-I12, scanner/confirm I14-I16, payouts I17, reviews I18, analytics I19, more I20, shop profile I21 to frame fidelity.

Checkpoint 2026-12-03 (final audit pass)
- Every screen in the design is rebuilt except: J1-J7 (rider app, OFF for this build; the courier flow replaces it) (C4 Browse map is now
  built: `browse_map_screen.dart`, flutter_map + CARTO tiles, shop pins from listing `location`). Shop location at vendor sign-up and verification is a
  tap-to-pin map (`ui/widgets/shop_location_map.dart`); a pin the vendor placed by hand is kept even if the street is typed afterwards.
- Frame-by-frame visual audit done for A, B, C, D, E, F, G, H, I (vendor), all sheets S01-S19 and dialogs X01-X12. Fixed in the last pass:
  H1 profile hub, H4 settings (+ `CnSwitch`), D3 mobile-money number sheet, E1 orders list ("On the way" status word), I1 add-your-shop,
  S02 filters sheet (5 sort chips, fulfilment cards, distance slider, Min/Max price boxes), S12 search sort opens the choice sheet,
  S17 pickup-window labels.
- Known small differences from the frames (deliberate): filters sheet lists the app's real category chips (+ "All"); delete-account dialog
  copy is longer (it states what the server does); pickup-window sheet also has a Day field (the server needs the day); H2 edit-profile
  keeps the +250 phone chip; H5 change-password title wraps to two lines.
- SNAP mode for comparisons: `flutter test --dart-define=SNAP=true --update-goldens test/ui/<x>_layout_test.dart` writes 390-wide PNGs to the
  gitignored `test/ui/goldens/snap/` (sheets and dialogs sit at the bottom/middle of the tall surface: crop there).
