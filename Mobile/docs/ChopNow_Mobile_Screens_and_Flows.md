# ChopNow Mobile App

**Complete list of screens, sub-screens and flows**

*Source: the app code on branch feature/stitch-redesign-flows-2-7 (generated 2026-11-28). Every route, screen, sheet, dialog and state below was read from the code, not from memory.*

## How to read this document

- Part 1 explains the three roles, the bottom bars and who can open what.
- Part 2 is the master index: one row for every screen with its route.
- Part 3 describes every screen in detail: what it shows, what the person can do, every state it can be in (loading, error, empty and so on), and where it leads.
- Part 4 lists every bottom sheet, dialog and message that appears on top of a screen.
- Part 5 follows complete journeys from start to finish (the flows).
- Part 6 holds the reference tables (order statuses, vendor buttons, notification types, option lists, permissions, access).
- Part 7 is the honest list of what is not built and what is waiting on accounts or real devices.

**Size of the app: 80 routes, 84 screen entries (some entries cover several pages of one flow, for example the rider delivery has five pages), 20 bottom sheets and pickers, 12 dialogs, 24 end-to-end flows.**

## Part 1. The app at a glance

### 1.1 Who uses the app

| Role | Who they are | Home screen | Bottom bar |
|---|---|---|---|
| Guest | Anyone who has not signed in ("Continue as guest") | Home | Home, Browse, Orders, Impact, Profile (the last three ask for a login) |
| Customer | People who buy surplus food | Home | Home, Browse, Orders, Impact, Profile |
| Vendor (business owner) | Bakeries, restaurants, supermarkets, farmers, cafes that sell surplus | Vendor dashboard | Home, Listings, Orders, Payouts, More |
| Rider | Couriers who deliver orders | Rider home | Home, Deliveries, Earnings, Profile |

One account can hold several roles (for example customer and vendor). The active role decides the bottom bar; "Switch role" (Profile) and "Switch to customer view" (vendor More, rider Profile) change it.

### 1.2 Navigation structure

- Three "shells" keep a bottom bar on screen: the customer shell (Home, Browse and Browse map, Orders, Impact, Profile), the vendor shell (dashboard, listings, orders, payouts, more) and the rider shell (dashboard, deliveries, earnings, profile).
- Every other screen is a "root" screen with its own back button and no bottom bar (product page, cart, checkout, order screens, forms, sheets-as-pages, verification steps, the rider delivery).
- Bottom-bar tabs replace the page stack; root screens are pushed on top, so back always returns to where the person came from.
- System overlays (offline, maintenance, update required) cover whatever screen is open.

### 1.3 Who can open what

