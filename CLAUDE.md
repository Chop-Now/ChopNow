# ChopNow — repo-wide notes

Surplus food rescue platform. This file holds facts that apply across **all**
three apps. Mobile-specific conventions live in `Mobile/CLAUDE.md` — read both
when working in `Mobile/`. Keep entries short and factual; update when
corrected.

## Layout

| Path        | What it is                                                                                                                       |
| ----------- | -------------------------------------------------------------------------------------------------------------------------------- |
| `Backend/`  | Node/Express 5 + MongoDB (Mongoose) + Socket.IO API. `npm run dev` → port **5001** (5000 conflicts with macOS AirPlay Receiver). |
| `Frontend/` | React 19 + Vite 7 + Tailwind **v4** web app (`npm run dev`).                                                                     |
| `Mobile/`   | Flutter app, Riverpod + GoRouter (`flutter run`).                                                                                |

Root `package.json` is a thin wrapper: `npm run lint` lints Backend + Frontend,
`npm run format` runs Prettier repo-wide, Husky + lint-staged auto-format
`Backend/**/*.js` and `Frontend/**/*.{js,jsx}` on commit. Flutter code is not
covered by these — use `dart format` / `flutter analyze` for `Mobile/`.

All three apps share **one deployed backend** (Render:
`https://chopnow-backend.onrender.com`) and **one MongoDB Atlas database**, so
data created by anyone on any client shows up for everyone. The custom domain
`api.chopnow.app` is a CNAME to `chopnow-backend.onrender.com` (checked 6 Dec 2026: valid
certificate, `/ready` 200, Socket.IO polling 200, CORS allows `https://www.chopnow.app`); the
`chopnow.app` zone is on Vercel DNS. The mobile app defaults to `api.chopnow.app` (`constants.dart`, switched 6 Dec 2026). The website reaches
the API through the Vercel `/api` rewrite (same-origin on purpose, so the refresh cookie stays first-party) and
uses `VITE_API_URL` only for Socket.IO. Keep the pawaPay callback on `onrender.com` unless it is changed in the
pawaPay dashboard too.

## Brand colours

Source: ChopNow brand sheet. This is the canonical palette for web, mobile,
and any marketing surface. It **replaces** the old green/orange brand colours,
and also supersedes an earlier Cocoa/Chartreuse/Amber sheet — if you find those
names anywhere, they are stale.

| Name       | Hex       | Role                                                            |
| ---------- | --------- | --------------------------------------------------------------- |
| Moringa    | `#0F3D2E` | Primary dark green — dark surfaces/cards, primary text on light |
| Now Yellow | `#FFC531` | Accent — primary CTA, logo mark, "last call"/urgency pills      |
| Pepper     | `#E8552F` | Secondary accent red-orange — discounts, prices, "% OFF" badges |
| Fufu       | `#FAF3E4` | Warm off-white — default app background / light surface         |
| Char       | `#17150F` | Near-black — highest-contrast text, mono wordmark               |

### Backgrounds (layered, added after the sheet)

The sheet's Fufu-as-ground was replaced with a layered background scale. Fufu
is **not** the main ground any more:

| Token            | Hex       | Role                                                               |
| ---------------- | --------- | ------------------------------------------------------------------ |
| `scaffold`       | `#F6FFF9` | **Main page ground** — faint off-white green                       |
| `surface`        | `#FFFFFF` | Standard surface: cards, panels, pills, menus                      |
| `fufu`           | `#FAF3E4` | Secondary band colour, to separate a section from the ground       |
| `fufu-dim`       | `#F2EAD6` | Tertiary band, if a third level is ever needed                     |
| `surface-border` | `#E3EBE6` | Cool hairline on scaffold/surface (`fufu-border` reads warm there) |

Scaffold and surface are only 1.02:1 apart, so cards on the ground separate by
**shadow, not contrast** — don't remove the shadows expecting the fill to hold
the edge. Text contrast is marginally better on these than on Fufu:
`pepper-dark` reaches AA (4.58:1) on scaffold but is large-only (4.22:1) on
Fufu.

