# ChopNow mobile redesign: project summary and placeholder list

Written 22 Nov 2026. Covers the Google Stitch project "ChopNow Food Rescue App".

- Project: https://stitch.google.com/projects/13304988635768664457
- Design system in Stitch: "ChopNow Kigali" (Poppins; forest green #123F30, sunny yellow #FFC531, orange #E8552F, cream #FAF3E3). Its DESIGN.md carries two added sections: "ChopNow content and brand rules" and "Layout and quality rules".
- Scope: every customer, vendor and rider mobile screen, about 114 screens in 17 flows. The admin dashboard is web-only and is not included.

## 1. What is in the project

| Flow | Screens |
|---|---|
| 1. Onboarding (splash, 3 intro slides, welcome) | 5 |
| 2A. Account creation (role choice, customer, vendor steps 1 and 2, verify email, success) | 6 |
| 2B. Log in, error state, password reset (3 steps), success | 6 |
| 3A. Home, search, search results, filters, no results | 5 |
| 3B. Browse, category listing, map, vendor store, favourites, empty favourites, guest prompt | 7 |
| 4. Product details, sold out, added to cart, cart pickup, cart delivery, empty cart | 6 |
| 5. Payment method, mobile money number, waiting, success (pickup, delivery), failed, cash order | 7 |
| 6. Orders, order detail, tracking, past orders, delivered and rate, cancel, report a problem, report sent | 8 |
| 7. My Impact, impact over time, badges, badge detail, how we calculate impact | 5 |
| 8A. Notifications (list, detail, empty), profile and settings, edit profile, change password, delete account | 7 |
| 8B. Help and FAQ, contact us, message sent, privacy policy, terms of service, sell surplus | 6 |
| 9A. Vendor verification (3 steps, pending, rejected, approved) | 6 |
| 9B. Vendor dashboard, listings, new listing (2 steps), listing published, edit listing, empty listings | 7 |
| 9C. Vendor orders, order detail, preparing, verify pickup, pickup confirmed, payouts, reviews, analytics, more | 9 |
| 10A. Rider sign-up (intro, vehicle, identity, photos), pending, rejected | 6 |
| 10B. Rider home (offline, online), delivery request, navigate to pickup, confirm pickup, navigate to customer, complete delivery, delivery complete, earnings | 9 |
| 11. System states (offline, error, 404, maintenance, update, location request, location denied, notifications request, session expired) | 9 |

## 2. Rules the screens follow (so far as checked)

- Pages have a 20px left and right margin. Cards use white rounded surfaces with 16px padding. Body text is at least 14px.
- Main actions are yellow pill buttons with forest green text. Headings and navigation use forest green on cream.
- Categories are only the seven real ones: Organic Veggies, Fresh Fruits, Drinks, Instant Food, Dairy Products, Bakery & Breads, Grains & Cereals.
- Payments are only MTN Mobile Money, Airtel Money and Pay in person. Order totals are only Subtotal, Delivery fee (delivery only) and Total.
- The words "rescue bag", "rescue basket" and "grab bag" are not used. "Meals Rescued" and badge names stay.
- My Impact shows Meals, Food saved (kg), CO2e avoided (kg), Water saved (L) and the two badges Food Waste Warrior and Carbon Crusader.
- Rider registration follows the real app: vehicle (bicycle, motorcycle, car), National ID number, plate for motor vehicles, vehicle photo, ID photo. Vendor verification: business type (Farmer, Supermarket, Bakery, Restaurant), phone, location, category certificate upload.
- Listing photos are live-camera only. Allergens and dietary tags are kept; nutrition values were removed because the app has none.

## 3. Placeholder list: everything on the screens that is sample data, not real

### Names, people and businesses
- Customer names: Keza, Aline, Emmanuel, Grace, Eric N., Diane K., Jean-Paul K., Keza M.
- Vendors and venues: Brioche Artisan Bakery Kigali, Kacyiru Artisan Bakery, Meze Fresh Kigali, Baso Pâtissier, Simba Supermarket, Inzora Rooftop Cafe, Question Coffee, Java House, Kimihurura, Nyarutarama, Kacyiru and other Kigali areas used as addresses.
- Rider and courier names: Emmanuel (Courier), addresses such as KG 9 Ave and KG 566 St.

### Products, prices and orders
- All product names, descriptions, photos, prices, original prices and discount badges (for example Artisanal Sourdough Loaf 1,800 RWF, -60%).
- Stock counts ("4 left", "10 loaves"), pickup windows and "ends in" timers.
- Order numbers (#CN-8492, #CN-8493, #CN-8495, #CN-8501, #CN-8499), pickup codes (KGL482 and similar), the delivery code 8492, reference numbers (#RDR-2024-5192, #VND-2024-8841, ticket numbers).
- Cart and payment amounts (4,000, 1,200, 5,200 RWF), refunds and the 5,200 RWF payment screens.

### Impact, analytics and earnings numbers
- My Impact: 24 meals, 18.4 kg food, 46.0 kg CO2e, 1,840 L water, badge progress, the monthly chart, per-order impact lines.
- How we calculate impact: the factors-by-category table values (typical weight, CO2e per kg, water per kg) are illustrative. Use the live table from the app.
- Vendor: 48,600 RWF today's sales, 8/12/6 order counts, 342 meals rescued, 256.5 kg, 641 kg, payouts list (54,200, 61,500, 14,200, 45,000 RWF), reviews (4.8 average, 86 reviews, star distribution, review texts), analytics (248,500 RWF, 114 orders, 162 meals, W1 to W4 bars 38k, 62k, 91k, 57k).
- Rider: 12,400 RWF today, 3 deliveries, 2,200 RWF per delivery, weekly 48,600 RWF, daily bars, distances and ETAs, completed deliveries and payout history.

### Contact details and personal data
- Phone numbers in forms and screens: +250 788 123 456, 788 345 678, 788 450 120, +250 788 112 233 (customer number shown to riders), +250 788 456 789.
- National ID number, email addresses such as aline.mugisha@gmail.com, uploaded file names (national_id_front.jpg, trading_license_2024.pdf).
- Dates: mostly October 2024, plus relative times ("10 mins ago").
- **Support contact:** the support line +250 781 727 394 comes from the courier help line fallback in `Frontend/src/Pages/MyOrders.jsx`. The email support@chopnow.com comes from the placeholder-email list in `MaintenanceMode.jsx`. Both need confirming before launch.

### Text that needs real content
- Terms of Service and Privacy Policy: only the section headings and the "Last updated: February 13, 2026" date come from the app. Paragraph text is placeholder.
- FAQ question and answer text, onboarding copy, Sell Surplus page text, notification wording, rider and vendor review messages ("Please upload a clearer photo of your National ID").
- Review times: "We will notify you in the app once reviewed" replaced earlier invented time promises. Replace with the real process.

### Images and graphics
- Product, vendor and onboarding photographs are generated by Stitch, not real photos. Maps are generic Kigali imagery. QR codes are decorative and not scannable.
- The ChopNow logo and app icon were supplied as images, and Stitch redraws them from those images. Compare against the original files before using any export.

## 4. Known gaps and things to verify

- **Closing check not done on every screen.** The last full close-reads covered: onboarding, sign-up and verification, Home, Search, Browse, product and cart, payment, order tracking and lists, impact, notifications and profile, help and legal, vendor flows, rider flows, login and reset, and system states. A few screens were only re-checked at smaller zoom after the last small edits: the Past orders list, Rider Earnings, Order Details.
- **Possible stray mark:** the pen tool was active once when a canvas click was made. No mark was seen, but check the canvas.
- **Icon fonts:** icons can show as raw text names for about 15 seconds while Stitch loads the font. This is a preview effect.
- **Invented small phrases can remain** in places that were not closely read, for example FAQ answers and a few chips. Treat any sentence making a factual or numeric claim as unverified until checked against the app.
- **Order Details** and the delivery screens carry some dense text. Review them in a real device-size preview.

## 5. Working notes and files

- Every prompt sent to Stitch is saved in the session scratchpad folder `prompts` (p01 to p41 area), so any flow can be re-run: `C:\Users\ifegw\AppData\Local\Temp\claude\617e78adf5a35450\756166f8-00c6-4f24-88c6-e658780eef96\scratchpad\prompts`. That folder can be cleared by routine cleanup, so copy it somewhere permanent if you want to keep it.
- Logo PNGs for upload were rendered from `Frontend/public/icon-512.png` and `Frontend/src/assets/wordmarkwithlogomark.svg`: `chopnow-app-icon.png`, `chopnow-logo-on-green.png`, `chopnow-logo-on-cream.png` (same scratchpad folder, one level up).
- Stitch tips learned: pasted text works better than typed text; an email address in a prompt becomes a link chip (remove it before sending); a selected screen becomes context for the next prompt, so click empty canvas first; content-removal prompts can strip margins, so re-check spacing after them.
- Stray folder `C:\c\Users\ifegw\AppData\Local\Temp\claude\...` was created by a wrong logo render path. It holds only temporary files and can be deleted.

## 6. Outside this project

The website "Become a vendor" form has a temporary fallback (commit `cb83223`): it posts to `/api/contact/vendor-interest` and, on a 404, to `/api/contact`. It is not live because Vercel and Render are not reconnected to the now-private GitHub repo. Reconnect or redeploy both, then remove the fallback once the backend serves `/api/contact/vendor-interest`.