| Area | Guest (signed out) | Customer | Vendor (business_owner) | Rider |
|---|---|---|---|---|
| Splash, Onboarding, Welcome, Login, Sign-up, Forgot password | Yes | Redirected home | Redirected home | Redirected home |
| Home, Search, Browse, Category, Product, Shop page | Yes | Yes | Yes (customer view) | Yes (customer view) |
| Help, Contact, Privacy, Terms, Sell Surplus | Yes | Yes | Yes | Yes |
| Cart, Checkout, Orders, Impact, Profile, Favourites, Addresses | Login required | Yes | Only in customer view | Only in customer view |
| Notifications, Account settings | Login required | Yes | Yes | Yes |
| /business/* (dashboard, listings, orders, payouts, more, analytics, reviews, shop, verification) | Login required | Sent to /home | Yes | Sent to /home |
| /rider/* (home, request, delivery, deliveries, earnings, profile) | Login required | Sent to /home | Sent to /home | Yes |
| Become a rider, Create shop | Login required | Yes | Yes | Yes |

### 1.4 Behaviours that apply everywhere

- A saved login is checked at start; a login the server rejects while in use ends the session and shows "Please log in again" (a network failure never signs anyone out).
- Light theme only; text size is capped at 130% so layouts hold.
- Every list and detail screen has a loading state, an error state with "Try again", and a friendly empty state.
- Reads that time out (the server may be waking up) are retried once; writes are never repeated.
- The phone being offline shows one full-screen Offline overlay rather than many errors.
- All links to the website (Terms, Privacy, Read this on the website) and phone / email / map links go through one opener that never crashes if the phone has no app for it.
- Prices are in RWF; times are Kigali time; phone numbers are Rwandan mobiles (MTN 78/79, Airtel 72/73).

## Part 2. Master index of screens

Each row is one screen entry. The ID is used in Part 3.

#### A. App start and onboarding

| ID | Screen | Route | Who can open it |
|---|---|---|---|
| A1 | Splash | /splash | Everyone |
| A2 | Onboarding (3 slides) | /onboarding | Signed-out, first launch |
| A3 | Welcome | /welcome | Signed-out |

#### B. Sign-up, sign-in and account recovery

| ID | Screen | Route | Who can open it |
|---|---|---|---|
| B1 | Log in | /auth/login | Signed-out |
| B2 | Choose your role | /auth/register | Signed-out |
| B3 | Create your account (customer / rider) | /auth/register/account | Signed-out (stays open after the account is made) |
| B4 | Vendor sign-up, step 1 of 2: your business | /auth/register/vendor | Signed-out |
| B5 | Vendor sign-up, step 2 of 2: where you are and your login | /auth/register/vendor/location | Signed-out, then signed-in while finishing |
| B6 | Verify your email | /auth/verify-email | Signed-in (new account) or after a login with an unverified email |
| B7 | Email verified | /auth/email-verified | Signed-in |
| B8 | Reset your password (3 steps) | /auth/forgot-password | Signed-out |
| B9 | Session ended | /auth/session-expired | Signed-out |

#### C. Discovery (customer)

| ID | Screen | Route | Who can open it |
|---|---|---|---|
| C1 | Home | /home | Customer; guests |
| C2 | Search | /search | Everyone |
| C3 | Browse | /browse | Everyone |
| C4 | Browse map | /browse/map | Everyone |
| C5 | Category list | /browse/category | Everyone |
| C6 | Favourites ("Saved Drops") | /profile/favorites | Signed-in (guests see a login invitation) |
| C7 | Product page (listing detail) | /listings/:id | Everyone |
| C8 | Shop page (business profile) | /business/:id/profile | Everyone |

#### D. Cart, checkout and payment

| ID | Screen | Route | Who can open it |
|---|---|---|---|
| D1 | Cart | /cart | Signed-in customer |
| D2 | Payment (checkout) | /checkout | Signed-in customer |
| D3 | Mobile Money number (sheet) | (bottom sheet over Payment) | Signed-in customer |
| D4 | Check your phone (payment waiting) | /payment/waiting | Signed-in customer |
| D5 | Order confirmation | /orders/:id/confirmation | Signed-in customer |

#### E. Orders, tracking, reviews and problems (customer)

| ID | Screen | Route | Who can open it |
|---|---|---|---|
| E1 | Orders (order history) | /orders | Signed-in customer (guests see a login invitation) |
| E2 | Order details | /orders/:id | Signed-in customer |
| E3 | Track order | /orders/:id/tracking | Signed-in customer |
| E4 | Rate your order | /orders/:id/review | Signed-in customer |
| E5 | Report a problem | /orders/:id/dispute | Signed-in customer |
| E6 | Report received | /orders/:id/dispute/submitted | Signed-in customer |

#### F. Impact (customer)

| ID | Screen | Route | Who can open it |
|---|---|---|---|
| F1 | My Impact | /impact | Signed-in customer (guests see a login invitation) |
| F2 | Impact over time | /impact/over-time | Signed-in customer |
| F3 | Your Badges | /impact/badges | Signed-in customer |
| F4 | How we calculate impact | /impact/how-it-works | Everyone signed in |

#### G. Notifications

| ID | Screen | Route | Who can open it |
|---|---|---|---|
| G1 | Notifications | /notifications | Signed-in (any role) |
| G2 | Notification detail | /notifications/:id | Signed-in |

#### H. Profile, account, help and legal

| ID | Screen | Route | Who can open it |
|---|---|---|---|
| H1 | Profile hub | /profile | Signed-in customer |
| H2 | Edit profile | /profile/edit | Signed-in |
| H3 | My addresses | /profile/addresses | Signed-in |
| H4 | Account settings | /profile/settings | Signed-in (any role) |
| H5 | Change password | /profile/password | Signed-in |
| H6 | Help and FAQ | /help | Everyone |
| H7 | Contact us | /contact | Everyone |
| H8 | Message sent | /contact/sent | Everyone |
| H9 | Privacy Policy | /legal/privacy | Everyone |
| H10 | Terms of Service | /legal/terms | Everyone |
| H11 | Sell Surplus | /sell | Everyone |

#### I. Vendor (business owner)

| ID | Screen | Route | Who can open it |
|---|---|---|---|
| I1 | Add your shop | /business/create | Signed-in customer or vendor without a shop |
| I2 | Verify your business, step 1: details | /business/verify | Vendor |
| I3 | Verify your business, step 2: documents | /business/verify/documents | Vendor |
| I4 | Verify your business, step 3: review and submit | /business/verify/review | Vendor |
| I5 | Application status: pending / needs action | /business/pending-review | Vendor |
| I6 | You are approved | /business/approved | Vendor |
| I7 | Vendor dashboard | /business/dashboard | Vendor |
| I8 | Listings | /business/listings | Vendor |
| I9 | New listing, step 1: basic info | /business/listings/new | Vendor |
| I10 | New listing, step 2: pickup and details | /business/listings/new/details | Vendor |
| I11 | Listing published | /business/listings/published | Vendor |
| I12 | Edit listing | /business/listings/:id/edit | Vendor |
| I13 | Vendor orders | /business/orders | Vendor |
| I14 | Vendor order details | /business/orders/:id | Vendor |
| I15 | Verify pickup | /business/orders/verify and /business/orders/:id/verify | Vendor |
| I16 | Pickup confirmed | /business/orders/pickup-confirmed | Vendor |
| I17 | Payouts | /business/payouts | Vendor |
| I18 | Customer reviews | /business/reviews | Vendor |
| I19 | Analytics | /business/analytics | Vendor |
| I20 | More and settings (vendor) | /business/more | Vendor |
| I21 | Shop profile | /business/shop | Vendor |

#### J. Rider

| ID | Screen | Route | Who can open it |
|---|---|---|---|
| J1 | Become a rider (landing, steps, status) | /become-rider | Signed-in customer or rider |
| J2 | Rider home | /rider/dashboard | Rider |
| J3 | New delivery request | /rider/requests/:id | Rider |
| J4 | Delivery (5 pages) | /rider/deliveries/:id | Rider |
| J5 | Deliveries | /rider/deliveries | Rider |
| J6 | Earnings | /rider/earnings | Rider |
| J7 | Rider profile | /rider/profile | Rider |

#### K. System states and permission screens

| ID | Screen | Route | Who can open it |
|---|---|---|---|
| K1 | Offline (overlay) | (system gate, no route) | Everyone |
| K2 | Maintenance (overlay) | (system gate, no route) | Everyone |
| K3 | Update required (overlay) | (system gate, no route) | Everyone |
| K4 | Page not found | (unknown route) | Everyone |
| K5 | Something went wrong | /error | Everyone |
| K6 | Find surplus food near you (location primer) | /location/allow | Customer |
| K7 | Location is off | /location/off | Everyone |
| K8 | Stay in the loop (notification primer) | /notifications/allow | Signed-in |

## Part 3. Every screen in detail

### A. App start and onboarding

*What happens from the moment the app opens until the person reaches a home screen.*

#### A1  Splash

| | |
|---|---|
| **Route** | /splash |
| **Who can open it** | Everyone |
| **Opened from** | App launch; the router sends every unresolved state here |
| **Purpose** | Checks the saved login and whether onboarding was already seen, then routes. |

**What it shows**

- ChopNow logo mark and wordmark on forest green
- Tagline "Rescue Delicious Food at Great Prices"
- Loading indicator

**What the person can do**

- None. It moves on by itself.

**States and variants**

- Signed in -> goes to the home of the active role
- Not signed in, onboarding not seen -> Onboarding
- Not signed in, onboarding seen -> Welcome
- Login check still running -> stays on Splash (also shown while the server wakes up)

**Leads to**

- /home (customer)
- /business/dashboard (vendor)
- /rider/dashboard (rider)
- /onboarding
- /welcome

#### A2  Onboarding (3 slides)

| | |
|---|---|
| **Route** | /onboarding |
| **Who can open it** | Signed-out, first launch |
| **Opened from** | Splash, first run only |
| **Purpose** | Three swipeable slides explaining the product. |

**What it shows**

- Shared header: logo and Skip
- Slide 1 "Good Food, Not Waste": rescue surplus food from local bakeries, restaurants and markets
- Slide 2 "Pickup or Delivery": two tiles, Pickup (with QR code) and Delivery (by courier)
- Slide 3 "Pay with Mobile Money": MTN Mobile Money, Airtel Money, Pay in person
- Page dots; footer button "Next", "Get started" on the last slide

**What the person can do**

- Swipe or tap Next
- Skip (any slide) or Get started: marks onboarding as seen

**Leads to**

- /welcome

#### A3  Welcome

| | |
|---|---|
| **Route** | /welcome |
| **Who can open it** | Signed-out |
| **Opened from** | After onboarding; Splash on later launches; Log out |
| **Purpose** | The front door: create an account, log in, or browse without one. |

**What it shows**

- Logo, headline "Good Food, Not Waste", one-line pitch
- Buttons: Create account, Log in, Continue as guest
- Footer: "By continuing you agree to the Terms of Service and Privacy Policy" (both open the website pages)

**What the person can do**

- Create account -> role choice
- Log in -> login
- Continue as guest -> Home in guest mode

**Leads to**

- /auth/register
- /auth/login
- /home

### B. Sign-up, sign-in and account recovery

*Every way into an account. Vendors and riders have longer sign-up paths; customers and riders share the personal form.*

#### B1  Log in

| | |
|---|---|
| **Route** | /auth/login |
| **Who can open it** | Signed-out |
| **Opened from** | Welcome; any guest-blocked screen; Session ended; after password change; "Log in" buttons across the app |
| **Purpose** | Email and password login, with Google, Apple (iOS) and biometric options. |

**What it shows**

- Title "Welcome back" and subtitle
- Email field, password field (show/hide)
- Forgot password? link
- Log in button (spinner while working)
- Log in with biometrics (only when the phone supports it and a saved login exists)
- Continue with Google; Sign in with Apple (iOS only)
- "Do not have an account? Create account"
- Notice banner after a password change: "Password updated. Log in with your new password."

**What the person can do**

- Submit credentials
- Biometric prompt "Authenticate to log in to ChopNow"
- Google or Apple sign-in

**States and variants**

- Empty email / invalid email / empty password messages
- Wrong credentials: "Incorrect email or password. Please try again." (adds the hint to use Google if the account was made with Google)
- Google or Apple failure messages
- Biometric with no saved login: asks to log in with the password first
- Email not verified -> goes to Verify email
- Server rejects -> server's own message in a banner

**Leads to**

- Home of the active role (customer /home, vendor /business/dashboard, rider /rider/dashboard)
- /auth/forgot-password
- /auth/register
- /auth/verify-email

#### B2  Choose your role

| | |
|---|---|
| **Route** | /auth/register |
| **Who can open it** | Signed-out |
| **Opened from** | Welcome -> Create account; Login -> Create account |
| **Purpose** | Pick how you will use ChopNow before signing up. |

**What it shows**

- Title "Choose how you will use ChopNow"
- Three selectable cards: Customer (buy fresh surplus food at great prices), Vendor (sell surplus food and reduce waste), Rider (deliver orders and earn)
- Continue button; "Already have an account? Log in"

**What the person can do**

- Select a card, Continue

**Leads to**

- Customer or Rider -> /auth/register/account (with the role)
- Vendor -> /auth/register/vendor
- /auth/login

#### B3  Create your account (customer / rider)

| | |
|---|---|
| **Route** | /auth/register/account |
| **Who can open it** | Signed-out (stays open after the account is made) |
| **Opened from** | Choose role |
| **Purpose** | One personal sign-up form shared by customers and riders. The rider variant is headed "JOIN AS A RIDER". |

**What it shows**

- First name, last name
- Email address
- Password (Min. 8 characters) with strength checklist, Confirm password
- Country (Rwanda)
- Checkbox "I agree to the Terms of Service and Privacy Policy" (links open the website)
- Create account
- Sign up with Google; Sign up with Apple (iOS)
- "Already have an account? Log in"

**What the person can do**

- Create account (signs the person in immediately)
- Social sign-up

**States and variants**

- Field errors: first/last name, email format, passwords do not match, terms not ticked
- Server errors in a banner (for example email already used)

**Leads to**

- Customer: /auth/verify-email (or home if already verified)
- Rider: rider role is added, then /become-rider

#### B4  Vendor sign-up, step 1 of 2: your business

| | |
|---|---|
| **Route** | /auth/register/vendor |
| **Who can open it** | Signed-out |
| **Opened from** | Choose role -> Vendor |
| **Purpose** | Collects the business basics. |

**What it shows**

- Progress "Step 1 of 2"
- Business name
- Contact person (first and last name)
- Business type cards: Farmer (fresh produce), Supermarket (groceries and packaged goods), Bakery (bread and pastries), Restaurant (cooked meals)
- Business phone number (Rwandan mobile, used for MoMo / Airtel payout verification)
- Continue to Step 2

**States and variants**

- Validation: name, contact person, phone format, type not chosen

**Leads to**

- /auth/register/vendor/location

#### B5  Vendor sign-up, step 2 of 2: where you are and your login

| | |
|---|---|
| **Route** | /auth/register/vendor/location |
| **Who can open it** | Signed-out, then signed-in while finishing |
| **Opened from** | Vendor step 1 |
| **Purpose** | Collects the shop address and the owner's login, creates the account and the shop. |

**What it shows**

- Progress "Step 2 of 2 / Final Step"
- Street-map preview card and "Use my current location" button
- Shop address (for example KG 9 Ave, Nyarutarama)
- Business email, password, confirm password
- Create vendor account; "By signing up as a vendor you agree to the ChopNow Merchant Terms"

**What the person can do**

- Use my current location (asks for location permission)
- Create vendor account

**States and variants**

- Location off / permission declined / blocked: explains and lets the person type the address
- Location found: asks to add the street name
- If the account is made but the shop fails to save: stays signed in and the button becomes "Save my shop" (retries only the shop)
- A map point is sent only if a real one was found inside Rwanda

**Leads to**

- /auth/verify-email

#### B6  Verify your email

| | |
|---|---|
| **Route** | /auth/verify-email |
| **Who can open it** | Signed-in (new account) or after a login with an unverified email |
| **Opened from** | Sign-up; Login with unverified email |
| **Purpose** | Tells the person to open the link emailed to them. |

**What it shows**

- Yellow envelope badge
- "We sent a verification link to <email>"
- Hint to check spam
- Buttons: I have verified my email, Resend link now (with a countdown), Skip for now, Back to log in

**States and variants**

- Not verified yet: "We cannot see your verification yet. Open the link in your email, then tap this button again."
- Resend sending / sent / failed

**Leads to**

- /auth/email-verified
- /auth/login
- Home (Skip for now)

#### B7  Email verified

| | |
|---|---|
| **Route** | /auth/email-verified |
| **Who can open it** | Signed-in |
| **Opened from** | Verify email |
| **Purpose** | Success page. |

**What it shows**

- Success badge
- "Your email has been verified. You are ready to start rescuing delicious food in Kigali."
- Continue, Dismiss

**Leads to**

- Home of the active role

#### B8  Reset your password (3 steps)

| | |
|---|---|
| **Route** | /auth/forgot-password |
| **Who can open it** | Signed-out |
| **Opened from** | Login -> Forgot password? |
| **Purpose** | One screen with three steps and a success view. |

**What it shows**

- Step 1: email field, Send code, Back to log in
- Step 2 of 3: "Enter the code" - six-box code input, Verify code, Resend code (with countdown), Change email
- Step 3 of 3: "Create a new password" - New password, strength meter, four-rule checklist (8 or more characters, a number, an uppercase letter, a lowercase letter), Confirm new password, Update password
- Success "Password reset - You can now log in with your new password."

**States and variants**

- Invalid email
- Wrong or expired code
- Passwords do not match
- Code resent confirmation

**Leads to**

- /auth/login

#### B9  Session ended

| | |
|---|---|
| **Route** | /auth/session-expired |
| **Who can open it** | Signed-out |
| **Opened from** | Automatic: the server rejected the saved login while in use |
| **Purpose** | Explains why the person was signed out. |

**What it shows**

- "Please log in again - For your security you were signed out."
- Log in button

**Leads to**

- /auth/login

### C. Discovery (customer)

*Finding surplus food. Home, Browse and the product pages are open to guests; saving, carting and ordering ask for a login.*

#### C1  Home

| | |
|---|---|
| **Route** | /home |
| **Who can open it** | Customer; guests |
| **Opened from** | Bottom bar "Home"; after login |
| **Purpose** | The daily feed of surplus deals. |

**What it shows**

- Header: greeting (Good morning / afternoon / evening), "Ready to rescue good food today?", delivery location pill (DELIVER TO, neighbourhood), notification bell, cart bag, profile
- Search row "Search bakeries, meals and groceries" and a Filter button
- Impact banner "See your impact - Your meals rescued and food saved" (signed in)
- Category chips: All, Organic Veggies, Fresh Fruits, Drinks, Instant Food, Dairy Products, Bakery & Breads, Grains & Cereals
- Section "Ending soon" (See all) and section "Near you" (See all N deals)
- Deal cards with photo, discount, price, distance, favourite heart, add button
- "Location is off - Turn on location to see how far each deal is" strip (tappable)
- Skeleton loaders while loading

**What the person can do**

- Tap a deal -> product page
- Tap heart (guests are asked to log in)
- Add to cart
- Tap location pill -> addresses (signed in) or log in (guest)
- Tap category chip to filter
- Open search, filters, cart, notifications, profile

**States and variants**

- Loading skeleton
- Error "We could not load deals" + Try again
- Empty "No deals right now" / "Nothing in this category" (+ Show all deals, Browse shops)
- First visit shows the location primer (see K); a signed-in person with push undecided later sees the notification primer

**Leads to**

- /listings/:id
- /search
- /browse
- /cart
- /notifications
- /profile
- /impact
- /profile/addresses
- /location/off
- /auth/login

#### C2  Search

| | |
|---|---|
| **Route** | /search |
| **Who can open it** | Everyone |
| **Opened from** | Home / Browse search bars |
| **Purpose** | Search surplus food by word, with suggestions and filters. |

**What it shows**

- Search bar with clear button
- Before typing: Recent searches (Clear all), Popular categories grid, "Trending searches in Kigali" (hidden when the server has none)
- Results header with count, sort menu (Sort by: Ending soonest, Nearest, Lowest price, Highest price, Top rated), Filters button, active filter chips, Reset all
- Result cards

**States and variants**

- Loading skeleton
- Error "We could not search right now"
- No results "No matches yet" with art, Clear all filters and popular categories

**Leads to**

- /listings/:id
- Filters sheet

#### C3  Browse

| | |
|---|---|
| **Route** | /browse |
| **Who can open it** | Everyone |
| **Opened from** | Bottom bar "Browse" |
| **Purpose** | Category tiles for shopping by type. |

**What it shows**

- Title "Browse - Shop surplus food deals"
- Search field "Search all surplus categories"
- List/Map view toggle
- Category tiles (gradient with emoji): Bakery & Breads, Organic Veggies, Fresh Fruits, Dairy Products, Instant Food, Drinks, Grains & Cereals (wide tile)

**Leads to**

- /browse/category
- /browse/map
- /search

#### C4  Browse map

| | |
|---|---|
| **Route** | /browse/map |
| **Who can open it** | Everyone |
| **Opened from** | Browse -> Map toggle |
| **Purpose** | Nearby vendors on a map. |

**What it shows**

- Map with vendor pins and your location dot
- Search pill "Search vendors or food", Filters, category chips
- "Center on my location" button
- "Food surplus radius" ring
- Bottom shop card with "View Store"
- Messages "Finding vendors near you... One moment."
- "Turn on location to see where you are."

**States and variants**

- Loading
- Error + Try again
- Location off message

**Leads to**

- /business/:id/profile
- /browse
- /search

#### C5  Category list

| | |
|---|---|
| **Route** | /browse/category |
| **Who can open it** | Everyone |
| **Opened from** | Browse tile; Home "See all" |
| **Purpose** | All deals in one category. |

**What it shows**

- Back to Browse categories
- Sort chip (Change sort) and toggle chips: Under 2,500 RWF, Within 3 km
- Deal cards

**States and variants**

- Loading skeleton
- Error "We could not load deals"
- Empty "No deals here right now - Try removing a filter to see more."

**Leads to**

- /listings/:id

#### C6  Favourites ("Saved Drops")

| | |
|---|---|
| **Route** | /profile/favorites |
| **Who can open it** | Signed-in (guests see a login invitation) |
| **Opened from** | Profile -> Favourites; heart taps |
| **Purpose** | Deals the person saved. |

**What it shows**

- Title "Favourites - Saved Drops", count "N items"
- Saved deal cards
- Trending in Kigali right now (See all)
- Line "Every saved meal prevents food waste in Kigali"

**States and variants**

- Empty "Nothing saved yet - Tap the heart icon on any surplus ... deal"
- Guest "Log in to see your favourites"
- Loading, Error + Try again

**Leads to**

- /listings/:id
- /browse
- /auth/login

#### C7  Product page (listing detail)

| | |
|---|---|
| **Route** | /listings/:id |
| **Who can open it** | Everyone |
| **Opened from** | Any deal card; notification "View deal"; vendor "View listing" |
| **Purpose** | Everything about one deal. |

**What it shows**

- Hero photo with back, share ("Share this deal") and favourite (Save to / Remove from favourites)
- Title, category tag, price and original price, discount, shop row (tap -> shop page)
- Details: Pickup Window, Distance, location-off note
- About this rescue, Ingredients, Allergen Notice, dietary badges (Vegetarian, Vegan, Halal, Gluten-free)
- "Only N left" at 5 or fewer, limit per customer, CO2 saved
- Rescue Quantity stepper (capped at stock and per-customer limit), Total Price, Add to cart bar

**What the person can do**

- Add to cart (opens "Added to your cart!" sheet)
- Share
- Favourite
- Open the shop

**States and variants**

- Loading
- Error "We could not load this deal" + Try again / Go back
- Sold out today / Pickup window ended / No longer available: shows "All Rescued" with "Notify me when this is available again" and similar deals
- Guest: Add to cart and Notify me ask to log in
- Notify me toggle: "We will notify you"; tap again to stop waiting

**Leads to**

- /business/:id/profile
- /cart (from the sheet)
- /auth/login (guests)

#### C8  Shop page (business profile)

| | |
|---|---|
| **Route** | /business/:id/profile |
| **Who can open it** | Everyone |
| **Opened from** | Product page shop row; map card; cart shop card |
| **Purpose** | A shop's details and everything it has on offer. |

**What it shows**

- Hero with shop name, type pill (Bakery & Breads, Farm produce, Supermarket, Restaurant), rating
- Tabs: Offers and About
- Offer rows with Add to cart
- Pickup window text, address, Get Directions (opens the phone's map), call
- "Nothing on offer right now - This shop posts new surplus food most days."

**States and variants**

- Loading
- Error "We could not load this shop" + Try again
- "This shop has not added more details yet."

**Leads to**

- /listings/:id

### D. Cart, checkout and payment

*From the bag to a paid, confirmed order. Cart and everything after it needs a login.*

#### D1  Cart

| | |
|---|---|
| **Route** | /cart |
| **Who can open it** | Signed-in customer |
| **Opened from** | Header bag; Added-to-cart sheet "View cart" |
| **Purpose** | Review items, choose Pickup or Delivery. |

**What it shows**

- Title "Your cart" with item count; Pickup / Delivery switch
- Per shop: shop card with pickup window, "Closes in ...", View directions on map
- Item rows with photo, title, price, stepper (Decrease / Add more, capped at stock "That is all they have"), Remove item
- Delivery mode: "CHOPNOW COURIER - Delivered to your door", note that the price and arrival time are confirmed at checkout, Delivery address card (Add / Edit address), "Delivery notes for courier"
- Order Summary: Subtotal, Pickup Fee, delivery shown as "Confirmed at checkout", Items total
- Clear cart (confirm dialog)
- Sticky Checkout bar

**States and variants**

- Empty "Your cart is empty" + Browse deals
- Delivery with no address: "Add a delivery address to continue." (Checkout disabled)
- Clear cart? "Remove all items from your cart?" Keep items / Clear

**Leads to**

- /checkout
- /profile/addresses
- /browse

#### D2  Payment (checkout)

| | |
|---|---|
| **Route** | /checkout |
| **Who can open it** | Signed-in customer |
| **Opened from** | Cart -> Checkout |
| **Purpose** | Choose how to pay and place the order. |

**What it shows**

- Order summary per shop (Vendor, Subtotal, Delivery fee)
- Delivery details: address chooser (Choose your address, Add address / Add another), "Phone the rider can call" field (Rwandan mobile)
- Courier price lookup text "Getting your delivery price from our courier. This can take up to a minute..." and "Calculating your total..."
- Payment methods: MTN Mobile Money, Airtel Money, Pay in person (Cash on Pickup / Cash on Delivery)
- Place order bar with the total

**States and variants**

- Address without a map point: asks to choose one that has a location
- No rider phone: asks for one
- Quote failed: message + Try again
- Cart empty
- Order could not be placed: server message

**Leads to**

- MoMo number sheet (mobile money)
- /orders/:id/confirmation (pay in person)
- /profile/addresses

#### D3  Mobile Money number (sheet)

| | |
|---|---|
| **Route** | (bottom sheet over Payment) |
| **Who can open it** | Signed-in customer |
| **Opened from** | Place order with MTN or Airtel |
| **Purpose** | Collects the number that will receive the approval prompt. Nothing is created until the number is confirmed. |

**What it shows**

- Title "Enter your Mobile Money number", note "You will get a prompt on your phone to approve."
- Phone field (MTN 78/79, Airtel 72/73 - a number on the other network is refused)
- Pay / Choose how to pay

**Leads to**

- /payment/waiting

#### D4  Check your phone (payment waiting)

| | |
|---|---|
| **Route** | /payment/waiting |
| **Who can open it** | Signed-in customer |
| **Opened from** | After the number sheet; "Complete payment" on an unpaid order |
| **Purpose** | Waits up to two minutes for the customer to approve on their phone. |

**What it shows**

- "Sending the request" then "Check your phone" with a countdown
- Cancel payment button

**States and variants**

- Approved -> confirmation
- Declined by provider: "Payment not completed - No amount was charged to your account." (Try again, Choose another method, Contact support)
- Timed out: "If you approved it on your phone, your order will update on its own."
- Cancelled by the customer
- "Your ChopNow order is saved" - retry reuses the same order, never a second one

**Leads to**

- /orders/:id/confirmation
- /orders
- /checkout

#### D5  Order confirmation

| | |
|---|---|
| **Route** | /orders/:id/confirmation |
| **Who can open it** | Signed-in customer |
| **Opened from** | After a successful payment or a pay-in-person order |
| **Purpose** | Shows the order is placed. |

**What it shows**

- "Your order is placed" (variants: paid pickup, paid delivery, pay in person with "Please pay ... when you collect")
- PICKUP CODE (6 characters, tap to copy "Copied to clipboard") and QR
- Pickup Location (vendor, address, pickup window) or Delivery address and estimated delivery time
- Buttons: Track order, View order, Back to home

**States and variants**

- Details could not load: "You can find them in your orders" + View my orders / Try again

**Leads to**

- /orders/:id/tracking
- /orders/:id
- /home
- /orders

### E. Orders, tracking, reviews and problems (customer)

*Everything after an order exists.*

#### E1  Orders (order history)

| | |
|---|---|
| **Route** | /orders |
| **Who can open it** | Signed-in customer (guests see a login invitation) |
| **Opened from** | Bottom bar "Orders"; confirmation; notifications |
| **Purpose** | All the customer's orders in two tabs. |

**What it shows**

- Tabs: Active and Past
- Search by vendor, filter chips: Date range (sheet: Any time, Last 7 days, Last 30 days, Last 3 months) and status (All statuses, Completed, Cancelled)
- Active cards: shop, items, status pill, pickup window or estimated delivery, "View pickup QR & details", "Track live courier", "Complete payment" (unpaid mobile-money order)
- Past cards: status, total, "View details", Reorder, View receipt, Rate order ("You reviewed" when done)
- Impact card "Total meals rescued through your orders" -> View My Impact

**What the person can do**

- Open an order
- Reorder (re-reads each listing, caps at stock, tells what was left out; opens the shop if nothing is left)
- Rate order
- Track
- Complete payment

**States and variants**

- Loading skeleton
- Error "We could not load your orders"
- Empty: "No active orders" / "No past orders yet" / "No orders match" (Clear filters, Find a deal)
- Guest "Log in to see your orders"
- "Those items are no longer on offer." / "1 item is no longer on offer, so it was left out."

**Leads to**

- /orders/:id
- /orders/:id/tracking
- /orders/:id/review
- /impact
- /auth/login
- /home

#### E2  Order details

| | |
|---|---|
| **Route** | /orders/:id |
| **Who can open it** | Signed-in customer |
| **Opened from** | Orders list; confirmation; notifications |
| **Purpose** | One order in full. |

**What it shows**

- Top bar (back, Help, profile)
- Progress stepper (pickup: Paid, Confirmed, Prep, Ready, Picked up; delivery: Paid, Confirmed, Prep, On the way, Delivered; cash orders start with "Placed")
- Pickup pass card: PICKUP CODE, QR, copy ("Code copied to clipboard!")
- Shop card: address, pickup window, Get directions on map, Call shop
- Delivery card: address, "A courier rider has been booked", Delivery reference, Call delivery help, who receives it
- Items list with quantities
- Receipt Details: Subtotal, fees, total, payment badge (REFUNDED / REFUND ON ITS WAY / PAY ON DELIVERY / PAY AT PICKUP / AWAITING PAYMENT)
- Impact banner (completed orders)
- Buttons: Track order, Rate this order, Cancel order, Complete payment

**States and variants**

- Cancelled: "This order was cancelled." with refund wording
- Completed and already rated: "(You reviewed)" note
- Load error + Try again

**Leads to**

- /orders/:id/tracking
- /orders/:id/review
- Cancel sheet
- Help sheet
- /payment/waiting

#### E3  Track order

| | |
|---|---|
| **Route** | /orders/:id/tracking |
| **Who can open it** | Signed-in customer |
| **Opened from** | Order card / details / confirmation |
| **Purpose** | Live view of a delivery; for a pickup order it shows the order itself. |

**What it shows**

- Map of the delivery (only real points: delivery record or shop / drop-off coordinates), live pill "ON THE WAY", "Live location may be delayed", Recenter map
- Short stepper: Confirmed, Preparing, On The Way, Delivered
- ESTIMATED ARRIVAL, DELIVERY ADDRESS
- Courier card: "A courier rider is on the job", Reference, Call delivery help (a rider name, number and live point appear only when the delivery record has them)
- Messages: "Waiting for the shop", "Waiting for payment", "Getting your order ready", "A courier rider is booked when the shop sends your order out."
- Rate this order when delivered; "Need help with this delivery?"

**States and variants**

- Load error + Try again

**Leads to**

- /orders/:id
- /orders/:id/review

#### E4  Rate your order

| | |
|---|---|
| **Route** | /orders/:id/review |
| **Who can open it** | Signed-in customer |
| **Opened from** | Order details; orders list; notification "Review" |
| **Purpose** | One review per completed order. |

**What it shows**

- Celebration header "Order delivered successfully" / "Order picked up successfully"
- 1-5 star rating ("Tap a star to rate")
- HIGHLIGHT WHAT STOOD OUT chips: Fresh & Delicious, Fast Delivery (delivery orders only), Great Packaging, Great Value
- Comment box (optional, 500 characters)
- RESCUE IMPACT strip
- Submit review, Skip for now

**States and variants**

- "Thank you for your review!" confirmation

**Leads to**

- /orders

#### E5  Report a problem

| | |
|---|---|
| **Route** | /orders/:id/dispute |
| **Who can open it** | Signed-in customer |
| **Opened from** | Help sheet on an order |
| **Purpose** | Opens a dispute. |

**What it shows**

- ORDER CONTEXT card (order, shop, status "Pending")
- Reasons: Food was not as described, Order not received, Wrong item, Payment issue, Other
- "Describe the issue in detail" (minimum length enforced)
- Add photos (optional, up to 3, 5 MB each): camera or gallery
- Submit report

**States and variants**

- Submit disabled until a reason and enough description
- Photos cannot be opened: asks to allow photo access

**Leads to**

- /orders/:id/dispute/submitted

#### E6  Report received

| | |
|---|---|
| **Route** | /orders/:id/dispute/submitted |
| **Who can open it** | Signed-in customer |
| **Opened from** | After submitting a report |
| **Purpose** | Confirms the report. |

**What it shows**

- "Report received - We have received your report."
- Case Details: Reference (ticket TKT-XXXXXXXX), Submitted, Expected response ("We will reply by email")
- Support phone / email lines when the server has them
- Back to orders, Return to home

**Leads to**

- /orders
- /home

### F. Impact (customer)

*Meals, food and CO2 the customer has rescued.*

#### F1  My Impact

| | |
|---|---|
| **Route** | /impact |
| **Who can open it** | Signed-in customer (guests see a login invitation) |
| **Opened from** | Bottom bar "Impact"; Home banner; Profile |
| **Purpose** | Totals and milestones. |

**What it shows**

- Hero "Your Impact Summary"
- Stats: Meals Rescued, Food Saved (kg), CO2e Avoided, Water Saved (note: estimates, worked out when each order is collected)
- Milestones strip with All Badges
- "Meals Rescued Over Time - Last 12 months" mini chart (opens Impact over time)
- "How we calculate impact" link
- Share my impact (share sheet with real totals only)

**States and variants**

- No rescues yet: "Your impact starts with your first rescue" + Find a deal
- Guest: "Log in to see your impact"
- Loading skeleton; error + Try again

**Leads to**

- /impact/over-time
- /impact/badges
- /impact/how-it-works
- /home
- /auth/login

#### F2  Impact over time

| | |
|---|---|
| **Route** | /impact/over-time |
| **Who can open it** | Signed-in customer |
| **Opened from** | My Impact chart card |
| **Purpose** | Trend charts. |

**What it shows**

- Segments Week / Month (Week = last 7 days from completed orders; Month = the server's 12 months)
- "CO2e Emissions Avoided - Cumulative reduction" with a total
- Bar chart of meals rescued
- Recent orders list (tap -> order)
- "How we calculate these numbers"

**States and variants**

- "Not available yet" / "Your rescues will show up here after your first completed order."
- Loading, error + Try again

**Leads to**

- /orders/:id
- /impact/how-it-works

#### F3  Your Badges

| | |
|---|---|
| **Route** | /impact/badges |
| **Who can open it** | Signed-in customer |
| **Opened from** | My Impact -> All Badges |
| **Purpose** | Milestone badges. |

**What it shows**

- "Your Badges - Celebrate your milestones"
- Featured milestone cards: First Rescue (1 meal), Food Waste Warrior (20 meals), Carbon Crusader (50 kg CO2e), Kigali Legend (100 meals), each with progress or Earned (with the earned-on date from the server)
- "Automatic Tracking" note
- How we calculate impact

**What the person can do**

- Tap a badge -> badge detail sheet (PROGRESS, STATUS, "Goal reached", Share my impact, Keep exploring badges)

**Leads to**

- /impact/how-it-works

#### F4  How we calculate impact

| | |
|---|---|
| **Route** | /impact/how-it-works |
| **Who can open it** | Everyone signed in |
| **Opened from** | Impact screens |
| **Purpose** | The method in plain words. |

**What it shows**

- METHODOLOGY & DATA
- 1. Meals Rescued (refunded orders excluded)
- 2. Food Rescued (kg): quantity x unit weight by title / category
- 3. CO2e and Water Saved: kg x per-category factors
- Factors by Category table straight from the server (estimates marked with *)
- Notes: refunds are not counted; methane from landfill is not counted
- Sources
- Got it, back to My Impact

**States and variants**

- "We could not load the factor table right now." + Try again

**Leads to**

- /impact

### G. Notifications

*The in-app inbox. Customers, vendors and riders all use the same two screens.*

#### G1  Notifications

| | |
|---|---|
| **Route** | /notifications |
| **Who can open it** | Signed-in (any role) |
| **Opened from** | Bell icon on Home / vendor / rider headers; push tap |
| **Purpose** | The inbox. |

**What it shows**

- Filter chips: All, Unread, Orders, Payments
- Cards with type badge ("Order update - Ready for pickup", "Payment", "Deal alert", "Review"), title, time, unread dot, one action button when the server linked an order or deal (View code, View order, Receipt, Review, View deal, My impact)
- Notification Preferences link (-> Account settings)
- "Kigali Tip" card about enabling push

**States and variants**

- Empty "No notifications to display" + Explore surplus food
- Error + Try again
- Loading

**Leads to**

- /notifications/:id
- /profile/settings
- /home

#### G2  Notification detail

| | |
|---|---|
| **Route** | /notifications/:id |
| **Who can open it** | Signed-in |
| **Opened from** | Tap a notification (marks it read) |
| **Purpose** | One notification in full. |

**What it shows**

- Type pill, title, message, time
- For "order ready": the pickup pass (code + QR) and the shop card
- Buttons: View order, Back to notifications

**States and variants**

- Not found / dropped connection + Try again

**Leads to**

- /orders/:id
- /notifications

### H. Profile, account, help and legal

*The customer's account area. Help, Contact, Privacy, Terms and Sell Surplus are also open to signed-out visitors.*

#### H1  Profile hub

| | |
|---|---|
| **Route** | /profile |
| **Who can open it** | Signed-in customer |
| **Opened from** | Bottom bar "Profile" |
| **Purpose** | The account home. |

**What it shows**

- Identity card: avatar (initials or photo), name, email, role chip ("Business owner" etc.), Edit profile
- Account & features: Profile details, Password & Security, My addresses, Favourites, My Impact, Notifications, Switch role (only when the person has more than one role)
- Earn with ChopNow: "Become a ChopNow rider"
- Partner with us: "Sell Surplus on ChopNow" -> Register as a Vendor
- Help & FAQ, Contact us (Write to us), Terms of Service, Privacy Policy
- Settings
- Log out (confirm dialog)
- App version footer

**What the person can do**

- Switch role (sheet)
- Log out

**Leads to**

- /profile/edit
- /profile/settings
- /profile/addresses
- /profile/favorites
- /impact
- /notifications
- /become-rider
- /sell
- /help
- /contact
- /legal/terms
- /legal/privacy

#### H2  Edit profile

| | |
|---|---|
| **Route** | /profile/edit |
| **Who can open it** | Signed-in |
| **Opened from** | Profile hub |
| **Purpose** | Change name, phone, photo. |

**What it shows**

- Avatar with "Change photo" -> sheet: Choose from gallery, Take a photo
- First name, Last name, Mobile number (MTN / Airtel), Email (read-only)
- Save changes, Cancel changes

**States and variants**

- Validation messages
- "Profile updated." / "Photo updated."
- Photo access refused: message

**Leads to**

- /profile

#### H3  My addresses

| | |
|---|---|
| **Route** | /profile/addresses |
| **Who can open it** | Signed-in |
| **Opened from** | Profile; Cart; Checkout; Home location pill |
| **Purpose** | Saved delivery addresses. |

**What it shows**

- List of address cards: street, city, Default badge, edit and delete
- Warning on an address with no map point: "Not located on the map - tap edit and use the GPS button, or add more detail."
- Add Address (sheet): Autofill GPS, Street Address, city, Save Changes (title "Edit Address" when editing)
- Delete confirm "Remove this address?" Cancel / Delete

**States and variants**

- Empty "No addresses yet - Add a delivery address to make checkout faster"
- Location services disabled / permission denied / permanently denied messages
- Street address required

**Leads to**

- Back to where it was opened from

#### H4  Account settings

| | |
|---|---|
| **Route** | /profile/settings |
| **Who can open it** | Signed-in (any role) |
| **Opened from** | Profile hub; vendor More; rider Profile; Notifications |
| **Purpose** | Security, notification switches, danger zone. |

**What it shows**

- Security: Biometrics switch ("Verify your identity to enable quick sign-in"), Change Password
- Notifications: Push notifications, Email notifications, Order status updates, Promotional alerts (each a switch)
- Business (vendors): My businesses, Payouts & earnings
- Danger zone: Delete account

**Leads to**

- /profile/password
- /business/dashboard
- /business/payouts
- Delete account dialog

#### H5  Change password

| | |
|---|---|
| **Route** | /profile/password |
| **Who can open it** | Signed-in |
| **Opened from** | Account settings |
| **Purpose** | Two steps because the server emails a code. |

**What it shows**

- Step 1: Current password, New password with strength meter and four-rule checklist, Retype new password, Update password ("we'll email you a 6-digit code to confirm it")
- Step 2 "Check your email": six-box code, Confirm and update, Send a new code
- Note: "When your password changes, ChopNow signs you out on every device."

**States and variants**

- Wrong current password
- Wrong code
- "We sent you a new code."

**Leads to**

- /auth/login (this device is signed out, with the "Password updated" notice)

#### H6  Help and FAQ

| | |
|---|---|
| **Route** | /help |
| **Who can open it** | Everyone |
| **Opened from** | Profile; vendor More; rider Profile; order Help sheet |
| **Purpose** | Searchable FAQ. |

**What it shows**

- Title "Help & FAQ", search field "Search questions, topics or keywords..."
- Category chips, expandable question tiles (the website's FAQ plus two payment answers written for the app)
- "Still need help?": support email and phone when the server has them, "Send us a message"

**States and variants**

- "No questions match" with a link to write to us

**Leads to**

- /contact

#### H7  Contact us

| | |
|---|---|
| **Route** | /contact |
| **Who can open it** | Everyone |
| **Opened from** | Help; Profile; error screens |
| **Purpose** | A support form. |

**What it shows**

- Subject / Topic picker (sheet): General Inquiry / Order Support, Partner Bakery or Store Inquiry, Payment or Refund Inquiry, Pickup & Delivery Question, Product Feedback & Suggestions
- Your name, Email address ("We will reply to this address."), Order number (optional), Message
- Send message
- Support email card

**States and variants**

- Name / email validation
- Send failure message

**Leads to**

- /contact/sent

#### H8  Message sent

| | |
|---|---|
| **Route** | /contact/sent |
| **Who can open it** | Everyone |
| **Opened from** | After sending a message |
| **Purpose** | Confirmation with a reference. |

**What it shows**

- "Thanks, your message has been sent!"
- Reference ID (MSG-XXXXXXXX)
- Urgent help lines (when set)
- Back to home, View Help & FAQ

**Leads to**

- /home
- /help

#### H9  Privacy Policy

| | |
|---|---|
| **Route** | /legal/privacy |
| **Who can open it** | Everyone |
| **Opened from** | Profile; sign-up footers; vendor More; rider Profile |
| **Purpose** | The website's full privacy policy. |

**What it shows**

- Table of Contents chips (Tap to jump)
- Section cards
- "Questions about this? Contact us"
- "Read this on the website"

**Leads to**

- /contact

#### H10  Terms of Service

| | |
|---|---|
| **Route** | /legal/terms |
| **Who can open it** | Everyone |
| **Opened from** | Same as Privacy Policy |
| **Purpose** | The website's full terms. |

**What it shows**

- Same layout as Privacy Policy

**Leads to**

- /contact

#### H11  Sell Surplus

| | |
|---|---|
| **Route** | /sell |
| **Who can open it** | Everyone |
| **Opened from** | Profile -> Sell Surplus on ChopNow |
| **Purpose** | The vendor pitch and the way in. |

**What it shows**

- Hero "Sell your surplus food"
- Benefits: Reach nearby customers, Get paid by Mobile Money, Track your impact
- How it works: List your surplus, Customers order and pay (MTN MoMo / Airtel Money), Customers collect or receive delivery (digital pickup confirmation)
- Eligible vendor types: Bakeries, Restaurants, Supermarkets, Local Farmers, Cafes & Juice Bars
- Buttons: Register your business, Learn more about vendor terms, "Already a registered vendor? Log in to Vendor Portal"

**What the person can do**

- Signed out -> vendor sign-up
- Signed-in customer -> confirm dialog "Add a business to your account?" (keeps the customer account, can switch roles) then adds the vendor role and opens Create shop
- Existing vendor -> dashboard

**Leads to**

- /auth/register/vendor
- /business/create
- /business/dashboard
- /auth/login
- /legal/terms

### I. Vendor (business owner)

*Shops that sell surplus food. Bottom bar: Home, Listings, Orders, Payouts, More. Every /business screen is for the business-owner role only; other roles are sent to /home.*

#### I1  Add your shop

| | |
|---|---|
| **Route** | /business/create |
| **Who can open it** | Signed-in customer or vendor without a shop |
| **Opened from** | Sell Surplus (signed-in customer); dashboard "Add my shop" |
| **Purpose** | Creates the shop record. |

**What it shows**

- "Add your shop - Tell us about your shop"
- Business type, Business name, Business phone number, Shop address
- Continue to verification

**States and variants**

- Validation for each field
- "Please log in again."

**Leads to**

- /business/verify

#### I2  Verify your business, step 1: details

| | |
|---|---|
| **Route** | /business/verify |
| **Who can open it** | Vendor |
| **Opened from** | Create shop; dashboard banner; "Update my details" |
| **Purpose** | Business details for review. |

**What it shows**

- Business type cards, Business name (as registered), Business phone number
- Business location in Kigali: "Use my current location" and address field (KG 9 Ave, House 14, Nyarutarama); "Location set on the map" confirmation
- Continue to Documents

**States and variants**

- "Add your shop first" when no shop exists
- Load error + Try again

**Leads to**

- /business/verify/documents
- /business/create

#### I3  Verify your business, step 2: documents

| | |
|---|---|
| **Route** | /business/verify/documents |
| **Who can open it** | Vendor |
| **Opened from** | Verify step 1 |
| **Purpose** | Upload one official document. |

**What it shows**

- "Upload your documents": business license, tax registration certificate or trading license
- Choose a file / Browse files / Select from Device (PDF, PNG, JPG up to 10 MB)
- Uploaded certificate card with Preview certificate and Replace certificate
- Privacy line "We use your document only to verify your business."
- Continue to Step 3

**Leads to**

- /business/verify/review

#### I4  Verify your business, step 3: review and submit

| | |
|---|---|
| **Route** | /business/verify/review |
| **Who can open it** | Vendor |
| **Opened from** | Verify step 2 |
| **Purpose** | Final check. |

**What it shows**

- Business Information (Registered Trade Name, Business Type, phone, Location) with Edit
- Uploaded Documents with Edit ("No document yet. Tap Edit to add one.")
- Checkbox "I confirm that all information and documents provided are accurate and genuine."
- Submit for review, Save and exit for now

**States and variants**

- A shop with no real map point or no document cannot be submitted (server rules; messages shown)

**Leads to**

- /business/pending-review
- /business/verify

#### I5  Application status: pending / needs action

| | |
|---|---|
| **Route** | /business/pending-review |
| **Who can open it** | Vendor |
| **Opened from** | After submit; dashboard banner |
| **Purpose** | Shows where the application is. |

**What it shows**

- Pending: "APPLICATION UNDER REVIEW - Application pending review", Reference ID, "We will notify you in the app once reviewed.", Back to home
- Rejected: "ACTION REQUIRED - Application not approved", "Message from reviewer", Update my details, Need assistance?

**Leads to**

- /business/verify (Update my details)
- Home

#### I6  You are approved

| | |
|---|---|
| **Route** | /business/approved |
| **Who can open it** | Vendor |
| **Opened from** | First dashboard visit after approval (shown once) |
| **Purpose** | Celebration and next steps. |

**What it shows**

- "VERIFIED VENDOR - You are approved - You can now list surplus food"
- What you can do right now: set rescue prices, quantities and pickup windows; set up store hours and pickup location; receive and verify customer orders
- Go to my dashboard

**Leads to**

- /business/dashboard

#### I7  Vendor dashboard

| | |
|---|---|
| **Route** | /business/dashboard |
| **Who can open it** | Vendor |
| **Opened from** | Bottom bar "Home"; after login as vendor |
| **Purpose** | Today at a glance. |

**What it shows**

- Header with shop name, store status (Store Open - Accepting Orders / Store Closed) and bell
- Sales card (today, from orders in Kigali time)
- Stats: To prepare, Completed, Surplus left
- Quick Actions: New listing (Add surplus), Scan code (Verify order), Orders, Store Controls (Open now / Closed)
- Orders Needing Attention (View all; "All caught up.")
- Shop Sustainability Impact (This Month: meals rescued)

**States and variants**

- No shop yet: "Add your shop to start selling"
- Pending / rejected application banners
- Inline retry when a part fails to load

**Leads to**

- /business/listings/new
- /business/orders/verify
- /business/orders
- /business/orders/:id
- Store hours sheet
- /notifications
- /business/more
- /business/create
- /business/verify
- /business/pending-review
- /business/approved

#### I8  Listings

| | |
|---|---|
| **Route** | /business/listings |
| **Who can open it** | Vendor |
| **Opened from** | Bottom bar "Listings" |
| **Purpose** | All the shop's surplus batches. |

**What it shows**

- Title "Listings", search "Search listings by name, category...", sort (Sort listings)
- Tabs with counts: All, Draft, Active, Sold out, Expired, Paused
- Sort sheet: Newest first, Closing soonest, Lowest stock
- Cards: photo, title, price, "N left", pickup window, status badge, Edit batch, Relist
- New listing floating button

**States and variants**

- "No listings yet - Create your first listing" with tips
- "No listings match your search" + Show all listings

**Leads to**

- /business/listings/new
- /business/listings/:id/edit

#### I9  New listing, step 1: basic info

| | |
|---|---|
| **Route** | /business/listings/new |
| **Who can open it** | Vendor |
| **Opened from** | Listings button; dashboard quick action |
| **Purpose** | Photo and the basics. |

**What it shows**

- "Create a surplus listing"
- Product photo (taken live with the camera only; Take product photo, Replace photo, Delete photo)
- Product name, Category (Bakery & Breads, Prepared Meals, Fruits & Vegetables, Dairy Products, Meat & Fish, Grains & Pantry, Drinks, Other surplus)
- Description
- Original (RWF), Offer price (RWF) with discount pill
- Stock quantity available today (stepper) and unit
- Continue to Step 2

**States and variants**

- Camera not available: asks to allow camera access
- Field errors

**Leads to**

- /business/listings/new/details

#### I10  New listing, step 2: pickup and details

| | |
|---|---|
| **Route** | /business/listings/new/details |
| **Who can open it** | Vendor |
| **Opened from** | Step 1 |
| **Purpose** | Pickup window, allergens, tags and preview. |

**What it shows**

- Pickup window: From time, To time, Available until date and time
- Allergen information: add custom allergen, quick-add chips Dairy, Eggs, Nuts, Soy, Gluten
- Dietary tags: Vegetarian, Vegan, Halal, Gluten-free
- Customer preview (how it appears in the app)
- Publish listing, Save as draft

**What the person can do**

- Publish: creates a draft, uploads the live photo, then makes it active; a failure part-way leaves a draft and a retry reuses it (never a second listing)

**States and variants**

- "Closing time must be after opening time"
- "Saved as a draft"

**Leads to**

- /business/listings/published
- /business/listings

#### I11  Listing published

| | |
|---|---|
| **Route** | /business/listings/published |
| **Who can open it** | Vendor |
| **Opened from** | After Publish |
| **Purpose** | Success page. |

**What it shows**

- "LISTING IS LIVE - Your listing is live!"
- Summary with pickup window
- View listing, Add another surplus listing, Back to dashboard

**Leads to**

- /listings/:id
- /business/listings/new
- /business/dashboard

#### I12  Edit listing

| | |
|---|---|
| **Route** | /business/listings/:id/edit |
| **Who can open it** | Vendor |
| **Opened from** | Listings card; "Relist" |
| **Purpose** | Change a listing; also used to relist. |

**What it shows**

- Product name, prices, description, photo (replace)
- Listing Status: Active (visible), Paused (hidden), Sold out (shown as sold out), Draft (not visible)
- Switches: Mark as Sold out, Pause listing
- Adjust Available Stock (Live Inventory stepper)
- Pickup Window (sheet with From / To time)
- Buttons: Save changes, Publish listing (draft), Relist now (title "Relist Listing": say how many you have now and a new window), Save draft, Delete listing (confirm "Delete this listing?" Keep listing / Delete)

**States and variants**

- Listing not found + Back to listings
- "Changes saved" / "Listing published" / "Listing is live again" / "Listing deleted"
- "Set how many you have left (at least 1)."

**Leads to**

- /business/listings

#### I13  Vendor orders

| | |
|---|---|
| **Route** | /business/orders |
| **Who can open it** | Vendor |
| **Opened from** | Bottom bar "Orders"; notifications; dashboard |
| **Purpose** | The order queue (updates live). |

**What it shows**

- Four tabs: Pending, Preparing, Ready, History
- Search "Search by order # or customer...", Filter orders sheet (All orders, Pickup only, Delivery only)
- Order cards: number, customer, items, time, status, "View and accept"

**States and variants**

- Empty per tab: "No new orders", "Nothing to prepare", "Nothing waiting for pickup", "No past orders yet"; "No orders match"
- An order still awaiting mobile-money payment is hidden

**Leads to**

- /business/orders/:id

#### I14  Vendor order details

| | |
|---|---|
| **Route** | /business/orders/:id |
| **Who can open it** | Vendor |
| **Opened from** | Order card; dashboard; push |
| **Purpose** | Work one order. |

**What it shows**

- Header "New Order" / status
- Items to Pack with tick boxes (checklist kept on the phone)
- Customer Note
- You receive (the shop's food money; the delivery fee is never shown)
- Pickup Window, Pickup code, or Delivery with address, Who receives it, Call recipient, Courier booking
- Action buttons depend on the status (see the matrix in the reference section): Accept, Decline Order, Start preparing, Mark as ready for pickup, Verify pickup, Send out, Mark delivered, Cancel order

**States and variants**

- Cancelled order banner
- Courier already booked: cancel is removed and "ChopNow marks it delivered" is shown
- Order not found

**Leads to**

- /business/orders
- /business/orders/:id/verify

#### I15  Verify pickup

| | |
|---|---|
| **Route** | /business/orders/verify and /business/orders/:id/verify |
| **Who can open it** | Vendor |
| **Opened from** | Dashboard "Scan code"; order "Verify pickup" |
| **Purpose** | Hand an order over after checking the customer's code. |

**What it shows**

- Camera scanner with frame "Align customer QR code inside frame", CAMERA ACTIVE, flashlight toggle, Upload from gallery
- Or enter code manually: 6-Character Pickup Code (the customer shows it under their QR)
- Confirm pickup

**States and variants**

- A scanned QR counts only if it is exactly 6 letters or digits
- "Enter all 6 characters of the pickup code."
- Camera not available: asks to allow camera access
- Wrong code message

**Leads to**

- /business/orders/pickup-confirmed

#### I16  Pickup confirmed

| | |
|---|---|
| **Route** | /business/orders/pickup-confirmed |
| **Who can open it** | Vendor |
| **Opened from** | After a successful verification |
| **Purpose** | Handover receipt. |

**What it shows**

- "HANDOVER COMPLETE - Pickup Confirmed - The order was handed over to the customer."
- Customer (Verified), Handover Time, Surplus Items, Payment Mode
- IMPACT MILESTONE (kg and CO2 for this order)
- Back to Orders, Scan Another Pickup

**Leads to**

- /business/orders
- /business/orders/verify

#### I17  Payouts

| | |
|---|---|
| **Route** | /business/payouts |
| **Who can open it** | Vendor |
| **Opened from** | Bottom bar "Payouts"; Account settings |
| **Purpose** | Balance and cash-out. |

**What it shows**

- AVAILABLE FOR PAYOUT card with Request payout
- Rules: minimum amount, one request per interval, hold period after each order ("ChopNow never holds your money longer than the hold period")
- Default Payout Destination (Not set up yet / Active), Add payout method / Change method
- Disbursement History rows with status
- Download statement (CSV through the share sheet)

**States and variants**

- "No payouts yet."
- "Payout requested. We will let you know when it is paid."
- "Nothing to put in a statement yet."
- Request refused with the server's reason (minimum, interval, hold, nothing available)

**Leads to**

- Request payout sheet
- Payout method sheet

#### I18  Customer reviews

| | |
|---|---|
| **Route** | /business/reviews |
| **Who can open it** | Vendor |
| **Opened from** | More -> Customer reviews |
| **Purpose** | Read and reply. |

**What it shows**

- Summary card: average and star bars (from the reviews loaded), total
- Review cards: stars, comment, order number, highlight tags, date, "Your reply" with Edit reply; reply box with Send Reply / Cancel (500 characters; a second reply overwrites the first)

**States and variants**

- "No reviews yet - When a customer rates an order, their review shows here"
- "No reviews with comments yet."

#### I19  Analytics

| | |
|---|---|
| **Route** | /business/analytics |
| **Who can open it** | Vendor |
| **Opened from** | More -> Analytics |
| **Purpose** | Sales over time. |

**What it shows**

- Range segments Week / Month / Year
- Total Sales, Completed Orders, Meals Rescued
- Performance Overview bar chart "Sales volume over time" (tap a bar for the details); note that sales exclude delivery fees

#### I20  More and settings (vendor)

| | |
|---|---|
| **Route** | /business/more |
| **Who can open it** | Vendor |
| **Opened from** | Bottom bar "More" |
| **Purpose** | Shop menu. |

**What it shows**

- Shop header with Verified badge and Accepting Orders / Closed now
- Shop & Operations: Shop profile, Payout method, Analytics, Customer reviews, Notifications
- Support & Kigali Desk: Help and FAQ, Contact us, Terms of Service, Privacy Policy
- Account: Switch to customer view, Log out (confirm)

**Leads to**

- /business/shop
- /business/payouts
- /business/analytics
- /business/reviews
- /profile/settings
- /help
- /contact
- /legal/terms
- /legal/privacy
- /home

#### I21  Shop profile

| | |
|---|---|
| **Route** | /business/shop |
| **Who can open it** | Vendor |
| **Opened from** | More -> Shop profile |
| **Purpose** | Edit what customers see. |

**What it shows**

- Change shop picture
- Shop name, Shop phone number, About your shop
- Address (read-only: "No address on file" or the address; changes go through support - Contact support)
- Opening hours (opens the store hours sheet; "Not set: shown as open all day"; Open now / Closed now)
- Save changes

**States and variants**

- "Shop profile saved"

**Leads to**

- /contact

### J. Rider

*Delivery riders. Bottom bar: Home, Deliveries, Earnings, Profile. Every /rider screen is for the rider role only.*

#### J1  Become a rider (landing, steps, status)

| | |
|---|---|
| **Route** | /become-rider |
| **Who can open it** | Signed-in customer or rider |
| **Opened from** | Profile -> Become a rider; rider sign-up |
| **Purpose** | One screen that follows the application status. |

**What it shows**

- No application: landing "Deliver and earn" (Become a rider, "Already registered as a delivery partner? Log in"), then Step 1 Vehicle Selection (Bicycle, Motorcycle, Car), Step 2 Identity & Details (National ID number NIDA 16 digits, Vehicle plate for motorcycle or car, Your phone number when the account has none), Step 3 Verification Photos (Vehicle photo or registration document; National ID or passport front & back; camera or file, retake / change; photo requirements)
- Pending: "APPLICATION UNDER REVIEW", Reference ID, Assigned Vehicle, Submission Time, Back to home
- Rejected: "ACTION REQUIRED - Application not approved", Message from reviewer, Update my details (both photos are required again)
- Approved: "Go online to start receiving delivery requests." - Open rider home

**States and variants**

- Phone format error
- Camera not available

**Leads to**

- /rider/dashboard
- /home
- /profile
- /auth/login

#### J2  Rider home

| | |
|---|---|
| **Route** | /rider/dashboard |
| **Who can open it** | Rider |
| **Opened from** | Bottom bar "Home"; after login as rider |
| **Purpose** | Go online and receive requests. |

**What it shows**

- Top bar with logo, notifications, profile
- Status card: "You are offline / online", slide to go online ("Slide to go online"; "Ready for orders - Go online to start receiving delivery requests across Nyarutarama, Kimironko & Kacyiru")
- Map of where you are
- Waiting for delivery requests...
- New requests list with fee and distance (refreshed every 15 seconds while online)
- Active delivery card ("Heading to pickup", "On the way to the customer", "Delivery in progress")
- Rider Support bar

**States and variants**

- "Finish your delivery before going offline."
- Location off strip "Location is off. Tap to fix it."
- Error + Try again

**Leads to**

- /rider/requests/:id
- /rider/deliveries/:id
- /location/off
- /notifications
- /rider/profile

#### J3  New delivery request

| | |
|---|---|
| **Route** | /rider/requests/:id |
| **Who can open it** | Rider |
| **Opened from** | Rider home request card |
| **Purpose** | Accept or decline a job. |

**What it shows**

- "New Request!" with Estimated Earnings, Pickup Vendor, Delivery Area, Distance
- Map from pickup to drop-off
- 45-second countdown (local)
- Accept, Decline, Helpline

**States and variants**

- "This request is no longer available - Another rider may have taken it." (409)
- Decline or time-out hides it on this phone only

**Leads to**

- /rider/deliveries/:id
- /rider/dashboard

#### J4  Delivery (5 pages)

| | |
|---|---|
| **Route** | /rider/deliveries/:id |
| **Who can open it** | Rider |
| **Opened from** | Accepted request; active delivery card |
| **Purpose** | One screen that moves through the delivery. |

**What it shows**

- 1 Navigate to Pickup: vendor, address, Call Vendor, External Map (opens the phone's map), "Arrived at pickup"
- 2 Confirm Pickup: item checklist ("Check the bag against the order"), "Picked up & Start Delivery" (sets picked up then in transit); unticked items ask first (dialog "Check everything first?")
- 3 Navigate to Customer: "ON ROUTE TO CUSTOMER", customer address and note, Call, Send SMS to customer, "Arrived at customer"
- 4 Complete Delivery: Order Summary, optional Proof photo (camera), "Complete delivery"
- 5 Delivery complete!: "EARNINGS CREDITED TO YOUR BALANCE", Back to online / Next delivery, View delivery receipt
- Live location banner: if tracking fails, says the customer cannot follow the delivery

**States and variants**

- Cancelled: "This delivery was cancelled"
- Failed: "This delivery could not be completed"
- Load error / not found

**Leads to**

- /rider/dashboard
- /rider/deliveries

#### J5  Deliveries

| | |
|---|---|
| **Route** | /rider/deliveries |
| **Who can open it** | Rider |
| **Opened from** | Bottom bar "Deliveries" |
| **Purpose** | History and in-progress list. |

**What it shows**

- Rows with status: In progress, Delivered, Cancelled, Failed

**States and variants**

- "No deliveries yet - Go online from Home to start receiving requests."

**Leads to**

- /rider/deliveries/:id

#### J6  Earnings

| | |
|---|---|
| **Route** | /rider/earnings |
| **Who can open it** | Rider |
| **Opened from** | Bottom bar "Earnings" |
| **Purpose** | Money earned and payouts. |

**What it shows**

- Today / This week / Weekly Earnings bars (Monday to Sunday, tap a bar for the amount)
- Available for Payout and Request payout (Mobile Money to the phone on the rider profile)
- Completed deliveries list
- Payout history
- "Payout query? Contact"

**States and variants**

- "Add a phone number to your profile first"
- "No payouts yet."
- "Payout requested. We will let you know when it is paid."

**Leads to**

- /contact

#### J7  Rider profile

| | |
|---|---|
| **Route** | /rider/profile |
| **Who can open it** | Rider |
| **Opened from** | Bottom bar "Profile" |
| **Purpose** | Rider menu. |

**What it shows**

- Name, Online / Offline status
- Account: Notifications, Account settings
- Support & legal: Help & FAQ, Contact us, Terms of Service, Privacy Policy
- Switch to customer view
- Log out (confirm: "You will stop receiving delivery requests until you log back in.")

**Leads to**

- /notifications
- /profile/settings
- /help
- /contact
- /legal/terms
- /legal/privacy
- /home

### K. System states and permission screens

*Screens that appear because of the phone, the network or the server rather than because the person asked for them. Offline, Maintenance and Update are full-screen overlays (the "system gate") that cover whatever is open.*

#### K1  Offline (overlay)

| | |
|---|---|
| **Route** | (system gate, no route) |
| **Who can open it** | Everyone |
| **Opened from** | The phone has no connection |
| **Purpose** | Blocks the app while the phone is offline. Lifts by itself when the connection returns. (A sleeping server is never mistaken for offline.) |

**What it shows**

- "You are offline - Check your connection and try again."
- "Checking signal..." animation
- Try again; "Saved items are still available to view."

#### K2  Maintenance (overlay)

| | |
|---|---|
| **Route** | (system gate, no route) |
| **Who can open it** | Everyone |
| **Opened from** | The server answers 503 with maintenance mode, or the public settings say so |
| **Purpose** | Tells people the service is paused. |

**What it shows**

- "We are making ChopNow better - We will be back shortly."
- Check again

#### K3  Update required (overlay)

| | |
|---|---|
| **Route** | (system gate, no route) |
| **Who can open it** | Everyone |
| **Opened from** | The installed version is older than the server's minimum version |
| **Purpose** | Forces an update. |

**What it shows**

- "Update ChopNow - A new version is needed to keep ordering."
- Update now (Play Store on Android; the website on iOS until the App Store listing exists)

#### K4  Page not found

| | |
|---|---|
| **Route** | (unknown route) |
| **Who can open it** | Everyone |
| **Opened from** | Any address the router does not know |
| **Purpose** | Friendly 404. |

**What it shows**

- "We could not find that page - The page may have moved or no longer exists."
- Back to home

**Leads to**

- /home

#### K5  Something went wrong

| | |
|---|---|
| **Route** | /error |
| **Who can open it** | Everyone |
| **Opened from** | A screen failed to build or a fatal error was caught |
| **Purpose** | Friendly error (in release builds a broken widget shows a kind message instead of the grey box). |

**What it shows**

- "Something went wrong - It is on our side. Please try again in a moment."
- Try again, Contact support

**Leads to**

- /contact
- /home

#### K6  Find surplus food near you (location primer)

| | |
|---|---|
| **Route** | /location/allow |
| **Who can open it** | Customer |
| **Opened from** | First Home visit, once |
| **Purpose** | Explains why location is needed before the phone's own prompt. |

**What it shows**

- "Find surplus food near you - ChopNow uses your location to show nearby vendors and for delivery."
- Allow location (opens the phone prompt), Enter address manually

**Leads to**

- /home

#### K7  Location is off

| | |
|---|---|
| **Route** | /location/off |
| **Who can open it** | Everyone |
| **Opened from** | Home "Location is off" strip; rider home strip |
| **Purpose** | Fix location or type an address. |

**What it shows**

- "Location is off - Turn on location in your phone settings to see nearby vendors."
- Open settings
- "Or search for an address": Search for an address field with suggestions (kept inside Rwanda), Use this address (saved on the phone)

**Leads to**

- /home

#### K8  Stay in the loop (notification primer)

| | |
|---|---|
| **Route** | /notifications/allow |
| **Who can open it** | Signed-in |
| **Opened from** | Once, only when push permission is undecided (never on iOS) |
| **Purpose** | Asks before the phone prompt. |

**What it shows**

- "Stay in the loop - Get updates on your orders and pickups."
- Turn on notifications, Not now

**Leads to**

- /home

## Part 4. Sheets, pickers, dialogs and messages

### 4.1 Bottom sheets and pickers

| Name | Where it opens | What it contains and does |
|---|---|---|
| Guest prompt | Add to cart, favourite, Notify me while signed out | Title such as "Log in to add to your cart" / "Log in to save favourites" / "Log in to get notified"; choices to log in or create an account; dimmed forest-green backdrop. |
| Filters | Home filter button, Search, Category list, Browse map | Sort by (Ending soonest, Nearest, Lowest price, Highest price, Top rated); Category chips; Dietary preferences (Vegetarian, Vegan, Halal, Gluten-free); Avoid allergens; Fulfillment type (Pickup - at the shop, Delivery - to your door); Maximum distance slider (Any distance); Price range (Min / Max, RWF); live "Show N results"; Reset; Close filters. |
| Added to your cart! | After Add to cart on a product or shop offer | Item count, pickup note ("Orders from <shop> must be picked up between ..."), View cart, "Keep browsing surplus food". |
| Order help ("How can we help?") | Help button on order screens | Report a problem with this order, Call support, Email support, Help centre, Questions and answers (support lines hidden when the server has none). |
| Cancel this order? | Order details -> Cancel order (customer) | ORDER ACTION header; shop and items; refund line only when a mobile-money order was really paid ("as the payment provider allows"); ITEMS TO RESTORE; You paid / Order total; optional reason list (Cannot make it to pickup window, Long preparation time, Other reason - none preselected); Cancel order, Keep order. |
| Mobile Money number | Payment / Complete payment | Phone field with network check (MTN 78/79, Airtel 72/73); starts the payment session. |
| Badge detail | Tap a badge | Badge art, name, "Milestone Achieved - Earned <date>" or PROGRESS bar, STATUS, "Goal reached / 100% Complete", Share my impact, Keep exploring badges, Close badge. |
| Switch role | Profile -> Switch role (only with more than one role) | Radio rows: Customer, Business owner, Rider; choosing one switches the active role and opens that role's home. |
| Change photo | Edit profile | Choose from gallery, Take a photo. |
| Add / Edit address | My addresses; Cart / Checkout "Add address" | Autofill GPS, Street Address, city (Kigali), Save Changes; required-street validation; GPS permission messages. |
| Contact topic | Contact us | Five subjects: General Inquiry / Order Support; Partner Bakery or Store Inquiry; Payment or Refund Inquiry; Pickup & Delivery Question; Product Feedback & Suggestions. |
| Date range | Orders history chip | Any time, Last 7 days, Last 30 days, Last 3 months. |
| Sort (search / category) | Search results; Category list | Ending soonest, Nearest, Lowest price, Highest price, Top rated. |
| Store Controls (store hours) | Vendor dashboard; Shop profile -> Opening hours | Seven day rows (Monday to Sunday) each with Closed switch and opening / closing time chips (time picker); validation "Set both times." and "Closing time must be after opening time."; Save hours. Drives "Store Open / Closed". |
| Filter orders (vendor) | Vendor orders | All orders, Pickup only, Delivery only. |
| Sort listings (vendor) | Vendor listings | Newest first, Closing soonest, Lowest stock. |
| Category picker (vendor) | New / edit listing | Eight categories (see reference). |
| Pickup window (vendor) | Edit listing -> Pickup window; Relist | From time, To time pickers. |
| Request a payout | Vendor Payouts; Rider Earnings | Amount (RWF), "Request everything available", Paid to (the saved destination), Request payout; minimum / interval / hold rules enforced by the server. |
| Payout method | Vendor Payouts -> Add / Change method | Mobile Money (MTN MoMo or Airtel Money number and registered name) or Bank (bank name, account holder, account number, SWIFT optional); changes need a 6-digit code emailed to the owner ("Send me a code", "Send the code again", "Save payout method"). |

### 4.2 Dialogs

| Dialog | Where it opens | Wording and buttons |
|---|---|---|
| Clear cart? | Cart | Remove all items from your cart? Keep items / Clear. |
| Log out? | Profile, vendor More, rider Profile | "You can log back in any time." (rider: "You will stop receiving delivery requests until you log back in.") Stay signed in / Log out. |
| Delete your account? | Account settings -> Delete account | Lists exactly what the server does: profile, favourites, cart, notifications deleted; impact totals and badges go; past orders and payment records stay with the shops and payment provider; a shop stops showing and any owed balance must be requested as a payout first; refused while an order is in progress. Delete my account / Keep my account. |
| Remove this address? | My addresses | Cancel / Delete. |
| Delete this listing? | Edit listing | Keep listing / Delete. |
| Add a business to your account? | Sell Surplus (signed-in customer) | You keep your customer account and can switch roles. Not now / Continue. |
| Preview certificate | Verify documents | Shows the uploaded document. |
| Decline this order? / Cancel this order? | Vendor order details | Reason field (shown to the customer); "The customer is told and any payment is refunded. This cannot be undone." Keep order / Decline or Cancel order. |
| Send this order out? | Vendor order details (delivery) | Books the courier rider; after this the order can no longer be cancelled. Not yet / Send out. |
| Mark as delivered? | Vendor order details (only when no courier is booked) | "Only do this once the customer has received the food." Not yet / Delivered. |
| Everything packed? | Vendor order -> Mark ready | "<N> not ticked off yet. Mark ready anyway?" Keep packing / Mark ready. |
| Check everything first? | Rider -> Start delivery | "<N> not checked yet. Start the delivery anyway?" Keep checking / Start delivery. |

### 4.3 Messages that appear briefly (snackbars)

- Cart: "View cart" action after adding; favourites: "Could not update favourites. Try again."
- Order details: "Code copied to clipboard!", "Order cancelled. Your payment will be refunded."
- Review: "Thank you for your review!"; Profile: "Profile updated.", "Photo updated."
- Vendor: "Order accepted", "Marked as preparing", "Marked as ready for pickup", "Order declined", "Order cancelled", "Sent out: a courier rider has been booked", "Order completed"; listings: "Changes saved", "Listing published", "Listing is live again", "Listing deleted", "Saved as a draft"; "Shop profile saved", "Payout requested...", "Payout details updated"
- Rider: "Payout requested. We will let you know when it is paid."
- Map: "Turn on location to see where you are."; location messages on addresses and sign-up

## Part 5. End-to-end flows

#### F1  First launch of a new person

1. Open the app -> Splash (login check, onboarding flag).
2. Onboarding: slide 1 Good Food, Not Waste -> slide 2 Pickup or Delivery -> slide 3 Pay with Mobile Money (or Skip) -> Get started.
3. Welcome: Create account, Log in or Continue as guest.
4. Guest -> Home. First Home visit asks the location question (Find surplus food near you); Allow location opens the phone prompt, "Enter address manually" opens the typed-address screen.

#### F2  Guest browsing and the login wall

1. A guest can open Home, Search, Browse (list and map), Category lists, product pages, shop pages, Help, Contact, Privacy, Terms and Sell Surplus.
2. Add to cart, favourite, Notify me -> the guest prompt sheet (Log in / Create account).
3. Opening Cart, Orders, Impact, Profile, Notifications or Favourites signed out -> login (or a screen with "Log in to see ..." and a Log in button).
4. After login the person lands on the home of their active role.

#### F3  Customer sign-up with email

1. Welcome -> Create account -> Choose role: Customer.
2. Create your account (name, email, password, terms) -> the account is created and signed in at once.
3. Verify your email (link sent): "I have verified my email" / Resend link / Skip for now.
4. Email verified -> Continue -> Home.

#### F4  Sign in with Google, Apple or biometrics

1. Login or sign-up screen -> Continue with Google (Android and iOS) or Sign in with Apple (iOS only) -> the ID token goes to the server -> home.
2. Biometrics: turn on in Account settings; then Log in with biometrics uses the saved login after a fingerprint / face check.

#### F5  Forgot password

1. Login -> Forgot password? -> enter email -> Send code.
2. Enter the 6-digit code (Resend code after the countdown, Change email) -> Verify code.
3. Create a new password (strength meter and four rules) -> Update password -> success -> Back to log in.

#### F6  Find food and add it to the cart

1. Home: category chips, Ending soon, Near you; or Search; or Browse (tiles / map); optionally Filters.
2. Open a deal -> check price, pickup window, allergens -> set quantity -> Add to cart.
3. "Added to your cart!" sheet -> View cart or Keep browsing.

#### F7  Pickup order paid with Mobile Money (main path)

1. Cart (Pickup) -> Checkout.
2. Payment: choose MTN Mobile Money or Airtel Money -> Place order.
3. Number sheet: enter the MoMo number -> the order is placed now and the prompt is sent.
4. Check your phone: approve on the phone within two minutes.
5. Order confirmation: pickup code and QR, pickup window, address. Push notifications follow as the shop confirms, prepares and marks it ready.
6. Collect: show the QR / code; the shop scans or types it (flow F12).

#### F8  Delivery order (courier)

1. Cart: switch to Delivery -> choose / add an address that has a map location -> optional courier note.
2. Checkout: phone the rider can call; the courier prices the exact address (can take up to a minute) -> pay.
3. Confirmation shows the estimated delivery time. The shop sends the order out (a courier rider is booked); the order shows "Track live courier".
4. Track order: map, stepper, reference, Call delivery help. ChopNow marks it delivered; then Rate this order.

#### F9  Payment problems

1. Declined by the provider: "No amount was charged" -> Try again (same order), Choose another method, or Contact support.
2. Timed out: the order stays saved and updates by itself if the person approved late.
3. Cancelled by the person: returns to checkout; nothing is charged.
4. An unpaid mobile-money order shows "Complete payment" on the Orders list and the order details; it reuses the same order.

#### F10  Pay in person

1. Checkout: Pay in person (Cash on Pickup / Cash on Delivery) -> Place order -> confirmation says "Please pay ... when you collect".
2. The shop accepts the order directly (it starts as "Placed / Waiting for shop").

#### F11  Cancel an order

1. Order details -> Cancel order -> sheet with optional reason.
2. Paid mobile-money order: refund wording; order shows REFUND ON ITS WAY then REFUNDED.
3. Not possible once a courier rider has been booked or the order is completed.

#### F12  Collecting a pickup order (both sides)

1. Customer: Order details / confirmation / notification "View code" shows the 6-character code and QR.
2. Vendor: Dashboard "Scan code" or Order -> Verify pickup: scan the QR (exactly 6 letters or digits) or type the code -> Confirm pickup.
3. Vendor sees Pickup confirmed (handover time, items, payment mode, impact). The customer's order becomes Completed and Rate order appears; impact is counted.

#### F13  Review an order

1. Completed order -> Rate this order (or a notification "Review") -> stars, highlight chips, comment -> Submit review.
2. The shop sees it under Customer reviews and can reply once (editable).

#### F14  Report a problem

1. Order -> Help -> Report a problem -> choose reason -> describe -> add up to three photos -> Submit report -> Report received (ticket reference).
2. Support replies by email.

#### F15  Reorder

1. Orders -> Past -> Reorder -> each listing is re-read, quantities capped at current stock, unavailable items are left out and named -> cart (or the shop if nothing is left).

#### F16  Notify me when available

1. Sold-out product page -> Notify me when this is available again (login needed) -> a notification arrives when the shop restocks or a cancelled order puts items back.

#### F17  Impact and badges

1. Impact tab -> totals -> Impact over time (Week / Month) -> Badges -> badge sheet -> Share my impact; How we calculate impact explains the numbers.

#### F18  Account housekeeping

1. Edit profile (name, phone, photo); My addresses (add / edit / delete, GPS autofill); Settings (biometrics, notification switches).
2. Change password: current + new password -> emailed code -> done; every device is signed out; login shows the notice.
3. Delete account: Settings -> Danger zone -> Delete account -> dialog -> the person is signed out and the router sends them to Login (refused with the reason the server gives while an order is in progress or a shop is owed money).
4. Log out: Profile -> Log out -> confirm -> signed out (push token removed, biometric sign-in switched off, live connection closed) and the router sends the person to Login.

#### F19  Becoming a vendor

1. New vendor: Welcome -> Create account -> Vendor -> step 1 business -> step 2 location + login -> Verify email.
2. Existing customer: Profile -> Sell Surplus on ChopNow -> Register your business -> confirm dialog -> role added -> Add your shop.
3. Then Verify: details -> document upload -> review and submit -> Pending review.
4. Outcome: Approved ("You are approved", then dashboard) or Not approved (reviewer message -> Update my details -> resubmit).

#### F20  Vendor daily operation

1. Start: Dashboard; set store hours (Store Controls).
2. Post surplus: Listings -> New listing step 1 (live photo, name, category, prices, stock) -> step 2 (pickup window, allergens, dietary tags, preview) -> Publish (or Save as draft) -> Listing published.
3. Orders arrive live (push + in-app): Pending -> Accept (or Decline with a reason) -> Preparing -> Mark ready (pickup) or Send out (delivery) -> pickup verified / ChopNow confirms delivery.
4. Money: Payouts -> set payout method (emailed code) -> Request payout -> Disbursement History -> Download statement.
5. Feedback: Customer reviews (reply), Analytics (Week / Month / Year).
6. Housekeeping: edit / pause / mark sold out / relist / delete listings; Shop profile; Switch to customer view.

#### F21  Rider journey

1. Sign up as Rider (or Profile -> Become a rider) -> vehicle -> identity (NIDA, plate) -> two photos -> Submit -> Pending review -> Approved / Not approved (update and resubmit).
2. Rider home: slide to go online -> requests appear (refresh every 15 s) -> New delivery request (45 s) -> Accept (or Decline).
3. Delivery: navigate to pickup -> arrived -> confirm items -> picked up and start -> navigate to customer -> arrived -> optional proof photo -> complete -> Delivery complete.
4. Earnings: today / week / daily bars -> Request payout; Deliveries lists history; Profile -> Switch to customer view / Log out.

#### F22  Switching roles

1. A person with more than one role sees Switch role on Profile; vendors and riders see "Switch to customer view" on their More / Profile screens.
2. The active role decides the bottom bar and what /business and /rider addresses allow.

#### F23  System interruptions

1. Phone offline -> Offline overlay until the connection returns.
2. Server maintenance -> Maintenance overlay (Check again).
3. Old app version -> Update required overlay.
4. Login rejected by the server while in use -> Session ended -> Log in.
5. Unknown address -> Page not found; fatal error -> Something went wrong.
6. A slow first request to a sleeping server is retried once before an error is shown.

#### F24  Notifications and push

1. After login, once, the "Stay in the loop" screen asks for push permission (Android; never on iOS for now).
2. A push while the app is open shows an in-app banner; tapping any push opens the linked screen (order, listing, review).
3. The bell on every header opens the inbox; tapping a card opens the detail and marks it read.

## Part 6. Reference tables

### 6.1 Order status: what each side sees and can do

| Server status | Customer sees | Customer can | Shop sees / does |
|---|---|---|---|
| pending_payment (mobile money) | Awaiting payment | Complete payment, Cancel | Hidden from the queue until paid |
| pending / paid (and cash orders "pending_payment") | Paid, waiting for the shop (cash: Placed, "Waiting for shop") | Cancel | Pending tab: Accept or Decline |
| confirmed | Confirmed - the shop has confirmed your order | Cancel (until a courier is booked) | Start preparing (pickup) or Start preparing / Send out (delivery); Cancel |
| preparing | Preparing | Track (delivery) | Mark ready (pickup) or Send out (delivery); Cancel |
| ready_for_pickup | Ready for pickup - bagged and waiting; delivery: ready to go out | Show pickup code and QR | Verify pickup (pickup) or Send out (delivery); Cancel |
| out_for_delivery | Out for delivery - your order is on its way | Track live courier, Call delivery help | Courier booked: nothing to press, ChopNow marks delivered; no courier: Mark delivered |
| completed | Completed - Picked up / Delivered, Enjoy! | Rate order, Reorder, Receipt, Report a problem | History tab |
| cancelled | Cancelled (with refund line: Refund on its way / Refunded) | Reorder, Receipt | History tab (with who cancelled and the reason) |

### 6.2 Vendor order buttons by state

| Order state | Pickup order buttons | Delivery order buttons |
|---|---|---|
| New (pending / paid / cash) | Accept, Decline | Accept, Decline |
| confirmed | Start preparing, Cancel | Start preparing, Send out, Cancel |
| preparing | Mark ready, Cancel | Send out, Cancel |
| ready_for_pickup | Verify pickup, Cancel | Send out, Cancel |
| out_for_delivery | none | Courier booked: none (ChopNow confirms). No courier: Mark delivered |
| completed / cancelled | none (History) | none (History) |

### 6.3 Notification types

| Notification type | Tab | Action button | Opens |
|---|---|---|---|
| order_ready | Orders | View code | Order details (pickup pass) |
| order_confirmed, order_out_for_delivery, delivery_assigned, order_cancelled, order_status_changed, order_reminder, new_order | Orders | View order | Order details |
| payment_success, refund_completed, refund_failed | Payments | Receipt | Order details |
| order_completed | Orders | Review | Rate your order |
| new_listing_nearby, favorite_business_new_listing, listing_back_in_stock | Other ("Deal alert") | View deal | Product page |
| new_review, review_response | Other ("Review") | none | (detail only) |
| anything else | Other ("Update") | none | (detail only) |

### 6.4 Option lists used across the app

| List | Values |
|---|---|
| Listing categories (shops) | Bakery & Breads, Prepared Meals, Fruits & Vegetables, Dairy Products, Meat & Fish, Grains & Pantry, Drinks, Other surplus |
| Customer category chips / Browse tiles | Organic Veggies, Fresh Fruits (both = fruit-veg), Drinks, Instant Food (meals), Dairy Products, Bakery & Breads, Grains & Cereals |
| Units for stock | items, loaves, boxes, packs, portions, kg, litres |
| Dietary tags | Vegetarian, Vegan, Halal, Gluten-free (vegan counts as vegetarian in the filter) |
| Quick allergens | Dairy, Eggs, Nuts, Soy, Gluten (plus custom) |
| Customer sort | Ending soonest, Nearest, Lowest price, Highest price, Top rated |
| Vendor listing sort | Newest first, Closing soonest, Lowest stock |
| Vendor listing tabs | All, Draft, Active, Sold out, Expired, Paused |
| Vendor order tabs | Pending, Preparing, Ready, History |
| Orders (customer) tabs and filters | Active, Past; status: All statuses, Completed, Cancelled; date: Any time, Last 7 days, Last 30 days, Last 3 months |
| Notification filters | All, Unread, Orders, Payments |
| Business types | Supermarket, Bakery, Restaurant, Farmer (sign-up); the shop can also be a Cafe |
| Rider vehicles | Bicycle, Motorcycle, Car (plate required for motorcycle and car) |
| Customer cancel reasons | Cannot make it to pickup window, Long preparation time, Other reason |
| Report reasons | Food was not as described, Order not received, Wrong item, Payment issue, Other |
| Review highlights | Fresh & Delicious, Fast Delivery (delivery orders only), Great Packaging, Great Value |
| Payment methods | MTN Mobile Money, Airtel Money, Pay in person (cash on pickup / on delivery) |
| Payout methods | MTN MoMo, Airtel Money, Bank account |
| Contact topics | General Inquiry / Order Support, Partner Bakery or Store Inquiry, Payment or Refund Inquiry, Pickup & Delivery Question, Product Feedback & Suggestions |
| Analytics ranges | Vendor: Week, Month, Year. Customer impact over time: Week, Month |

### 6.5 Phone permissions

| Permission | Used by | When asked | If refused |
|---|---|---|---|
| Location | Home distances, Browse map, delivery address GPS, shop location, rider tracking | First Home visit via the primer; again when a GPS button is tapped | Home shows "Location is off"; a typed address works everywhere |
| Camera | Listing photos (camera only), pickup QR scanner, rider documents and proof photo, dispute / profile photos | At the moment of use | Screen explains and points to phone settings; scanner offers manual code |
| Photo library | Profile photo, dispute photos, QR from gallery, documents | At the moment of use | Message asks to allow photo access |
| Notifications (Android 13+) | Push alerts | Once, from the "Stay in the loop" screen | In-app inbox still works |
| Biometrics | Quick sign-in | When switched on in Account settings | Password login still works |
| Phone / SMS / Email / Maps apps | Call shop, Call delivery help, Call recipient, Send SMS, Email support, Get Directions | When a button is tapped | Nothing opens if the phone has no such app |

### 6.6 How fresh the data is (live updates and polling)

- Vendor orders: live through the socket (new_order, order_status_updated, joins the shop room) plus a 45-second poll.
- Customer orders and tracking: live order updates through the socket; the delivery map takes a rider point only when one is sent.
- Rider lists: polled every 15 seconds while online; the rider's position is posted at most every 15 seconds while a delivery is open.
- Payment waiting: live order feed plus polling for two minutes.
- Notification inbox: loaded on open; the list asks for up to 100; push banners appear in-app while open.
- Reads that time out are retried once (server wake-up); writes are never repeated.

## Part 7. Not built, and still to verify

### Not built because the server or the courier has no basis

- Customer: delivery verification code; a courier rider's name, number and live point for courier deliveries (shown only when the delivery record has them).
- Rider: 4-digit customer confirmation code, turn-by-turn guidance (the page shows straight-line distance and opens the phone's map), pickup photo, Active hours, rider rating.
- Vendor: a pause-orders switch (a closed shop can still receive orders), "Repeat daily" listings, editing the shop address or map point (goes through support), a starting quantity ("N left of M" shows "N left").
- Profile: Country & City, Preferred Neighbourhood, MoMo Verified; FAQ "Was this helpful?" thumbs; Contact "Priority".
- Impact: a per-year view for customers (Week and Month only).

### Waiting on accounts or devices

- iOS push notifications and Sign in with Apple on real devices need a paid Apple Developer account; Apple token revocation on account deletion needs the Sign-in-with-Apple key.
- The App Store numeric id for "Update now" on iOS.
- Android Google Sign-In needs the debug, release and Play-signing SHA fingerprints registered in Firebase.
- Everything here has been tested with fakes and in widget tests; a pass on real phones is still to be done.
