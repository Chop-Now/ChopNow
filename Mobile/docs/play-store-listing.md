# Google Play listing kit (ChopNow)

Copy-paste answers for Play Console. Everything here is taken from what the app really does
(see `store-compliance.md`, `ios/Runner/PrivacyInfo.xcprivacy`, `AndroidManifest.xml`). Re-check
it whenever an SDK or permission is added. Engineering notes, not legal advice.

## Store listing

| Field | Value |
|---|---|
| App name (30) | ChopNow: Surplus Food Deals |
| Package | `com.chopnow.chopnow` |
| Default language | English (United Kingdom) |
| Category | Food & drink |
| Tags | Food & drink, Shopping |
| Email | chopnow.app@gmail.com |
| Website | https://www.chopnow.app |
| Privacy policy URL | https://www.chopnow.app/privacy-policy |
| Account deletion URL | https://www.chopnow.app/delete-account |
| Contains ads | No |
| In-app purchases | No (physical food, paid by mobile money) |
| Price | Free |

**Short description (max 80)**

> Rescue surplus food in Kigali at a discount. Reserve, pay by MoMo, pick up.

**Full description (max 4000)**

> ChopNow connects you with bakeries, restaurants, groceries and shops in Kigali that have good food left over at the end of the day. Reserve it at a big discount, pay with MTN MoMo or Airtel Money, and collect it during the shop's pickup window or have it delivered.
>
> FOR CUSTOMERS
> - Browse surplus deals near you, on a list or a map
> - Filter by category, dietary needs (vegetarian, vegan, halal, gluten-free), allergens, price and distance
> - See exactly what is left and until when you can collect it
> - Pay securely with MTN Mobile Money or Airtel Money, or pay in person
> - Show a pickup code or QR at the shop
> - Choose delivery to your door where the shop offers it
> - Track every order and get a notification when it is ready
> - See how much food and CO2 you have saved, and earn badges
>
> FOR SHOPS
> - List your surplus in under a minute with a live photo
> - Set the quantity and pickup window
> - Accept and prepare orders, scan the customer's code to hand over
> - See your sales, reviews and payouts in one place
> - Turn food that would be thrown away into income
>
> Every rescued meal means less food waste and lower emissions. Save food, save money, save the planet.
>
> Questions? Use Help & FAQ in the app or write to chopnow.app@gmail.com.

## Graphics still needed (the console will not accept the listing without them)

| Asset | Spec | Status |
|---|---|---|
| App icon | 512 x 512 PNG, 32-bit, <= 1 MB | to export from `assets/brand` |
| Feature graphic | 1024 x 500 PNG/JPG | to design |
| Phone screenshots | 2 to 8, 16:9 or 9:16, 320 to 3840 px per side | to capture from a release build (Home, Product, Cart/Payment, Order pickup code, Impact, Vendor dashboard) |

## App content

**App access.** The app has sign-in. Reviewers need working accounts: give Play a customer login
and a shop login (create dedicated review accounts; do NOT use real people's accounts). Put the
credentials only in the console's "App access" form, never in the repo. Mention that a payment
step uses real mobile money, so reviewers should choose "pay in person" at checkout.

**Ads.** None.

**Target audience.** 18 and over (real payments, marketplace). Not designed for children.

**Content rating questionnaire** (IARC). Category: Utility / Reference or Shopping.

| Question | Answer |
|---|---|
| Violence, blood, fear | No |
| Sexual content or nudity | No |
| Profanity or crude humour | No |
| Controlled substances (drugs, alcohol, tobacco) | No (food only; do not list alcohol) |
| Gambling or simulated gambling | No |
| User-generated content shared with others | Yes, limited: shop names/descriptions/photos and order reviews written by users (moderated through reports and the admin panel) |
| Users can interact or exchange information | Yes (reviews, support messages) |
| Shares the user's location with others | No (location is used on the device to sort deals; a shop's own address is public) |
| Digital purchases | No |
| Unrestricted web access | No (links open in-app pages) |

**News app / COVID-19 / government / financial features.** No. (The app takes payments for goods
through the mobile-money provider; it is not a banking or loan app.)

## Data safety form

Data is encrypted in transit (HTTPS only; `usesCleartextTraffic=false`). Users can request deletion
in the app (Profile > Settings > Delete account) and on the web (`/delete-account`).
Nothing is sold. Nothing is shared with third parties for advertising or analytics.

| Data type | Collected | Shared | Optional | Purpose |
|---|---|---|---|---|
| Name | Yes | No | No | App functionality, account management |
| Email address | Yes | No | No | App functionality, account management, communications |
| Phone number | Yes | Yes, with the payment provider (pawaPay) and the delivery courier, only for the order | No for ordering | App functionality (payment, delivery) |
| User IDs | Yes | No | No | App functionality |
| Physical address | Yes (delivery address and shop address) | Yes, courier only for the delivery | Yes | App functionality |
| Approximate location | Yes (on device, sent to the server only to sort/filter nearby deals) | No | Yes | App functionality |
| Precise location | Yes (same as above, and a shop's map pin) | No | Yes | App functionality |
| Purchase history | Yes (orders) | No | No | App functionality |
| Photos | Yes (listing photos, proof/ID photos for shops) | No | Required for shops | App functionality |
| Other user-generated content | Yes (reviews, messages to support) | No | Yes | App functionality |
| Crash logs | Yes (Firebase Crashlytics) | Yes, processor (Google) | No | Analytics (stability) |
| Device or other IDs | Yes (push token) | Yes, processor (Google FCM) | No | App functionality (notifications) |
| Financial info | No (no card numbers or PINs; the provider handles payment) | | | |
| Contacts, calendar, SMS, call logs, files, health | No | | | |

Notes for the form: select "data is processed ephemerally: no" for the above; both Google
(Firebase) and pawaPay act as service providers (processors), which Play does not count as
"sharing"; the courier receives a delivery address and phone because the customer asks for delivery.

## Permissions (declare and justify)

| Permission | Why | Prominent disclosure needed? |
|---|---|---|
| `INTERNET` | talk to the server | no |
| `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION` | sort deals by distance, show the map, drop a shop's pin. Asked only on the in-app "Find surplus food near you" screen, foreground only | no (foreground only, runtime prompt) |
| `CAMERA` | shops take live listing photos; scan the customer's pickup QR | no |
| `POST_NOTIFICATIONS` | order updates; asked on the "Stay in the loop" screen | no |
| `RECEIVE_BOOT_COMPLETED`, `VIBRATE` | local notification scheduling | no |

No background location, no SMS or call log, no `QUERY_ALL_PACKAGES`, no foreground-service
declarations are needed.

## Release checklist

1. Developer account verified (identity, $25 fee, 2-step verification).
2. Create app, fill the sections above, upload `app-release.aab` to the Internal testing track first.
3. Enrol in Play App Signing (default). Copy the app signing SHA-1 from Setup > App integrity.
4. Add that SHA-1 (and the upload key SHA-1, already added) to the Android API key restriction in
   Google Cloud (project `chopnow-75716`), and register it in Firebase for Google Sign-In.
5. Install from the internal-testing link on a real phone: sign up, search, place a pay-in-person
   order, check notifications, then one real RWF 10 MoMo payment.
6. Promote to production once the closed-testing requirement for new personal developer accounts
   is met (Play currently asks new personal accounts for a closed test with testers for 14 days;
   check the console for the current rule).