Applied on the homepage only. FAQ, Privacy Policy, and Terms of Service still
use Fufu as their page ground.

**Proportions (how much of each):** Fufu 58 / Moringa 26 / Yellow 10 /
Pepper 4 / Char 2. Fufu dominates as the ground, Moringa carries structure,
Yellow and Pepper are accents only — don't flood a screen with either.

Approved logo lockups: Moringa mark + Moringa wordmark on Fufu; Yellow mark +
Yellow wordmark on Moringa; Moringa on Yellow; two-tone "Chop" (Moringa) +
"Now" (Pepper) on Fufu; Char wordmark on Fufu. App icon tiles exist in
Moringa, Yellow, and Pepper.

### Fonts (web + mobile)

Same set as the Mobile app, all Google Fonts:

| Font           | Use                                                  | Web token / class                 |
| -------------- | ---------------------------------------------------- | --------------------------------- |
| Anton          | UPPERCASE headlines and prices only                  | `--font-display` / `font-display` |
| Inter          | Everything else: body, buttons, UI (the default)     | `--font-sans` / `font-sans`       |
| JetBrains Mono | Eyebrows and small badges, uppercase + letter-spaced | `--font-mono` / `font-mono`       |
| Poppins        | Logo wordmark only                                   | —                                 |

On the web they are **bundled** via `@fontsource` packages (imported in
`Frontend/src/main.jsx`), not linked from fonts.googleapis.com: the
production CSP in `Frontend/vercel.json` allows `font-src 'self'` only, so a
Google Fonts `<link>` works in dev and silently fails in production.

### Contrast pairings — measured, not guessed

Never put **white on Yellow** (1.58:1). Yellow carries Moringa (7.69:1) or
Char (11.54:1).

**Pepper is the trap.** Nothing light passes AA on it at body size: white is
3.64:1, Fufu 3.29:1, Moringa 3.34:1. Only **Char on Pepper** (5.02:1) passes.
Use white/Fufu on Pepper for large display text only, never for badges or
small labels.

For **small Pepper text** on a light ground (eyebrow labels), use
`pepper-text` `#C2401F`: 5.19:1 on white, 4.70:1 on Fufu. `pepper-dark`
falls just short on tinted grounds (4.27:1 on `bg-moringa/5`).

On Fufu: Moringa 11.00:1, Char 16.52:1, `moringa-muted` 5.89:1 all pass.
Pepper on Fufu is 3.29:1 — large text only (prices, display headlines).
Fufu on Moringa is 11.00:1.

### Where colours live

- Web tokens: `@theme` block at the top of `Frontend/src/index.css`.
- **The ~500 legacy call sites were not rewritten.** Instead the legacy token
  names now resolve to brand values, so every page renders on-brand:
  `--color-solid` → Moringa, `--color-tertiary` → moringa-dark,
  `--color-solidOne` → Pepper, `--color-solidTwo` → Now Yellow,
  `--color-textColor` → Char, `--color-primary` → scaffold (hex unchanged).
  Prefer the brand names in new work, but the legacy names are safe.
- Mobile tokens: `Mobile/lib/core/theme/app_colors.dart` (+ `app_theme.dart`)
  — migrated to the brand palette; see `Mobile/CLAUDE.md`.
- Keep semantic colours (success / warning / error / info) distinct from brand
  colours. Moringa is a green: it must not become the success colour, and
  Pepper is close enough to a danger red that error states need a cooler,
  deeper red to stay distinguishable.

### Buttons

Primary CTAs are **Moringa with Fufu/white text** — not Now Yellow. The one
exception is a CTA sitting _on_ a Moringa panel (the auth split-screens), where
a Moringa fill is invisible; those use Now Yellow with Char text (11.5:1).

### Resolved: `--color-gray-50`

The legacy block used to define `--color-gray-50: #8a8a8a`, which overwrote
Tailwind's near-white `gray-50` and made every `bg-gray-50` paint mid-grey. The
token is no longer defined (see the note in `Frontend/src/index.css`), so
`bg-gray-50` is Tailwind's normal near-white again. Do not re-add it; name any
new muted-grey token outside Tailwind's `gray-*` scale.

