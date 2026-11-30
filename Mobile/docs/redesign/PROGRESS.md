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
- [ ] Shared widgets (button, text field, banner, listing cards, headers)
- [ ] A start  [ ] B auth  [ ] C discovery  [ ] D cart+payment  [ ] E orders  [ ] F impact  [ ] G notifications
- [ ] H profile+help  [ ] I vendor  [ ] J rider  [ ] K system  [ ] L sheets  [ ] M dialogs
- [ ] Final: full test suite, flutter analyze, release builds (Android appbundle, iOS config), device checks, store readiness