## Secrets / PII (all apps)

- Never commit `.env`; never log raw email, phone, password, token, OTP, or
  payment details anywhere in any app.
- Payments run through pawaPay (MTN MoMo / Airtel Money, Rwanda). No card
  numbers or MoMo PINs ever touch our code — pawaPay handles collection.
- Uploads go to Cloudinary through the backend (multer in memory, never to
  disk).

## Backend additions made for the mobile app (Nov 2026)

New optional fields and endpoints, all additive (the web app ignores them):
`Listing.dietary/ingredients/limitPerCustomer`, `?dietary=` and `?fulfillment=`
list filters, shop `location` on listing responses, `timeWindow` on order
listings, `StockAlert` (`/listings/:id/notify-me`), `SearchTerm`
(`/listings/trending`), `Order.cancellation`, `Dispute.ticketNumber` and
`POST /disputes/evidence`, `Review.tags` (`/reviews/tags`),
`/analytics/impact/badges` and `/analytics/impact/series`, and `POST /contact`
accepting optional `subject`/`orderNumber` and returning a `reference`. Vendor additions (Dec 2026, also additive): `Listing.status` may be `draft`
(`POST /listings` accepts `status: 'draft'`), `GET /analytics/business/series?range=week|month|year`
(shop sales buckets, `utils/salesSeries.js`), and `order.orderNumber` populated on `GET /reviews/business/:id`. `PlatformSettings.minimumAppVersion` (public via `GET /settings/public`)
makes older mobile apps show "Update ChopNow". Details and the app
side are in `Mobile/CLAUDE.md`. Backend tests: run `--runInBand` against a local
replica-set MongoDB (see there). `$dateTrunc` in the impact series needs
MongoDB 5.0 or newer.

## Backend security behaviour (Dec 2026) - read before changing auth or payments

- **Refresh tokens are single-use** (`utils/refreshSessions.js`, `utils/tokens.js`). Every
  `POST /users/refresh-token` returns a NEW `refreshToken`; the old one is spent. Each login is
  a per-device session (`jti`) on the User document. A spent token presented again after a 30 s
  grace window is treated as theft and revokes every session for that user (`tokenVersion` bump).
  Every client must save the new refresh token and refresh through ONE in-flight request
  (mobile: `ApiClient._renewLogin`). `DELETE /users/sessions/:id` with `{refreshToken}` ends this
  device's session; `POST /users/logout-all` ends all. **Deploy the updated mobile build together
  with (or before) this backend**, or an old build is signed out on its second refresh.
- Access/refresh JWTs are pinned to HS256. `JWT_REFRESH_SECRET` is optional; when set it signs
  refresh tokens separately (setting it signs everyone out once). `CODE_HASH_SECRET` (falls back
  to `JWT_SECRET`) keys the HMAC that stores emailed 6-digit codes as hashes, never as digits.
- Rate limits use Redis when `REDIS_URL` is set and count in memory otherwise
  (`utils/rateLimitStore.js`); a Redis outage never blocks users. `POST /orders/quote` has its own
  limiter. Money endpoints (orders, payments, payouts) sit behind `middleware/singleFlight.js`:
  a second identical request from the same user while the first is running gets 409.
- pawaPay callbacks are verified over the raw request bytes (RFC 9421 `content-digest` is
  required and checked, keys are cached and re-fetched once on a miss). Check the Render log for
  "pawaPay signature verified successfully." (info level) after the first live payment.
- A shop can pause orders: `Business.acceptingOrders` (default true), set with
  `PUT /businesses/:id {acceptingOrders}`; quotes and checkouts for a paused shop are refused with
  "<shop> is not taking new orders right now", and it is included in public shop/listing payloads.
- The per-customer listing limit is enforced inside the checkout transaction (one customer's
  checkouts serialize by write-conflict), so it is a hard cap now.
- `docs/audit/` is gitignored on purpose (the audit report lists vulnerabilities). Keep it local.
