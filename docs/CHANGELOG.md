# Changelog

Dated log of drastic/significant changes — bug fixes touching core flows (checkout, cart, payments, auth, seller system), multi-file fixes, and new features. Newest first. See `CLAUDE.md`'s "Change Documentation & System Notes" section for when an entry here is required, and `docs/systems/` for full prose write-ups of whole systems.

---

## 2026-12-03 — Rider app: offers hidden on reopen, action button covering the last card

Found while recording screenshots of /rider with a local mock of `get_driver_board` / `get_rider_home` and the Netlify functions; nothing was written to the live database.

**Bug 1: offers hidden on reopen.**
- **Symptom:** a rider who reopened /rider while already online saw "You're offline. Switch on above…" under Delivery offers. The pill said Online and the badge showed 1, but the offers stayed hidden until the board changed.
- **Root cause:** `resumeOnline()` drew the board before it set `online = true`. The 8 s refresh only redraws when the board data changes.
- **Fix:** `resumeOnline()` now calls `renderBoard()` again right after setting `online`.

**Bug 2: action button covering the last card.**
- **Symptom:** on a trip, the fixed action button ("I'm at the store", "Confirm delivery"…) sat over the end of the page. That end held the "No thanks / Add to trip" buttons of an add-to-trip offer, which never scrolled clear.
- **Root cause:** `.wrap` only reserved room for the tab bar.
- **Fix:** while the action bar is showing, `.wrap` gets 190px of bottom padding (`body:has(.actionbar:not(.hidden))`).

**Files:**
- rider.html

---

## 2026-12-03 — Plata Special: R100 → R109

**Why:** at R100 (store price R100, so R0 mark-up), the one paid Special order (today, R134.97 incl. R34.97 delivery) left Umzila at about −R3.77: PayFast fee −R7.27 and rider pay −R31.47 (90 % of delivery, external riders counted as a cost). In ~8 days it sold 1 unit, with nothing else in the basket, so it wasn't working as a loss-leader.

**Change (data only):**
- `products.sale_price` 100 → 109 for "Plata Special: Weekday Lunch Deal" (Isiqalo). The price is still R250 crossed out.
- The store price stays R100, so Umzila now keeps R9 per Special (about +R5 per Special-only card order after fees and rider pay).
- Admins can change it in Admin → Manage Products.

**Not changed (founder's call):** the Isiqalo hero banner `hero-isiqalo-kitchen-v3.webp` still has "R100" printed in the image. No scheduled or draft campaigns mention R100.

---

## 2026-11-28 (late night) — Payout fees only when recorded; real PayFast timing

- **What went wrong:** the previous entry invented a "payout every 7 days" schedule and estimated 4 × R10 payout fees for November. Umzila can't see PayFast payouts, because PayFast notifies payments, not payouts. The founder also requests each payout by hand.
- **Fix:** `docs/plans/sql/42_payout_recorded_only.sql`.
  - `fin_summary` no longer estimates payout fees. Only recorded "PayFast payout fee" expenses count. Finances → Cash → "Record a payout" opens the expense form pre-filled with R10.
  - `totals.cash.payouts_recorded` is new.
  - `finance.payfast_payout_every_days` is removed. `payfast_hold_days` is 3 and `payfast_bank_days` is 2 (business days after the payout request).
  - `fin_cash_position` uses those: money still held = PayFast net of the last hold days. The reserve covers hold + bank days (5).
- November profit is back to R561.95. The reserve at 40 orders a day is ≈ R21.3k with riders paid instantly, or R16.8k with riders paid weekly.

**Files:** `finances-admin.js`, migration 42, `docs/systems/finances.md`, `CLAUDE.md`.

## 2026-11-28 (night) — Finances: founder pay, PayFast payout fees, cash reserve, tabbed redesign (payout parts corrected above)

- **Asked:** show profit with founder rider pay, then the actual profit without it. Count PayFast's flat R10 fee per bank payout. Show the money actually moved and the 5-day worst case until it reaches the bank. Move product prices out of the way. Fix scrolling that pushed the whole admin page up. Make the page clean.
- **Server** (`docs/plans/sql/41_finance_cash_founder.sql`):
  - New figures in `fin_summary` totals:
    - `founder_pay`: rider pay of `drivers.founder_rider` deliveries on orders paid from `rider_split_from`.
    - `payout_fees`: an estimate of `ceil(days / payfast_payout_every_days) × payfast_payout_fee`. It is replaced by typed "PayFast payout fee" expenses when there are any.
    - `net_profit` now has the payout fees taken off.
    - `net_after_founder`.
    - `cash`: PayFast in → fees → payout fees → to bank, plus cash in hand and what was paid to stores and riders.
  - New `fin_cash_position(p_orders_per_day)`: money still in PayFast (worst case), pace over the last 14 days, and the reserve needed with riders paid instantly or weekly.
  - New settings `payfast_payout_fee` (10), `payfast_payout_every_days` (7) and `payfast_bank_days` (5).
- **Page** (`finances-admin.js`):
  - Tabs: Overview (three headline numbers + P&L), Cash, Orders, Stores & payments, Expenses, Store prices (with our own stock costs), Settings (payout timing fields).
  - Restyled in the checkout's palette.
- **Scroll bug:** a filter click called `scrollIntoView`, and the search box re-focused with scrolling. Both also scroll admin.html's locked `.app` and `<body>` (`overflow:hidden`), which pushed the whole site up. Now the page only scrolls `<main>` (`toTop`), focuses with `preventScroll`, and resets any stray scroll of the layout (`lockLayout`).
- November: gross profit R561.95 → profit R521.95 (4 estimated payouts × R10).

## 2026-11-28 (evening) — Staff deliver as riders; founder pay stays in profit

- **Reported:** the founder wants staff paid per delivery like any rider, so they can see what each trip earns. An admin marks it paid. Because both are co-founders, their pay stays Umzila's money in Finances.
- **Changed:** the auto-"paid" trigger and `admin_rider_set_staff_paid` are removed. `drivers.staff_paid` is renamed `founder_rider` (admin → Riders → "Founder"), and `admin_rider_set_founder` is new.
  - `fin__rider_pay_is_cost()` excludes founder riders' pay from cost, even with "External riders" on. `fin__order_lines` uses it.
  - `rider_pay_for_delivery()` now pays the 90% + R7 split for every order paid from `finance.rider_split_from` (now). This no longer depends only on "External riders" periods. `fin_settings_save` keeps that date.
  - Past orders are unchanged: November net is still R561.95. The earlier staff payouts stay marked paid.
- See `docs/systems/rider-panel.md` → "Staff and founder riders".

**Files:** `docs/plans/sql/40_founder_riders.sql` (applied), `riders-admin.js`, `finances-admin.js`.

## 2026-11-28 (late) — Staff riders always show as paid; drivers RLS hole closed (superseded by the entry above)

- **Staff riders** (`drivers.staff_paid`, admin → Riders → "Staff (paid by salary)"): the `driver_payouts_staff_paid` BEFORE INSERT trigger marks every payout of a staff rider `paid` (reference "Staff rider — paid by salary") as the trip finishes, so /rider shows "Paid" and admin shows nothing owed. Switching it on also settles anything still owed (`admin_rider_set_staff_paid`). ntandob38 (R232.10, 5 trips) and Siphamandla (R560.29, 14 trips) are set to staff and fully marked paid.
- **Security:** the RLS policies `drivers_insert_own` / `drivers_update_own` let any signed-in account create its own rider row (default `eligible`) or change its own `eligibility_status`, which got round /rider approval. Both are dropped (no page writes drivers directly), and the column default is now `pending`. `driver-heartbeat.js` sets `eligible` explicitly when it self-registers staff.

**Files:** `docs/plans/sql/39_staff_riders_paid.sql` (applied), `riders-admin.js`, `netlify/functions/driver-heartbeat.js`.

---

## 2026-11-28 (night) — New rider pay split (external riders)

**Founder rule:** an external rider gets **90 % of the delivery fee the customer paid**, plus **R7 of a priority fee**. Umzila keeps 10 % of delivery, the food mark-up, R8 of priority and the house drinks margin. On free delivery the rider still gets 90 % of the normal fee, and Umzila pays it. Staff riders (External riders off) keep the old band (R34 + R0.40/km after 3 km, +R3 per extra store, max R45, R39 unknown).

**One rule everywhere:** `rider_pay_for_delivery(delivery)` (`docs/plans/sql/38_rider_pay_split.sql`) decides by the order's paid time (`fin__rider_cost_at`). It is used by:
- `compute_driver_payout_on_route_completion` (what is owed);
- `lib/payout-formula.js payoutForDelivery` (the amount on every offer, via `lib/dispatch.js` and `lib/batch-dispatch.js`);
- `fin__order_lines` (the Finances estimate while a trip is open).

/rider and admin → Riders read those amounts. Finished trips keep what they were paid. The 90 % and R7 are editable in admin → Finances → Assumptions (`finance.rider_delivery_share_percent` / `rider_priority_share`).

**Verified (rolled back):** R34 → R30.60; R34 + R15 priority → R37.60; R38.86 → R34.97; free delivery (band R37.36) → R33.62. With the switch off, every order keeps the band.

**Files:** `docs/plans/sql/38_rider_pay_split.sql` (applied), `netlify/functions/lib/payout-formula.js`, `lib/dispatch.js`, `lib/batch-dispatch.js`, `finances-admin.js`.

---

## 2026-11-28 (evening) — 12 % default mark-up, free delivery switched off, /rider trimmed

- Finances default mark-up (products without a store price) 9 % → **12 %** (site_settings finance.default_markup_percent; finances-admin.js fallback). November had no estimated store lines, so its figures are unchanged.
- Free delivery: the order-amount threshold was already off. The one product with free delivery (Lumina "Kellog's Noodles 5 pack") is switched off. Rule from the founder: only an admin may give one specific customer free delivery (not built yet).
- /rider: removed the pay-rule card, the tips card and the long help texts. Riders see amounts only.

---

## 2026-11-28 — Rider app at /rider, admin → Riders, "External riders" by period

**Asked for:** a /rider page with everything a rider needs (accept and deliver orders, exact pay rates, earnings, payouts, analytics) without exposing admin data; admin should see exactly what each rider is owed; and an "external riders" switch that takes rider pay off profit only for orders in the period it was on, never re-writing earlier orders.

**Root causes found on the way:** (1) riders could only work from logistics.html, which needs a staff role that also opens every order and customer; (2) `driver-heartbeat.js` made ANY signed-in account an eligible rider on its first heartbeat, which with a public page would have exposed customer details; (3) `count_rider_pay_as_cost` was one global switch, so flipping it changed the profit of every past order.

**What changed:**
- **`rider.html` (/rider):** sign in or create an account, apply, wait for approval, then a three-tab app.
  - Deliver: online switch, GPS status, screen wake-lock, offers with buzz and countdown, and the full trip flow.
  - Earnings: today/week/month/all, owed vs paid, average, km, 14-day chart, recent deliveries, payments, pay rates.
  - Account: vehicle, tips, help.
  - It reads only `get_driver_board()` and the new `get_rider_home()`.
- **Rider sign-up:** `rider_apply()` (pending) and `rider_set_vehicle()`. The heartbeat only self-registers staff, and only `eligible` riders can go online; `respond-to-driver-offer` refuses accepts from non-eligible riders.
- **admin → 🧑‍✈️ Riders (`riders-admin.js`):**
  - owed now, rider pay this month, applications waiting;
  - per rider: status, online, contact, vehicle, owed (trips), this month, paid so far, last paid;
  - Approve / Pause / Resume, Add by email, and "Mark R… paid" with a reference (`admin_riders`, `admin_rider_set_status`, `admin_rider_add`, `admin_rider_pay`; `driver_payouts.paid_reference/paid_by` added).
- **Finances → Assumptions → "External riders — take rider pay off profit":** the server keeps `rider_pay_cost_periods`, and each order's rider pay is a cost only if it was paid inside a period (`fin__rider_cost_at`). The P&L splits counted (external) and not counted (staff) rider pay for mixed ranges. November's net profit was unchanged after the change (R561.95).
- `rider`/`riders` added to `seller_slug_reserved()`; `netlify.toml` maps /rider → rider.html.
- **Black Friday basket campaign sent** 28 Nov 11:20 SAST to 12 people (audience "baskets").

**Files:** `rider.html` (new), `riders-admin.js` (new), `admin.html`, `finances-admin.js`, `netlify/functions/driver-heartbeat.js`, `respond-to-driver-offer.js`, `netlify.toml`, `docs/plans/sql/37_rider_panel.sql` (applied). System doc: [docs/systems/rider-panel.md](systems/rider-panel.md).

---

## 2026-11-28 (later) — Plain customer wording, contact details never lost from Baskets

**Reported:** the delivery emails said too much and used our own words; customers don't know what a "run", "round", "drop" or "cut-off" is. And people showed up under Baskets with contact details, then disappeared.

**Root cause (Baskets):** the Baskets list read only `carts` rows. A guest row is deleted when the basket is emptied, when they sign in (clear_guest_cart) and by the nightly clean-up, and the name/email typed on it went with it. (The 5 people who had vanished over the last 30 days had all paid, which is correct, but the gap was real.) Checkout also only saved details when a box lost focus and only with a valid email.

**What changed:**
- Delivery emails (`lib/notify.js`) cut to one or two plain lines each: "Your order is being collected" / "Your order is on its way 🛵" (+ PIN; "has one delivery to make before yours" on a shared trip) / "You're next 🛵" / "Your order is a few minutes away" / "Your rider is outside 📍" / "Delivered — enjoy! ✓", with the order number in small print.
- Checkout delivery-time text: no "rounds" or "cut-off" ("Pick when your order should leave the store", "Order by 13:45 to get this time", priority = "Yours is delivered first"). The customer "running late" email no longer says "dispatch".
- **Basket leads** (`docs/plans/sql/36_basket_leads.sql`): `basket_leads__list(days)` = live baskets with details + browsers whose details are in `site_browsers` (permanent, written as typed) and that added to a basket (`user_events` add_to_cart), even after the basket was emptied; staff left out; gone once they pay (email or phone). logistics.html → Baskets → "Baskets with contact details" reads `ops_basket_leads()` (staff) and tags "Basket emptied" (shows what they had added) / "Unsubscribed"; `campaign_basket_recipients()` (campaign audience "baskets") now uses the same list (last 30 days, not unsubscribed).
- Checkout saves the guest's details as they type (1.2 s pause) and keeps a phone number even before the email is done.

**Files:** `netlify/functions/lib/notify.js`, `lib/timeslot-mail.js`, `checkout.html`, `logistics.html`, `docs/plans/sql/36_basket_leads.sql` (applied), `CLAUDE.md`.

---

## 2026-11-28 — Step-by-step delivery emails, 4★ "what would make it 5?", basket audience for campaigns

**Asked for:** customers should never be left guessing — an email when a rider has their order, when the rider is almost there, when the rider is outside, and when it's delivered; the rating page should ask 4-star raters what was missing (Nomvuzo rated 4★ with no comment); and a Black Friday email to everyone with an unfinished basket.

**What changed:**
- **Delivery emails** (`lib/notify.js`, still the one place they're built and sent, deduped per delivery+event in notification_log): **ASSIGNED** "<Rider> is collecting your order from <store>" (rider name from the accepted driver_offers row, since the trip isn't saved yet at that moment) → **PICKED_UP** "<Rider> has your order" + PIN (on a shared trip: "they have N other drops nearby first") → **IN_ROUTE** "You're next" only when it comes 5+ min after the collected email (a shared trip; otherwise it would repeat it) → **NEARBY** "a few minutes away" from the rider's GPS (new notification event, was logged as ARRIVING in yesterday's build; `near_drop_deliveries` now waits until the latest collected/you're-next email is 2+ min old and skips if NEARBY or ARRIVING already went) → **ARRIVING** "<Rider> is outside 📍" + PIN + vehicle + WhatsApp-us link (the "I've arrived" tap) → **DELIVERED** (mentions the rating email). Emails greet the customer by first name. `transitionDelivery(..., { silent: true })` skips the email; `staff-delivery-step.js` uses it for every in-between step, so a staff override only emails the step it lands on (yesterday a staff push fired the whole chain in 4 minutes).
- **Rating page** (`rate-delivery.js`): 4★ now asks "Thanks! What would have made it 5 stars?" with tap-to-add ideas (Faster delivery, Hotter food, Bigger portions, More updates on my order, Easier to find my place, Lower price) that fill the comment box.
- **Campaign audience "People with an unfinished basket"** (admin.html → Marketing → Platform Campaign → Send to; admins only — seller campaigns are always subscribers): `marketing_campaigns.audience = 'baskets'` → `lib/campaign-send.js` asks `campaign_basket_recipients()` (service role only): carts with items whose email is the guest email on the row, the account's confirmed email, or the email typed on that browser; minus staff/riders/store owners, unsubscribed, and anyone who paid since the basket was last touched (19 people on 28 Nov). Marketing stream + unsubscribe link as always.

**Files:** `netlify/functions/lib/notify.js`, `lib/delivery-state.js`, `staff-delivery-step.js`, `driver-heartbeat.js`, `rate-delivery.js`, `lib/campaign-send.js`, `submit-marketing-campaign.js`, `admin.html`, `docs/plans/sql/34_delivery_update_emails.sql`, `docs/plans/sql/35_campaign_basket_audience.sql` (both applied).

---

## 2026-11-27 — Lunch reminder email to morning visitors + "almost there" email from the rider's GPS

**Asked for (after reviewing Nomvuzo's order UMZILA-…6q578ozit):** (1) a 13:00 email to everyone who visited in the morning but didn't order, so they can still make the 14:00 run (she put Plata for 2 in her basket at 08:37, left, and only paid at 14:01 — 16 min after the 14:00 cut-off); (2) the "Your rider is almost there!" email reached her when the rider was already at her door (it was sent on the "I've arrived" tap).

**What changed:**
- **Lunch reminder** (admin.html → Marketing → ⏰ Lunch reminder; off until switched on). Settings = `site_settings` key `visitor_nudge` {enabled, send_at, window_from, window_to, days[1–7], subject, eyebrow, headline, body, cta_text, cta_path, image_url}. `send-scheduled-campaigns.js` (every 5 min) calls `lib/visitor-nudge.js runVisitorNudge`: at send_at (never more than 60 min late) it inserts one `marketing_campaigns` row with audience `morning_visitors:<SAST day>` — the partial unique index `marketing_campaigns_morning_visitors_once` makes that the once-a-day lock — then sends through `lib/campaign-send.js sendCampaign` with the new `opts.recipients` (marketing stream, unsubscribe link + headers, People link tag; unsubscribed people are always dropped). Recipients = `visitor_nudge_recipients()` (service role only) → `visitor_nudge__list()`: browsers whose first page view today (SAST) is inside the window, with an email typed on that browser (`site_browsers`) or a confirmed account; minus staff/riders/store owners/co-owners, unsubscribed subscribers, and anyone with a PAID order since midnight SAST (checked at send time). The admin card's "Who would get it today?" uses `admin_visitor_nudge_preview()` (people__assert_admin) and lists the last sends. Note: only visitors who left an email can be reached — most morning visitors are anonymous (0–1 people a day over 18–26 Nov).
- **"Almost there" email** now goes from the rider's live GPS: every rider heartbeat (`driver-heartbeat.js`, ~12 s on a drop leg) calls `near_drop_deliveries(driver, lat, lon)` → the drop the rider is heading to (stop 'active', delivery IN_ROUTE) within `site_settings` `delivery_emails`.almost_there_km (default 1.5 km; admin.html → Delivery Pricing → 🛵 "Almost there" email; 0 = door only), once the "on the way" email is 2+ min old, never twice → `notify(admin, id, 'ARRIVING', { near: true })` ("Your rider is a few minutes away 🛵 — head to the gate and have your PIN ready"). It is logged as ARRIVING in notification_log, so the "I've arrived" tap's normal ARRIVING notify is deduped; without GPS the door email goes as before. Delivery status flow is unchanged.
- Also found in the review: the other order on her trip (34 Umgudulu Rd) stuck at PARTIALLY_PICKED_UP in the rider app and was pushed through by staff override (16:29–16:34) — not changed here.

**Files:** `docs/plans/sql/32_visitor_nudge.sql`, `docs/plans/sql/33_almost_there_email.sql` (both applied), `netlify/functions/lib/visitor-nudge.js` (new), `netlify/functions/lib/campaign-send.js`, `netlify/functions/send-scheduled-campaigns.js`, `netlify/functions/lib/notify.js`, `netlify/functions/driver-heartbeat.js`, `admin.html`.

---

## 2026-11-27 — Black Friday: store-wide sale tool, "10% off" price look, site pop-up

**Asked for:** every Isiqalo item 10% off (specials untouched), a "10% off" tag on each item (old price black and struck through, new price red, a white "10% off" pill with a red border under it), and a modern pop-up on the home page announcing the sale.

**What changed:**
- **Store-wide sale** (admin.html → Marketing → 🏷️ Store-wide sale). This uses no new pricing path: `admin_store_sale_apply(seller, percent, label, skip[])` sets the products' own `sale = true, sale_price = price × (1 − %)`, which validate-cart, checkout, cart and every card already honour. It tags each changed product with `products.metadata.store_sale {percent, label, at}`. `admin_store_sale_end(seller)` reverts exactly the tagged products. Items on a special of their own (`sale` with a lower `sale_price` and no tag) are never touched and are reported back. Both functions are SECURITY DEFINER and admin-only (`fin__assert_admin`). SQL: `docs/plans/sql/31_store_sale.sql` (migration `store_wide_sale`). The sale does **not** end by itself: press "End sale".
- **Price look** for tagged items only (specials look as before): script.js `storeSaleTag()` + `makeCardHTML`, with the badge set to the sale name (e.g. "Black Friday"); shop.html `mapProduct` saleTag/saleLabel + `card()`; product-sheet.js `uq-store-sale` / `uq-off`; style.css `.price-store-sale` / `.off-tag`.
- **Site pop-up** (admin.html → Marketing → 📣 Site pop-up, with Preview): `public.site_settings` key `announcement` {enabled, kicker, title (\*word\* = red), body, note, cta_text, link, image, starts_at, ends_at}. It is served with the home catalogue by get-catalog.js (`announcement`, version = updated_at) and shown by the new `announce.js` on index.html. It shows once per browser per SAST day, and re-saving shows it again. Links must start with `/` or `https://`. The mystery-gift pop-up waits while it is open (`window.umzAnnounceOpen`). admin.html loads announce.js in preview-only mode (`UMZ_ANNOUNCE_MANUAL`).
- **Live now:** Isiqalo has 9 items at 10% off ("Black Friday"). "SPECIAL" and "Plata Special: Weekday Lunch Deal" are untouched. The pop-up runs until Sun 29 Nov 23:59 SAST.

**Same day — the pop-up on store pages too:** `announcement` now also has `show_on_home` (default true) and `store_slugs` (Marketing → Site pop-up → "Where it shows"). get-store.js returns `announcement`, and shop.html loads announce.js in manual mode and calls `UmzilaAnnounce.show(a, 'store:<slug>')` about 0.5 s after landing. It skips a store that has its own store promo pop-up running. On the store the button links to, the button reads "Start shopping" and just closes. "Seen today" is kept per page (`umz_ann_seen:<page>`), so seeing it on the home page doesn't hide it on Isiqalo. Isiqalo is ticked now. Files: announce.js, shop.html, admin.html, netlify/functions/get-store.js.

**Money note:** Isiqalo's store prices (finance → store_prices) are unchanged, so the store is still owed its full price and the 10% comes out of Umzila's mark-up. That leaves about R0.50–R4.80 per item before PayFast fees.

**Files:** announce.js (new), admin.html, index.html, script.js, shop.html, product-sheet.js, style.css, netlify/functions/get-catalog.js, docs/plans/sql/31_store_sale.sql, CLAUDE.md.

---

## 2026-11-26 — Checkout charged a flat R39: the routing API moved; product pop-up gallery

**Reported:** checkout sometimes didn't work out the distance and charged a flat R39. Sometimes it said delivery was unavailable, even for repeat customers.

**Root cause:** HeiGIT switched off `api.openrouteservice.org` on 2026-11-24. Every call now returns 410, with a page titled "Deprecated HeiGIT API URL" (seen in the get-delivery-quote logs). So every address that wasn't already in `route_distance_cache` → `routingDown()` (503) → checkout's standard flat R39.

Earlier flat-R39 orders, e.g. Simphiwe on 12 Nov, had no live quote at Pay either. The DB stand-in quote was created after payment. There was also no timeout on the routing call, so a slow provider could run the function past Netlify's limit, and checkout then showed "We couldn't check delivery".

**What changed:**
- **`lib/road-distance.js`:**
  - Uses `https://api.heigit.org/openrouteservice` (same key), overridable with env `ORS_BASE_URL`.
  - A 6 s timeout on every routing call.
  - A *near-cache*: a pin within ~110 m of one already routed from the same store reuses that road distance without a lookup. That covers repeat customers whose pin moved slightly, and the same res picked from a different suggestion.
- **`product-sheet.js` (the one product pop-up):**
  - A swipeable photo gallery (scroll-snap), plus arrows, dots, a "1 / 4" counter and the thumbnails on desktop.
  - Each photo is shown whole (`contain`) over a blurred copy of itself, so nothing is cut off.
  - Tapping a photo opens a full-screen viewer you can swipe through; Esc closes the viewer first. The viewer is its own modal `<dialog>` in the top layer (same day fix: as a child of the sheet it was clipped by the phone bottom-sheet, and its × sat under the status bar).
- **Files:** `netlify/functions/lib/road-distance.js`, `product-sheet.js`, `CLAUDE.md`.



**Reported:** Lumina Shop is Umzila's own store, but Finances treated it like an outside store: what it sold was split into "owed to Lumina" plus a mark-up, so Lumina's profit never showed as Umzila's.

**Root cause:** the engine only knew one kind of Umzila-owned seller, the house drinks (`sellers.is_house`). Lumina can't be flagged `is_house`, because that flag also changes dispatch and store counting.

**What changed:**
- **New setting:** `site_settings 'finance' → own_store_ids`. Lumina is seeded into it, and `site_settings_finance_validate` checks it.
  - Helper `fin__own_store_ids()`.
  - Admin → Finances → Assumptions → **Umzila's own stores** (tick boxes).
- **`fin__order_lines`:** an own store is treated like the house drinks.
  - Nothing is owed to it, and its store price is the **cost of the stock**.
  - When no cost has been typed in, the cost is estimated as price ÷ (1 + default mark-up) and flagged `cogs_missing`, so profit is never overstated.
- **Other functions:** `fin_store_prices_list` and `fin_store_price_set` list and save own-store products as costs. `fin_entry_save` doesn't count an own store as a store to pay.
- **`finances-admin.js`:** "Drinks cost" is renamed "Own stock cost" everywhere, and the cost list shows the store name.
- **Result:** gross profit is unchanged at R3,033.32 all-time, because Lumina's store prices were already its stock costs. Lumina now shows R0 owed and R3,483 stock cost (R362 of it estimated), and its R2,064 margin counts as Umzila's.
- **Files:** `docs/plans/sql/30_fin_own_stores.sql` (migration `fin_own_stores`), `finances-admin.js`, `docs/systems/finances.md`, `CLAUDE.md`.

## 2026-11-25 — Staff can move a delivery along (rider override)

**Reported:** once a rider had an order, only the rider could move it on (collected → on the way → delivered). Admins were stuck when the rider couldn't tap.

**What changed:**
- **New `netlify/functions/staff-delivery-step.js`:**
  - Allowed for admins and active logistics/admin user_roles (the same rule as `timeslot_is_staff`).
  - Input: POST {orderId, step}, where step is at_store, collected, on_the_way, arrived or delivered.
  - It walks the delivery through each normal status in between, each via `transitionDelivery` with actor 'admin' and metadata `staff_override`. The usual customer emails fire.
  - It updates that order's own route stops the way advance-route.js / confirm-delivery-pin.js do: pickups active → completed, drop active → arriving → completed. It completes the trip (rider payout trigger) when every stop is done.
  - It expires any pending offer.
  - "Delivered" skips the customer PIN; staff confirm first.
  - With no rider yet, only "Delivered" is allowed (staff delivered by hand).
  - Other orders on the same trip are never touched.
- **logistics.html order popup:** the "updates itself" note is replaced by "Move this delivery along", with step buttons (🏪 At the store · 📦 Collected · 🛵 On the way · 📍 Arrived · ✅ Delivered). Past steps are ticked and disabled, each step asks for confirmation, and the board refreshes after.

**Files:**
- netlify/functions/staff-delivery-step.js
- logistics.html

---

## 2026-11-25 — Deploy fix: no hard-coded site address

**Problem:** the deploy of 8f95cea failed ("Build script returned non-zero exit code: 2").

**Cause:** the commit added the literal site address in two places: a fallback in submit-marketing-campaign.js `cleanImage` and an admin.html placeholder. Netlify's secret scan treats that as the value of a Netlify setting and stops the build. It also breaks the "never write the site in the frontend" rule.

**Fix:** allowed photo hosts now come only from env (SITE_BASE_URL, URL, SUPABASE_URL), and the placeholder text is generic.

---

## 2026-11-25 — Platform Campaign emails: conversion design + scheduling

**Reported:** the Platform Campaign email looked bad (a plain navy text card) and couldn't be scheduled.

**What changed:**
- **lib/marketing-template.js redesign:**
  - Table-based so Gmail, Outlook and phone mail apps render it the same.
  - Layout: logo bar → full-width photo (linked) → red eyebrow → big headline → price block (big price, crossed-out "was", "Save R…" pill) → orange urgency strip → message → ✓ highlights → full-width button → code block → trust row (delivered / PayFast / WhatsApp) → unsubscribe.
  - It also has preheader text.
  - All rich slots are optional, so old campaigns and admin direct emails still render.
- **marketing_campaigns** (migration `marketing_campaigns_rich_scheduled`):
  - New columns: `image_url`, `eyebrow`, `urgency`, `highlights[]`, `offer_price`, `offer_was`, `scheduled_for`.
  - Status adds `scheduled`, `sending` and `cancelled`.
- **submit-marketing-campaign.js:**
  - Validates the new slots. The photo must be https on the site or our Supabase host, and "was" must be above the price.
  - New `schedule` action (admins only; 1 minute to 60 days ahead) → status `scheduled`.
- **New lib/campaign-send.js** (`sendCampaign`, `slotsFor`): the one sender. admin-manage-marketing.js "approve" claims the row first (→ `sending`) so it can't go twice, and there's a new `cancel` action for scheduled rows.
- **New send-scheduled-campaigns.js** (every 5 min in netlify.toml): claims due `scheduled` rows (scheduled → sending) and sends them.
- **admin.html → Marketing → Platform Campaign:**
  - "Make it convert" fields: feature a product (fills photo + price, and the was-price when on sale), photo, eyebrow, price, was, urgency, highlights, and a send time in SA time.
  - A 🕗 Schedule button.
  - A "Scheduled emails" list with Preview and Cancel.
- **Queued:**
  - "R100 lunch today. Yes, really. 🔥" for Thu 26 Nov 08:30.
  - "New week. R100 lunch is back 🍖" for Mon 30 Nov 08:30.
  - Both link to the Special on Isiqalo's page.

**Files:**
- netlify/functions/lib/marketing-template.js
- netlify/functions/lib/campaign-send.js
- netlify/functions/send-scheduled-campaigns.js
- netlify/functions/admin-manage-marketing.js
- netlify/functions/submit-marketing-campaign.js
- admin.html
- netlify.toml

---

## 2026-11-25 — Store page: timed deal outside its hours sinks and says so

**Reported:** outside Mon–Thu 9am–1pm the R100 Special still sat near the top of Isiqalo's page, and it wasn't clear it couldn't be ordered.

**Fix** (shop.html):
- The featured order sinks a timed deal outside its hours below every in-stock item (`later()`). It's pinned first only while it's on.
- The card gets `is-later`: a greyed photo, a dark "Not available right now" bar over the photo, a faded price and a grey "Later" button.
- The existing "Back Mon 09:00" pill still shows under the price.
- Adding it was already blocked.

**Files:**
- shop.html

---

## 2026-11-25 — 12% mark-up, manual-order clean-up, bigger-basket nudge, R100 weekday Plata Special

**What changed:**
- **Manual orders (data):** 9 Isiqalo/Velaphi ORD- orders had delivery typed into the item price.
  - The orders: ORD-320113, 925635, 606970, 956923, 886198, 287145, 244614, 163567, 260713.
  - Each item now carries the price it listed at on that date (from online orders at the time: Velaphi plate R76.30, Plata for 1 meat & wors R87.20, meat R75.50, curry R54.50), and the rest of the cash is `shipping_cost`.
  - Totals are unchanged (each rechecked: item × qty + delivery − discount = total). `orders.items` and `order_items` were both updated.
  - ORD-702942 (R10 off, no delivery) and ORD-819344 (already split) were left alone.
- **Prices (data):** every Isiqalo and Velaphi product now sells at exactly store price × 1.12. Items shown with a crossed-out price keep it and get the 12% as the deal price. The staff test item is untouched.
- **Bigger baskets:** shop.html's cart has a "🛵 Same delivery, more food" card with two quick-adds of the store's best sellers not yet in the cart (in stock, not lowered, inside their order window). The drinks step before checkout was already on for both stores.
- **New product "Plata Special: Weekday Lunch Deal"** (Isiqalo): R100, shown as down from R250.
  - Pap only. Braai meat, wings, wors, spinach, potato salad, tomato salad.
  - Store price R100, so Umzila earns R0 on it (a loss-leader).
  - `metadata.store_pin` 'top' and `available` {days:[1,2,3,4], from 09:00, to 13:00}. The image is a composite in `img/products/isiqalo/`.
- **Product order windows** (`products.metadata.available`):
  - validate-cart refuses ordering outside the window (ITEM_UNAVAILABLE).
  - Database: `timeslot_open_runs(p_seller_ids, p_at, p_product_ids)` (new third parameter, passed by every caller via `timeslot_item_products(items)`) marks rounds 'item_window' when the order time or the round's leave time is outside a cart product's window (`timeslot_item_block`).
  - Checkout explains it when nothing fits.
  - shop.html shows a pulsing "⏱ Ends in 2h 13m" / "Back Mon 09:00" pill and blocks adding outside the window. script.js blocks home adds and pins the Special first while it's on.
  - Admin → Manage Products "🕘 Hours" sets or clears it.
- **Product-only rounds:**
  - `delivery_slots.only_for_product_ids`: such a round appears only for carts holding that product.
  - New 13:00–14:00 Mon–Thu round only for the Special (cut-off 12:45).
  - Admin → Delivery Times → slot form "Only for one product", and the slot list shows "Only for: …".
- **Banners:**
  - `hero-isiqalo-kitchen-v3.webp`: Plates from R78, weekday lunch deal R100 (R250 crossed out).
  - `hero-velaphi-shisanyama-v2.webp`: the price block patched to R78 and "with wings from R145".
  - References updated in index.html, script.js, netlify.toml and site_settings 'home' (after the deploy).

**Files:**
- checkout.html
- shop.html
- script.js
- admin.html
- timeslots-admin.js
- netlify/functions/validate-cart.js
- netlify.toml
- index.html
- the two banner images and img/products/isiqalo/*
- migrations `timeslot_product_windows` and `fin_store_price_fixed_amount`

---

## 2026-11-25 — Finance: store prices are fixed amounts

**Reported:** "owed to store" behaved like a percentage even though a rand figure was typed per item.

**Root cause:** `fin__order_lines` computed owed = line subtotal × store_price ÷ today's selling price. So any line sold at a different price than today's (manual orders with the delivery typed into the item price, old menu prices, manual R80 sales of an R87.20 plate) got a proportional, percentage-like figure instead of the typed amount.

**Fix** (migration `fin_store_price_fixed_amount`):
- owed = store_price × qty whenever a store price exists.
- `owed_est` is now only "no store price".
- docs/systems/finances.md is updated.

Every fin_* screen picks this up with no code change.

**Found while checking:**
- SPECIAL (Isiqalo, R163.50) has store price **R19**, probably a typo.
- 19 paid orders (R3,447) look like tests (staff emails or the test item) and aren't excluded. Many may be real manual sales entered under staff names, so it's the founder's call one by one.
- Velaphi's +3/+4/+6-wing plates and Lemé/Sweet Corner items still have no store price (9 % estimate).

---

## 2026-11-25 — Order bell uses the founder's own cha-ching

The founder's WhatsApp recording (5.8 s, MP3) was decoded in Chrome, trimmed to 1.32 s (2.28–3.60 s: from where it starts until the ring fades below 0.4 % of peak, plus a 250 ms tail and a 350 ms fade-out; a first 0.92 s cut ended the ring too early), soft-saturated (tanh) and normalised to −0.5 dBFS. That's about twice the loudness (RMS 0.116 → 0.241).

It's saved as `/cha-ching.wav` (16-bit mono, 117 KB). `order-bell.js` now looks for `/cha-ching.wav`, used only when it's served as `audio/*`; the generated sound stays as the fallback.

**Files:**
- cha-ching.wav
- order-bell.js
- CLAUDE.md

---

## 2026-11-25 — Order bell: fix "EncodingError" and silent Test

**Reported:** "Uncaught (in promise) EncodingError: Unable to decode audio data" and nothing played on Test.

**Root cause:**
- `/cha-ching.mp3` doesn't exist, but Netlify's `/:slug` rewrite answers with a 200 HTML page. `decodeAudioData` then rejected without being caught.
- The Web Audio synth path was also fragile: a context created in a passive pointerdown listener, scheduled on a possibly suspended clock.

**Fix:**
- `order-bell.js` now computes the cha-ching once as a 16-bit WAV in plain JS (drawer noise plus two bells, normalised) and plays it with an `<audio>` element.
- The custom file is used only if a HEAD request returns an `audio/*` content-type.
- The first click unlocks audio (a silent play/pause that never cancels a Test that's already playing).
- A blocked play shows "Sound blocked — click here, then Test" in the pill instead of failing silently.

---

## 2026-11-25 — Cha-ching sound on admin/logistics + money-first admin email

**Asked:** play a cha-ching on the admin panel when an order is paid (even with the tab in the background), and make the admin email scream "you just made money".

**What changed:**
- **New `order-bell.js`**, loaded on admin.html and logistics.html right after supabase-js.
  - It starts on the page's `supabase-ready` / `sb-ready` event with the page's own signed-in client. It's staff-only through orders RLS; if the read fails, there's no bell.
  - Every 20 s it reads orders paid since the newest one it has seen. Background tabs are slowed to about once a minute and still ring.
  - Each new order gets a cha-ching, a "CHA-CHING! R…" banner and a desktop notification (permission asked when the switch is turned on).
  - The sound is `/cha-ching.mp3` if that file exists, otherwise a Web Audio synth (drawer noise plus two bells).
  - Browsers need one click on the page before sound plays, so the bottom-left pill says "Click anywhere to arm" until then.
  - The pill has On/Off (localStorage `umz_bell`, per device) and Test.
  - Several tabs on one device ring once: there's a claim per order in localStorage `umz_bell_seen`.
  - **Phones:** it rings only while the page is open on screen. A locked phone would need web push (not built).
- **lib/order-alert-mail.js admin email:**
  - A dark green "CHA-CHING! 💸 / You just made R… " header with chips for customer, stores, payment and time.
  - "Umzila keeps ≈ R…" (total − store payouts, before PayFast fees; marked "est." when any line has no store price), also in the money table.
  - Subject: "💸 Cha-ching! R… — …".

**Files:**
- order-bell.js
- admin.html
- logistics.html
- netlify/functions/lib/order-alert-mail.js

---

## 2026-11-25 — New-order emails to stores and admins rebuilt

**Reported:** the store and admin new-order emails were out of date. They had no delivery timeslot or customer phone, and the store email still had the old "you will be contacted via WhatsApp / mark as fulfilled" steps.

**What changed:**
- **New `netlify/functions/lib/order-alert-mail.js`:**
  - `load()` reads the full order, delivery and tracking token, quote, stores, timeslot settings, finance store prices and `order_closed_store`. `storeEmail()` and `adminEmail()` build the emails from that.
  - **Store email:**
    - A big "when" box: "Ready by 12:00 today · start preparing at 11:45" for a run. It changes for "Prepare now", "Make it when you open at 08:00", "sent to riders early" and needs-attention ("Don't start yet").
    - A priority flag, and "what to make" with quantities and the picks or option breakdown.
    - The customer's name, phone (call and WhatsApp), address and note.
    - Which other stores the same rider collects from.
    - Current hand-over steps (label the bag, hand to the rider, nothing to tap).
    - Subject: "New order — ready by 12:00 today — Khwezi — UMZILA-…".
  - **Admin email:**
    - The amount, customer, stores, how it was paid and the source.
    - The run window with cut-off, rider-notice time and the "sent early" flag. Otherwise it shows now, after-hours or needs attention.
    - Priority, payment flag and road km.
    - The full customer contact.
    - Each store's lines with prices and what the store is owed (finance store price, else an estimate). House drinks are marked.
    - A money breakdown (items, discount + code, delivery, priority, tip, total).
    - Live tracking and Logistics buttons.
    - Subject: "💰 R223.24 — 12:00 run today — Khwezi — Isiqalo Kitchen — UMZILA-…".
- **lib/complete-order-payment.js (email lines only, no payment logic):**
  - Goods orders use the new builders; service, booking and voucher emails are unchanged.
  - Admin recipients now come from `admin_alert_emails` (Admin → Delivery Times → Alert emails), with env `ADMIN_EMAILS` as the fallback.
  - The old builders are kept as the fallback if the new module fails to load.

**Files:**
- netlify/functions/lib/order-alert-mail.js
- netlify/functions/lib/complete-order-payment.js

---

## 2026-11-25 — Checkout explainers, simpler delivery-time picker, sales-based ranking, Plata for 12

**Asked:**
- Explain things with "?" through checkout. People read priority as "get it ASAP" and don't understand timeslots.
- Make the delivery-time picker uncluttered.
- Rank home-page plates by most bought.
- On store pages, open with the priciest plate (a price anchor), then the best sellers, then the least bought, and push the curry (weak photo) down.
- Add a R654 platter for small events (double the Plata for 6; R600 cost).

**What changed:**
- **checkout.html:**
  - A reusable "?" explainer (`.qtip` button with a `.qtip-pop` popover: tap to open, tap elsewhere, Esc or scroll to close). It's on the delivery-time step, the Delivery fee row and "Save this card".
  - The priority card now reads "⚡ Be the first drop-off": the rider brings yours first on the trip, and it does **not** make the trip or round leave earlier. With timeslots on, it says "You get yours first in your delivery round".
  - The delivery-time step is now "When should it leave?". It has a one-line explanation, a segmented Today/Tomorrow switch, one list of times ("12:00 leaves the store · Order by 11:45", "Soonest" tag) and a green confirmation: "Your order leaves the store today by 12:00. Pay by 11:45 to make this round."
  - The promise is still dispatch-only (never an arrival time).
- **products.order_count is now exact** (migration `products_order_count_exact`):
  - It equals units on payment_status 'paid' orders from order_items, recomputed by `product_units_sold()`.
  - It's kept current by a new order_items AFTER INSERT trigger and by `increment_product_engagement('order_count')`, which now recomputes instead of adding, so there's no drift and the PayFast JS is untouched.
  - `sync_product_order_counts` was fixed: it counted `order_status in ('paid','Delivered')`, which missed Fulfilled orders and others.
- **script.js:**
  - The product loader dropped order_count, cart_count, click_count and last_engaged_at, so `computeScore`'s order signal was always 0. They're now mapped. Home rankings that use `computeScore` now see real sales.
  - `workshopPlates()` puts the most bought first (unsold ones after, cheapest first).
- **shop.html featured order:**
  - Sponsored items come first, then in-stock ones.
  - Items an admin lowered (`metadata.store_pin='bottom'`) go last.
  - The most expensive in-stock item opens each section of 3+ items (a price anchor), then most bought, then cheapest.
- **admin.html → Manage Products:** a new "⬇ Lower: On/Off" button per product (`toggleProductLower`). The cache now keeps metadata. Beef curry is set to Lower.
- **New product "Plata for 12 (Event Platter)":**
  - R654, a copy of Plata For 6's options (the same 4 starch variants, stock 10), delivery class large.
  - Finance store price R600 via `fin_store_price_set`. Plata for 6 is R300, so this is exactly double.
  - Images are two composites made from the November shoot (a top-down "feast" spread and a "Plata for 6 ×2" card) in `img/products/isiqalo/`, served from the site because there's no storage access from here, plus the existing spread and sides shots.
  - It was created hidden and is switched on after the deploy. The images can be replaced in admin → 📷 Image.
- **netlify.toml:** `/img/products/*` is cached immutable (unique names only).

**Files:**
- checkout.html
- script.js
- shop.html
- admin.html
- netlify.toml
- img/products/isiqalo/*
- migration `products_order_count_exact`

---

## 2026-11-25 — WhatsApp help: real order number + who's chatting

**Reported:**
- The tracking page's "WhatsApp us" message said "order <uuid>" instead of the order number customers see (UMZILA-…).
- The founder wanted each message to say who is writing.

**Root cause:** `track.html supportCard()` used the page's `orderId` (`orders.id`, a uuid), because `get_delivery_tracking` returned no order number.

**What changed:**
- **`get_delivery_tracking`** (migration `delivery_tracking_order_number_name`) also returns `order_number` and `customer_first_name`. Access is unchanged: the owner or the private tracking token.
- **`track.html`:**
  - the message says "order #UMZILA-…";
  - the help card is redesigned (order number shown, WhatsApp pill plus a round call button);
  - the buyer's first name is passed to umzila-wa.js.
- **New `umzila-wa.js`**, loaded on index, profile, track, spin, shop, checkout-success and ncekeniquads. It handles every click on a link to Umzila's support number:
  - If a first name is known, the message becomes "Hi Umzila, it's <Name>! …". It looks for one in this order: a page hint (track = the order's name, profile = the account's), `umz_guest_contact`, then the Supabase session metadata.
  - If not, a slim pill bar ("Your first name, so we know who's chatting" · Skip · Chat →) slides up once. The name is saved through `umzilaGuestContact`, so the browser is also linked in admin → People. Skip is remembered for the session.
  - `data-wa-order` on a link appends the order number.
- **`profile.html`** already used `order_number` and now also passes the account's first name.

**Files:**
- umzila-wa.js
- track.html
- profile.html
- index.html
- spin.html
- shop.html
- checkout-success.html
- ncekeniquads/index.html
- migration `delivery_tracking_order_number_name`

---

## 2026-11-25 — New Isiqalo Kitchen hero slide

The founder asked for a better Isiqalo hero, especially the plate photo. The old slide used a soft, low-res phone photo cropped into a circle, with the kitchen still visible behind the plate.

**What changed:**
- **New `hero-isiqalo-kitchen-v2.webp`** (1600×900, 123 KB):
  - It's built around the November studio shoot's `isiqalo-shoot-platter-dark` photo: a black plate on black, faded into the dark slide with a warm red glow.
  - It keeps the headline, logo, "Share a platter" badge and chips.
  - It adds prices: plates from R75 (Plata for 1 R75.50) and platters for 2–6 from R137 (Plata for 2 R137.50). Update the slide if those prices change.
- **References updated:**
  - `index.html` preload
  - `script.js` stand-in slide
  - `site_settings` 'home' heroSlides (after the deploy)
  - a `netlify.toml` cache header
- **New filename:** per the cache rule, a different picture gets a new name. The old `hero-isiqalo-kitchen.webp` stays until nothing points to it.

---

## 2026-11-25 — "Email buyer only" for orders already sent early

**Reported:** Khwezi Khuzwayo's order (UMZILA-1795596742186-qu7gh9dgw) was sent to riders early, but no "going out early" email reached him.

**Root cause:** It wasn't a code bug. The button was pressed at 09:10:26 UTC, while `315735b` was live. The email (`dd0648c`) only went live at 09:11:44 UTC. Re-pressing can't help either: `dispatch_released_at` was already set, and the email is sent only on the first release.

**What changed:**
- `timeslot-admin.js` has a new `email_early` action ({orderNumber | orderId}). It (re)sends `customerSentEarly` for an order that has `dispatch_released_at`.
- The shared `sendEarlyEmail()` helper is now also used by `releaseNow`.
- Admin → Delivery Times → "Send an order to riders now" has a new **📧 Email buyer only** button next to Send now.

**Files:**
- netlify/functions/timeslot-admin.js
- timeslots-admin.js
- docs/systems/delivery-timeslots.md

---

## 2026-11-25 — Logistics "Create order →" did nothing

**Reported:** In logistics → New Order, pressing **Create order →** did nothing: no error and no order.

**Root cause:** `openModal()` puts the footer buttons in `#modal-foot`, but the create-order code wired the button with `$('#co-submit')`. That helper only searches `#modal-body`, so it found nothing. The `.addEventListener` call threw a TypeError while the modal was being set up, and the button never got a click handler. The form above it rendered normally, so nothing looked wrong.

**Fix:** `logistics.html` now looks the button up with `document.getElementById('co-submit')`, both for wiring it and for the "Creating…" state. No other footer button is looked up through the body.

---

## 2026-11-24 — Buyer email when an order is sent to riders early

When an admin presses "Send to riders now" (per order, or "Send whole run"), the buyer now gets one transactional email: "Good news — your order is going out early". It names the time the order was due to leave and has a Track your order link (`track.html?order&t=tracking_token`).

- It's sent only on the first release: `dispatch_released_at` is claimed with `is null`, so a double press or a re-release never emails twice.
- Orders without a run get no email, because nothing changed for them.
- The admin toast says "buyer emailed" or "buyer email failed".

**Files:**
- netlify/functions/lib/timeslot-mail.js (`customerSentEarly`)
- netlify/functions/timeslot-admin.js (`releaseNow`)
- timeslots-admin.js

---

## 2026-11-24 — "Send to riders now": admin fast-forward for run orders

**Reported:** A customer on the 16:00–17:00 run (Nozy Zulu) wanted her order sooner, and a rider was already nearby. But the order was held until the rider-notice time (15:30), and the admin had no way to release it early.

**Root cause:** `lib/dispatch.js getRunInfo` holds every run order until `slot_window_start − rider_notice_minutes`, and nothing could override that. Similarly, a PENDING delivery for a closed store waits for the store to open.

**What changed:**
- **New `orders.dispatch_released_at` / `dispatch_released_by` columns** (server-only):
  - `timeslot_guard_insert` nulls them on client inserts, and `timeslot_guard_update` locks them for clients.
  - When `dispatch_released_at` is set, `getRunInfo` returns `held: false`, so every offer path offers the order now.
  - `get_driver_board` drops "Be at the store by …" for released orders.
  - Released orders are deliberately **not** logged in `delivery_run_moves`. `order-status.js` reads the first move as "moved from", so a log row would make the customer's tracking page say their run changed.
- **Seller dashboard:** a released order counts as "Prepare now". It's grouped under "Sent early · a rider is coming now" instead of "Do not prepare yet" (`seller-dashboard.html`: `slotHold` and the run grouping read `dispatch_released_at`). This was missed in the first commit, and the store was told not to prepare an order that riders could already see.
- **`timeslot-admin.js` actions:**
  - `release_now` ({orderNumber | orderId}) and `release_run` ({slotId, runDate}) stamp the release.
  - A PENDING delivery is made READY_FOR_DISPATCH with an admin actor, even if its store is closed (admin's call).
  - The order is then offered immediately via `offerDelivery`.
  - The reply reports per order: offered, batched, waiting_rider (no rider free yet; the sweep sends it to the first free one), already_moving, not_paid or no_delivery.
- **Admin → Delivery Times** (timeslots-admin.js):
  - a "🚀 Send an order to riders now" card (type any paid order number, with or without a run);
  - "🚀 Send to riders now" on every run-sheet order;
  - "🚀 Send whole run to riders now" on every run.

**Files:**
- migrations `orders_dispatch_released_at` and `driver_board_collect_by_released_early`
- netlify/functions/lib/dispatch.js
- netlify/functions/timeslot-admin.js
- timeslots-admin.js
- docs/systems/delivery-timeslots.md
- CLAUDE.md

---

## 2026-11-20: Platform campaigns can link to a store

**Asked:** a Black Friday teaser email to everyone, with a button to Isiqalo Kitchen.

**Problem:** admin → Marketing → Platform Campaign could only point the button at the homepage or at checkout with a code.

**What changed:**
- **New button destination "A store"** with a store picker. The store list hides the house seller.
- **submit-marketing-campaign.js** resolves the destination server-side (admin only) to `/<slug>?src=email`, so orders it brings show under "Where orders come from".
- **Choosing "A store" without a store** is refused with a clear message.

**Files:** admin.html, netlify/functions/submit-marketing-campaign.js.

## 2026-11-20: People — email links identify the phone that opens them

**Asked:** catch people like Luthando, who typed their email in April before browsers remembered it, by tagging links in marketing emails.

**What changed:**
- **New lib/visitor-tag.js:** `tagLinks` adds `?ut=<tag>` (the email AES-GCM encrypted, key from UNSUBSCRIBE_SECRET) to every site link in an email.
- **Applied in:**
  - campaigns
  - admin direct emails
  - basket nudges
  - spin emails
  - mystery-gift and reinstate emails
  - store-promo code emails
- **presence.js** strips `ut` from the address bar and posts it to the new **identify-visitor.js**. That function links the browser (`site_browsers`) to the email, and the visitor's past and future visits then show in admin → Intelligence → People.

**Files:**
- netlify/functions/lib/visitor-tag.js (new)
- netlify/functions/identify-visitor.js (new)
- admin-manage-marketing.js, admin-direct-email.js, send-engagement-email.js, lib/spin.js, claim-mystery-gift.js, claim-store-promo.js
- presence.js
- docs/systems/people.md

## 2026-11-20: People — find anyone and see when they were last on Umzila (guests included)

**Asked:** be able to tell when an email was last on the site, including guests without an account, and link past visits too. An email typed once in the mystery pop-up should identify that browser, so admins can see individual people across Umzila.

**Root cause:** each browser has two permanent ids that were never connected.
- The visit counter (`umz_presence_id` → `site_visits`) recorded visits with no person attached.
- The basket id (`ss_anon_id` → `carts`, `user_events`) only got an email once a guest had a basket.

So guest visits were anonymous, and a pop-up email with no basket was linked to nothing.

**What changed:**
- **New table `public.site_browsers`** (one row per browser: both ids, account, latest typed email/name/phone). It is only reachable through SECURITY DEFINER functions, and was seeded from guest baskets and signed-in events.
- **`touch_presence`** takes optional `p_anon`, `p_email`, `p_name` and `p_phone` and upserts the browser row.
- **presence.js** sends them on every beat. `umzilaGuestContact()` beats immediately.
- **Past visits and events** for a browser link as soon as it is identified. Returning guests are identified from the email already remembered in their localStorage.
- **New admin-only RPCs:** `admin_find_people`, `admin_person`, `admin_recent_people` (with helpers `people__ids`, `people__last_seen` and `people__assert_admin`).
- **New admin tab: admin.html → Intelligence → People.** It has search by email/name/phone, a person card (last seen, visits by day, products looked at, baskets, orders, codes, mailing list) and "On the site recently".

**Files:**
- docs/plans/sql/15_people.sql (migration `people_site_browsers`)
- presence.js
- admin.html
- docs/systems/people.md (new): read it first.

**Note:** there is no privacy page yet. One should mention that this is recorded (POPIA).

## 2026-11-17: Faster store pages and checkout; code box removed from the cart

**Asked:**
- Check every other page for slow loading.
- Remove the discount-code box from the cart, which "doesn't even work".

**Speed audit (buyer pages):**
- **Already fine:** the home page (scripts after the content; config, catalogue, supabase-js and hero preloaded) and track.html (scripts after the page markup). Images are WebP thumbnails, lazy-loaded.
- **shop.html (store pages):**
  - supabase-js, presence, input-guard and product-sheet were render-blocking in `<head>` and are now `defer`;
  - the config request starts at once (plus a preload), in parallel with get-store.js;
  - `boot()` waits for `domReady` only where it needs the client;
  - added a preconnect to cdn.jsdelivr.net.
- **checkout.html:**
  - the config request now starts in `<head>` (`window.__umzCfgP`), overlapping the supabase-js download, instead of waiting for DOMContentLoaded;
  - the house-seller lookup (`ensureHouseIds`) runs alongside the cart load instead of before it;
  - added a preconnect.
  - The head scripts stay blocking: the big inline script was not audited for parse-time use, and the library is usually already cached from the page before.
- **Not changed:** profile.html, seller-dashboard and admin still load scripts in `<head>`. They are not on the buying path.

**Cart:**
- **Removed from cart.html:** the code box, its validate-cart calls, the discount rows and the mystery-gift note.
- **Codes are entered only at checkout,** which has the code box, the sign-in panel and the mystery-gift note. The cart says "Have a discount or gift code? You add it at checkout."
- An `ss_coupon` stored earlier is still picked up by checkout as before.

**Files:** shop.html, checkout.html, cart.html, CLAUDE.md.

---

## 2026-11-17: Cart page loads instantly

**Reported:** the redesigned cart took long to appear.

**Root cause:** nothing was drawn until a chain of network steps finished:
1. supabase-js downloaded as a render-blocking `<head>` script;
2. then get-client-config;
3. then getSession;
4. then **one `product_variants` request per product**;
5. plus a sellers request.

On a slow connection that was several seconds of spinner. (The old cart had the same chain; more lines made it worse.)

**What changed (cart.html):**
- The cart **paints at once from `ss_cart`** with no network calls.
- The head scripts are `defer`, and the config request starts in parallel with the library download.
- After that, size options for all products come in **one** `.in('product_id', …)` request, and store names in one request. Store names are cached in `localStorage umz_store_names`, so headings show instantly next time.
- The saved `carts` row is only fetched when this phone's cart is empty.
- `renderCart()` is now synchronous; `enrich()` fills in options and names and redraws.

---

## 2026-11-17: Mystery gift: free item switch in admin, clearer "find your code" wording, cart/checkout reminder

**Asked:**
- The free ice cream should be switchable in the admin portal.
- "Check your inbox" is too vague for people who read English as a second language.
- Codes should be remembered by the browser while keeping Gmail opens high.
- The gift must stay a surprise: never auto-filled, revealed only when the buyer applies the code at checkout after choosing what they want.

**Found on the way:**
- 37 mystery codes issued, 0 used, 32 expired. No paid order has ever used a MYSTERY or GIFT code.
- The emails linked to `/shop.html` (the store template with no store) instead of the home page.
- The "code is back" email named the percentage, breaking the mystery rule.

**What changed:**
- **Free item switch:**
  - New `site_settings` key `mystery_gift` `{free_gift_enabled, free_gift_product_id}`, seeded on with the Milky pie ice cream.
  - Edited in **admin.html → Marketing → 🎁 Mystery gift pop-up**: an on/off checkbox and a product picker, written through the existing admin-only RLS.
  - `claim-mystery-gift.js` reads it, with the env/default product as the fallback.
  - When it's off, people whose code was used or expired get `state:'gift_off'` (with `reason`) and a polite pane (`#myP6off`: "You already used your mystery gift" / "…has expired"), instead of a free item or the "getting a refresh" error.
  - Free-item codes already issued keep working until they expire.
- **The code never goes to the browser.** `claim`, `active` and `reinstated` now also return `expires_at`. The pop-up stores `localStorage umz_mystery_pending {email, until, subject}`, which records *where* the code is, not the code. Returning the code itself would let anyone mint codes by typing made-up emails and checking out as a guest with them.
- **Pop-up wording:** "Your gift code is in your email", then 3 numbered steps:
  1. find the email from Umzila, quoting its exact subject, with "look in Promotions or Spam";
  2. add the things you like to your cart;
  3. type the code at checkout and press Apply, which is when you see the gift.

  The email address is echoed back, Gmail users get an "Open Gmail" button (a search for the sender), and the final explainer is now "How Umzila works" (cart → checkout with address + code → track + 4 digit code).
- **Reminders:**
  - **Home bar:** "Your mystery gift is waiting. Add the things you like to your cart, then use the code from your email at checkout." It shows while a gift is pending; closing it hides it for the session.
  - **cart.html and checkout.html:** a pink note by the code box once the cart has items and no code is applied. It names the inbox and email subject, offers "Open Gmail", and says to paste the code and press Apply.
  - Nothing is ever pre-filled. Applying a `MYSTERY…` code clears `umz_mystery_pending`, and an expired one is dropped.
- **Emails rewritten** (one shared `giftEmail()` builder):
  - plain short sentences with no dashes, the code in a dashed box, "Use it before …";
  - "How to use your gift" in 3 steps, with the CTA "Start filling my cart" → `/?src=mystery-email`;
  - a preheader line, and the amount never named.
  - Subjects are `Your mystery gift is waiting 🎁`, `Your mystery gift, plus a little extra 🎁` and `Your mystery gift code is back 🎁`. They are quoted word for word in the pop-up and notes, so change them together.

**Files:** netlify/functions/claim-mystery-gift.js, index.html, cart.html, checkout.html, admin.html, migration `site_settings_mystery_gift`, CLAUDE.md.

---

## 2026-11-17: Mystery gift pop-up redesigned

**Reported:** the home page's mystery gift pop-up looked plain, so people dismissed it instead of trying it.

**What changed (index.html only; flow, element ids, `claim-mystery-gift.js` calls and the 20 s / not-signed-in gate unchanged):**
- **First screen:** a navy hero with an animated SVG gift box. The box wiggles and sparkles, its lid lifts on hover, and tapping it opens the gift like the button does. It has the headline "There's a gift with your name on it", three chips (Real discount · 10 seconds · No spam), a pulsing "Open my gift" button and a soft "No thanks, maybe next time" (it used to say "No thanks, I don't like saving money").
- **A close × button and Esc to close,** both meaning "no thanks", the same as before.
- **Steps:** an "Unwrapping your gift" progress bar (email → account → bonus, driven by `data-step` set in `showPane`), 52 px inputs, big buttons and Enter-to-continue. The fun facts got numbered cards.
- **Success screens** (claimed / reinstated / free gift) play a short confetti burst. Everything respects reduced motion.
- **Copy:** the amount is still never named (mystery rule). The last button now says "Start shopping".

**Files:** index.html.

---

## 2026-11-17: Main cart redesigned like checkout; cart ⇄ checkout loop fixed

**Reported:**
- The main cart (`cart.html`) looked outdated next to the new one-page checkout.
- From checkout you couldn't get back to the cart. "Back to shopping" went to the cart when you came from the home page, and the cart's Back then took you straight back to checkout.

**Root causes:**
- Checkout's back link was simply `document.referrer`, which is `cart.html` for anyone coming from the home page.
- The cart's Back was `history.back()`, which returned to checkout. That made a loop with no way to keep shopping and no explicit way to edit the cart.
- `cart.html` also preferred the saved `carts` row over this browser's `ss_cart`, against the store-pages rule (the row can be stale).

**What changed:**
- **cart.html rebuilt** in checkout's design:
  - the same tokens, header, white cards and Playfair title;
  - lines grouped by store, with an "Add more" link to the store, and Umzila's own drinks last;
  - 40 px quantity buttons and "R… each";
  - a summary card (items, code, delivery "worked out at checkout", total so far) that is sticky on desktop and a fixed pay bar on phones, plus the reassurance lines;
  - one delegated listener for the line controls;
  - it reloads the cart when you come back to the page, or when another tab changes it.

  Cart logic is unchanged: shape conversion, picks, the code check via validate-cart (now `persistCart:false`, since the page saves the row itself) and the flush-before-checkout. `ss_cart` now wins, and the `carts` row is read only when this browser's cart is empty.
- **"Back to shopping"** on both cart and checkout goes to the last page the buyer shopped on. That is the referrer when it isn't cart or checkout, kept in `sessionStorage umz_shop_return`, else `/`. It never goes to cart or checkout.
- **checkout.html:** a new **"Edit cart"** link on the order summary.
  - A full checkout goes to `cart.html`.
  - A one-store checkout (`?store=`) goes to `/<slug>#cart`, the slug looked up on tap. **shop.html** opens its cart for `#cart` and skips the promo pop-up.
  - Buy-now hides the link.

**Files:** cart.html, checkout.html, shop.html, CLAUDE.md.

---

## 2026-11-17: Intelligence rebuilt around what grows the business

**Reported:** Admin → Intelligence gave favourites the most weight and showed things that don't help improve the business.

**Root cause:** the page and `admin-analytics.js` ranked products, categories and sellers by `favourite_count` (1 favourite in the last 30 days). They also showed raw event counts. Nothing showed sales per product, drop-off, repeat customers or unmet demand. The dashboard's "Total Favourites" card and its two charts were only filled after Intelligence had been opened.

**What changed:**
- **New `public.fin_intelligence(p_from, p_to)`** (admin-only, `docs/plans/sql/14_fin_intelligence.sql`, applied as a migration). It is the one source for the page. Money comes from `fin__order_lines`; behaviour from `user_events` with staff left out. It returns:
  - headline figures against the previous period;
  - the funnel;
  - per-product and per-store conversion;
  - customers (new / returning / repeat rate / lapsed / top);
  - unpaid checkouts;
  - order timing;
  - search gaps;
  - out-of-area requests;
  - ratings.
- **admin.html → Intelligence:** a period picker and five tabs.
  - **What to do:** a ranked action list plus a drop-off funnel.
  - **Products:** best sellers, looked-not-bought, carted-not-bought, low stock.
  - **Stores:** a conversion table.
  - **Customers:** win-back list and top customers.
  - **Demand & timing:** when orders come, failed searches, out-of-area requests, ratings.
- **Dashboard:** "Total Favourites" was replaced by "Paying Customers (30d)" and "Unpaid Checkouts (30d)". The favourites and event charts were replaced by "Best sellers — last 30 days". "Active Sellers" now fills on load.
- **Removed:** `netlify/functions/admin-analytics.js` (no other caller).

**Files:** admin.html, netlify/functions/admin-analytics.js (deleted), docs/plans/sql/14_fin_intelligence.sql, docs/systems/intelligence.md (new), docs/systems/finances.md, docs/systems/site-speed.md, CLAUDE.md.

---

## 2026-11-17: Isiqalo professional photos + product pop-up side thumbnails

**Asked:** put Isiqalo's professional shoot on their products, each with a relevant cover and the related photos as small boxes beside the main image.

**What changed:**
- **Data only (live at once, no deploy needed):** 10 square crops of the shoot uploaded to `shop-assets/sellers/<isiqalo>/products/isiqalo-shoot-*.w1280/.w480.webp` (same naming/cache as image-upload.js). Each Isiqalo product (except Beef curry, which had no matching shot) got new `product_images` rows: a cover that matches the dish at `image_order 0`, then sides/related shots. The old photo was kept as the last image (`image_order 10`). `products.image` follows via the existing `trigger_sync_product_image`. Sellers can still reorder or remove them in the seller dashboard.
- **product-sheet.js:** the gallery thumbnails moved from a row along the bottom of the photo to a column of small boxes down the right side (68 px, 52 px on phones), and they now load the `.w480` thumbnail with a fall-back to the full image.

**Files:** product-sheet.js, docs/CHANGELOG.md.

---

## 2026-11-17: Manual orders rebuilt: "Deliver with tracking" or "Already paid & delivered"

**Reported:** adding an order by hand in logistics was broken. The founder wants to choose whether the order needs a rider and tracking. If it does, it should work exactly like a PayFast order, with tracking emailed to the customer. If not, it should be recorded as paid and delivered, with the end-of-cycle email.

**Root causes (old New Order form):**
- **The page inserted the order itself**, with the logistics rep's own id as `orders.user_id`. Every manual order became the rep's order, and the customer's account never saw it.
- **Items had no `id`/`seller_id`.** `orders_seller_read` matches `items->>'id'`, so stores never saw manual orders.
- **The form never saved a location,** so no delivery or tracking could ever be made.
- **No emails were sent.**
- **`handle_logistics_order` wrote `order_items` from the browser,** a second writer next to the paid trigger.
- **The rest was a leftover clothing-store form:** a required clothing "Category", and a product search that hid anything with 0 product-level stock.

**What changed:**
- **New staff-only `netlify/functions/manual-order.js`** (`quote` / `create` / `pay`):
  - it re-prices and stock-checks the items on the server;
  - it checks the Service Area and suggests the delivery fee using the checkout rule;
  - it inserts the order (`m_payment_id` = order number, `source 'manual'`, `pf_response.manual`);
  - on payment it runs the existing `completeOrderPayment()`. The delivery, tracking link, emails and rider dispatch all come from the existing triggers and that one path.
  - "Already paid & delivered" records the sale as paid + Delivered, with no rider and no store alert, and sends an optional receipt email.
- **`lib/complete-order-payment.js`: additive only, active only when `pfData.manual`.** It adds the receipt wording for `delivered`, skips store/admin mails for delivered orders, and skips the buyer email when `notify === false`. PayFast behaviour is unchanged.
- **`logistics.html`:**
  - the New Order form is rebuilt: a mode choice, HERE address picker, product search with store names and options, an auto delivery fee, a totals box, and a "what happens" line;
  - "Paid: …" now calls `manual-order.js`, so for a "deliver" order it sends the rider and the tracking email;
  - `saveOrder()` no longer inserts;
  - `isManualOrder()` accepts `m_payment_id` = order number.
- **Older ORD- orders** only get their payment columns set when paid (no emails, no rider, no double stock).
- **Also fixed:** the "keep the typed house number" regex in checkout.html, profile.html and seller-dashboard.html had lost its backslashes. It was `/^s*(d+…)<backspace>/`, which never matched.
- **Done after deploy (2026-11-17):** `handle_logistics_order` and `logistics_record_manual_payment` were dropped (migration `drop_old_manual_order_rpcs`).

**Files:** netlify/functions/manual-order.js (new), netlify/functions/lib/complete-order-payment.js, logistics.html, checkout.html, profile.html, seller-dashboard.html, docs/systems/manual-orders.md (new), docs/systems/ops-panels.md, docs/systems/finances.md, docs/plans/sql/13_drop_old_manual_order_rpcs.sql, CLAUDE.md.

**Where in the portal:** Logistics → New Order. Logistics → open an unpaid ORD- order → Paid: Cash / Card machine / EFT. See [docs/systems/manual-orders.md](systems/manual-orders.md).

---

## 2026-11-17: Finances page + admin/logistics money audit (built 2026-11-16, reviewed 2026-11-17)

**Reported:** the founder said admin and logistics had "inconsistencies, redundant and inaccurate stuff". She also asked for a Finances page that:
- takes each payment method and its fees into account,
- deducts them automatically,
- is editable (expenses, income, corrections),
- shows whether Umzila makes a profit.

Plan: `docs/plans/admin-logistics-audit-and-finances-plan.md` (the FOUNDER ANSWERS block at its top overrides the rest). The real contract is in `docs/plans/finances-contract-changes.md`. **Full prose: `docs/systems/finances.md`.**

**Root causes of the wrong figures:**
- **No money model.** Every screen summed `orders.total` or `orders.items` its own way:
  - admin dashboard "Total Revenue",
  - `admin-analytics.js` "Est. Revenue",
  - logistics Analytics, Stores and Today.
- **Those sums included things that are not Umzila's revenue or not sales at all:**
  - the share owed to stores,
  - delivery money,
  - the founder's test orders (a third of "revenue"),
  - unpaid `pending_payment` baskets (logistics Analytics filtered on `order_status`),
  - the enrolment fee.
- **Days were wrong:** they were UTC or device-clock days, not SAST.
- **Fees were ignored:** PayFast fees were never used, although every PayFast order carries them in `orders.pf_response`. Payments → Report only saw `payment_attempts`, which have existed only since the picker went on.
- **Manual sales had no store:** hand-entered `ORD-` lines have no `seller_id`, so about R5.8k of sales belonged to no store.
- **Wrong store badges:** logistics Stores checked `sellers.status === 'approved'`, a value that never exists, so every store showed "Pending".
- **Dead controls:**
  - logistics Edit order "Payment status" (`saveOrder` strips it) and "Order status" (`statusChanged` was never set),
  - admin "Change Password" (an alert), "Add Dummy User" and the JSON export,
  - "Stale unaccepted offers", which can never fill because the dispatcher expires offers itself.
- **Wrong counts:**
  - the house seller was counted as a store in "Active Sellers" and named in `get_ops_board` store lists,
  - the stock cards counted hidden products, services and house drinks,
  - "Carts w/ Items" was a lifetime count of stale guest rows.
- **Misleading delivery analytics:** "Avg delivery time" included closed-store and delivery-run waits, and "PIN completion rate" was really delivered ÷ (delivered + failed).

**Founder decisions built in:**
- Commission is a **mark-up**: per-product store price, else 9 %. It is not the 15 % in the seller-terms pitch.
- A store's own promo codes come out of the store's share; Umzila's codes are Umzila's cost.
- Manual orders are cash with no fee.
- No bulk test exclusion. Only the R5 Apple Pay test is excluded, with its R39.25 rider pay overridden to 0.
- Tips, delivery and priority are all Umzila revenue. Rider pay is not a cost while riders are staff ("Count rider pay as a cost" toggle, off).
- House drinks cost: small R15, 1.5 L R18, Appletiser R22, Liqui-Fruit R18.
- PayFast rates are editable (card, Apple Pay, Google Pay, Samsung Pay 3.2 % + R2; Capitec Pay and Instant EFT 2 %, min R2; all + VAT). The actual ITN fee always wins.
- No payout ledger. Payout fees are recorded as an expense category.

**Where it lives in the admin portal:**
- **Admin → Finances (💰, after Payments):**
  - period bar and "Include test orders" switch,
  - profit & loss waterfall,
  - insights,
  - breakdowns by payment method, by store, over time and for delivery,
  - Orders drill-down: per-order Test switch, refund, overrides, notes, remove correction,
  - Expenses & other income (one-off or monthly, optional store link). The Enspire R30 000 is added here by the founder.
  - Store prices, with the "missing" list and drinks costs,
  - Assumptions (mark-up, rider-pay toggle, who funds discounts, tips, fee-rate table with reset, categories),
  - CSV export.
- **Admin Dashboard:** "Money — this month" (order value, Umzila gross profit, net after costs, paid orders) and the two 30-day charts, all from `fin_summary`.
- **Admin → Intelligence → Sellers / Insights:** read `fin_store_breakdown` / `fin_summary`.
- **Admin → Delivery Analytics:** period picker; money per order from `fin_delivery_breakdown`; time to deliver = dispatched → delivered.
- **Other admin tabs:**
  - Deliveries: "Offers no rider took in time — today",
  - Manage Shops: Pending tab and house badge,
  - Payments → "Attempts report" (relabelled; it points to Finances),
  - Settings → a real Change Password.
- **Logistics:**
  - Analytics, Stores and Today KPIs read the staff RPCs,
  - Orders → a manual order → "Payment not recorded yet → Paid: Cash / Card machine / EFT",
  - New Order → "Paid by",
  - Settings shows the active `user_roles`.

**Database (live):**
- Migrations: `fin_schema`, `fin_rpcs_engine`, `fin_rpcs_engine_fix_discount_alias`, `fin_rpcs_engine_fix_manual_source`, `fin_rpcs_admin`, `fin_rpcs_staff`, `fin_audit_fixes_and_seeds`, `fin_rpcs_est_amount_after_discount`.
- Copies are in `docs/plans/sql/10_fin_schema.sql`, `11_fin_rpcs.sql` and `12_fin_audit_fixes_and_seeds.sql`; checks are in `fin_checks.sql`.
- **New table `finance_entries`:** expenses, income and per-order adjustments. Rows are voided, never deleted. Admin read through RLS; writes only through RPCs.
- **New `site_settings` key `finance`:**
  - admin-only: the public select policy is now `key <> 'finance'`,
  - validated by the `site_settings_finance_validate` trigger,
  - holds the assumptions plus the `store_prices` map (`<product_id>` or `<product_id>:<variant_id>`), which is written only by `fin_store_price_set`.
- **RPCs** (all SECURITY DEFINER, EXECUTE revoked from PUBLIC/anon, role check first):
  - one engine, `fin__order_lines`,
  - admin: `fin_order_lines`, `fin_summary`, `fin_entries_list`, `fin_entry_save`, `fin_entry_void`, `fin_set_excluded`, `fin_settings_get`, `fin_settings_save`, `fin_store_prices_list`, `fin_store_price_set`, `fin_delivery_breakdown`,
  - staff (admins + active logistics/admin `user_roles`): `fin_sales_by_period`, `fin_top_products`, `fin_store_breakdown`, `logistics_record_manual_payment`.
- **Changed functions:**
  - `get_ops_board`: store names leave out the house seller; manual lines are resolved through `products.seller_id`,
  - `get_site_traffic`: sources leave out orders excluded as tests.
- **Dropped (grepped first):**
  - the `"Logistics"` and `user_roles_backup` tables,
  - `delivery_analytics_summary_v` and `get_delivery_analytics_summary()`.
  - `discount_redemptions` is kept (it is still used). `route_profitability_v` / `get_route_profitability` are kept as the Delivery Analytics fallback.
- **Data:**
  - the R5 test is excluded, with rider pay 0,
  - four hand-entered delivered orders (ORD-790502, ORD-496470, ORD-631232, ORD-270760, R460) are recorded as paid in cash.

**Final review fixes (2026-11-17), where callers were written to the plan before the functions existed:**
- `admin.html` `finStoreBreakdown()` read `data.by_store`/`data.stores`, but the function returns `{rows}`. Intelligence → Sellers therefore always fell back to the browser figure. It now reads `data.rows`.
- `admin.html` `renderDeliveryMoney()`:
  - It read `totals.rider_pay_counted`, but the field is top-level. The "riders are staff" note never showed; it now does.
  - It read `totals.free_delivery_rider_pay`, but the real field is `rider_pay_on_free`.
- Fallback labels that said "once the Finances engine is live" now say the figures could not be loaded. The Visitors note no longer claims that test orders are counted (`get_site_traffic` now leaves them out).
- `logistics.html` Stores reads `fin_store_breakdown` by its real key, `rows`.
- `finances-admin.js`: a header comment named a function that doesn't exist.

**Files:** `finances-admin.js` (new), `admin.html`, `logistics.html`, `netlify/functions/admin-analytics.js`, `payments-admin.js`, `docs/systems/finances.md` (new), `docs/systems/ops-panels.md`, `CLAUDE.md`, plus the plan, contract, SQL copies and fixtures under `docs/plans/`. No PayFast function, checkout or ITN code was touched.

**Tested:**
- Every `fin_*` / `logistics_record_manual_payment` call in the five callers was checked against the live function signatures and live responses.
- The functions were run as an admin identity in read-only and rolled-back blocks. The all-time figures:
  - gross R9 724 = PayFast/total gross R9 829 − R100 enrolment − the R5 test,
  - fees R179.53 = R182.01 − R2.48 for the test,
  - the waterfall adds up exactly,
  - October = 16 paid orders, R2 075.05.
- Security:
  - as a non-staff authenticated user: `ADMIN_ONLY` / `STAFF_ONLY`,
  - anon and authenticated read `home,payments,timeslots` but not `finance`; admins can still update `home/payments/timeslots`,
  - a guest `pending_payment` insert as anon still works (rolled back),
  - `logistics_record_manual_payment` on a throw-away ORD order works: paid, cash, no delivery created; a second call gives `ALREADY_PAID` (rolled back).
- `node --check` passes on the changed JS, and every inline script in admin/logistics/checkout parses.
- Under `netlify dev` at 390 px, admin.html (redirects to login), logistics.html and checkout.html load without new console errors.

**Untested:**
- Anything behind a real login in the browser: the Finances page UI and dashboard cards against live data, the Change Password flow, the logistics record-payment buttons, and the New Order "Paid by" insert. No auth users were created.
- Adding and voiding real entries from the UI.
- CSV export in a browser.

---

## 2026-11-16: Fix — guest orders failed with "Failed to create order"

**Reported:** the founder turned the payment picker on and every Pay press said "Failed to create order". **Root cause:** the review fix `orders_payment_columns_guard` (BEFORE INSERT on orders, migration pp_payment_picker_review_fixes) ran as the caller and called `timeslot_is_staff()`, which `anon` is not allowed to execute — so every GUEST order insert was refused (PostgREST 401 / 42501), picker on or off. Signed-in buyers were not affected. Live for ~12 h; only the founder's two test presses hit it (no customer orders in that window). **Fix:** the guard is now SECURITY DEFINER (migration `fix_orders_payment_columns_guard_definer`, copy docs/plans/sql/9_…). Tested as anon in a rolled-back block: insert succeeds, a client-sent payment_flag is still nulled. **Gotcha for next time:** a SECURITY INVOKER trigger function runs with the inserting role's rights — any helper it calls must be executable by anon/authenticated, or make the trigger SECURITY DEFINER.

---

## 2026-11-15: Payment method picker + one-page checkout (picker built behind the "Payment picker on" switch — OFF)

**Follow-up (2026-11-16, founder):** the "Cancel for a full refund until <cut-off>" reassurance line under the Pay button was removed (checkout.html). Guest email stays required. A customer whose order is moved to a later run is still offered a refund in the run-changed email / success page.

**Why:** the founder's payment method picker brief (2026-11-14, rules P1–P18) and the checkout redesign mockups. Buyers used to press Pay, land on PayFast and hunt for their method; the checkout itself was two "pages" plus a separate pay panel with vague errors. Plan: `docs/plans/payment-picker-checkout-plan.md` (§0 FOUNDER DECISIONS override the brief and the mockups). Full prose: **`docs/systems/payment-picker.md`**. Built by four workstreams (A database + server, B checkout.html, C admin, D success/cancel pages + docs + QA), reviewed and fixed the same day.

**State today:** the one-page checkout is the **new default** (no switch of its own — rollback = redeploy the previous commit). The picker is **inert**: `site_settings` key `payments` → `enabled: false`. With it off, checkout renders today's payment panel and calls `generate-payfast-signature` directly (its response body was snapshot-tested byte for byte), `begin-payment` refuses with `PICKER_OFF`, the ITN skips the server confirmation and the flags, and no `payment_attempts` rows are written.

**Where it lives in the admin portal:** **Admin → Payments** (`payments-admin.js`, sidebar after Delivery Pricing): *Payment options* (master switch "Payment picker on" with a confirm, the option list in checkout order with ▲/▼ reorder, on/off per option, Edit name / line under the name / who sees it, "+ Add option" from PayFast's documented code list or the catch-all, "Mark no answer after" minutes, "Double-check every payment with PayFast"), *Flagged orders* ("Paid twice" with both payments side by side and refund steps, "Amount differs", Mark resolved with a note, every attempt per order), *Report* (per option for a date range: started, paid, share paid, total paid, PayFast fees; paid orders with paid-with / fee / net; CSV). The Dashboard shows "Payments: N flagged" when any are open.

**Checkout (`checkout.html`, one page, four steps):** 1 Your details (sign-in card, email — still required for guests: receipt + tracking link — first name + surname, phone), 2 Deliver to (street address with HERE suggestions, "Flat, res or block" prefixed into `delivery_address`, city/postal/province as one grey line that opens only when missing, note for rider = the existing `#orderNotes`, zone notice / notify-me, priority toggle, service banner and blockers), 3 Delivery time (the timeslot picker; hidden when timeslots don't apply — then the ETA strip sits in step 2), 4 How do you want to pay? (the picker when on; today's saved-card / new-card panel when off; the code box always open under it; marketing opt-in). A step's number turns into a tick when complete; finished steps fold to a summary line with Change. Mobile: folded order summary at the top, fixed pay dock at the bottom (dispatch line "Tomorrow, dispatched by 12:00", "You save R…", total, the error line, Pay, terms line, reassurance lines). Desktop ≥ 769 px: steps left, sticky summary card right. The Pay button names the amount and method ("Pay R210 with Capitec Pay", "with card", "with <card nickname>", "on PayFast", "Complete order" for R0) and is **never greyed out**: pressing it with something missing opens that step, outlines the field red with the reason under it and the dock says exactly what to add. Every pre-existing behaviour was kept and mapped to its new home (plan §6.1): guest checkout and sign-in at checkout, multi-use-code sign-in panel, specials struck out, house add-ons, priority, service-zone blocking + notify-me, closed-store rules, services/bookings/vouchers/digital, R0 via `complete-zero-total-order`, `?store=` and Buy Now, timeslot picker + `TIMESLOT_CLOSED` retry (now `handleTimeslotRefusal`), Terms on Pay, mystery gift, input-guard, presence/source, saved address geo, tips, saved cards + "Save this card". Shipping info is re-read on every Pay press (it used to be read on the first press only).

**Picker, end to end (switch on):** checkout reads `site_settings.payments` (anon-readable) and shows the active options allowed on this device (`deviceClass()`: Apple Pay only on Apple devices that pass `ApplePaySession.canMakePayments()`, Google Pay on Android / Samsung Internet, Samsung Pay on Samsung Internet), in admin order; nothing preselected for a first-timer; a returning buyer's last *paid* option preselected ("Last used") — accounts via `my_last_payment_option()` (derived from paid attempts, no profile column), guests via `localStorage umz_pay_option`. Card expands the saved cards + "Add a new card" (save switch + nickname) inside the row. Pay → `POST /.netlify/functions/begin-payment { m_payment_id, option_key, payment_method_id?, device, payload }` (an option **key**, never a PayFast code): the server checks the switch, the option (active, known code — `OPTION_UNAVAILABLE` otherwise, no silent fallback), the order, the Bearer identity, re-runs the delivery-run rule for a reused order (`payment_order_recheck`, P18), blocks a double tap (`payment_attempt_start` locks the order row, 8 s), writes one `payment_attempts` row, then either runs the unchanged `charge-payfast-token.handler` in-process (saved card; the attempt is marked paid from its 200) or runs `generate-payfast-signature.handler` in-process with `trustedPaymentMethod` (the option's code; nothing for "More ways to pay") and `trustedAttemptId` (→ `custom_str3`), appends `&attempt=` to `cancel_url`, and returns the signed params for the browser to post. `subscription_type=2` ("Save this card") is only ever sent for Card → new card. Cancel on PayFast returns to `checkout.html?pf=cancel&m_payment_id=…&attempt=…[&store=…][&buynow=1]`: the attempt is marked cancelled (`payment_attempt_cancelled`), "Payment not completed. Try again or choose another way to pay." shows, the option and run are restored, and the next Pay **reuses the same pending order** when its fingerprint (`sessionStorage umz_pending_order`: lines, total, code, contact, address, run, tip, priority, save-card) still matches (P11). `checkout-cancel.html` only forwards old checkout cancels to that URL and still shows its card for seller-enrolment cancels. `checkout-success.html` shows "Paid R210 with Capitec Pay" from `order-status.paidWith`, clears `umz_pending_order` once paid and keeps `umz_pay_option` only when paid.

**PayFast functions (additive only, picker-off paths byte-identical):** `generate-payfast-signature.js` — `payment_method` comes only from `event.trustedPaymentMethod`, is signed **after `confirmation_address` and before `subscription_type`** (PayFast's section order: Transaction options → Set payment method → Recurring billing), is left out entirely when empty, and is deleted from the JSON response when empty; `custom_str3` may carry the trusted attempt id. `payfast-itn.js` — while the picker is on, PayFast's `/eng/query/validate` server confirmation runs (explicit `INVALID` stops completion and marks the attempt failed; a timeout continues on the passphrase signature); a `CANCELLED` ITN marks its attempt cancelled; the valid-host IP check is deliberately not added (plan §4.4). `lib/complete-order-payment.js` — orders are still matched by `m_payment_id`; the attempt is confirmed from `custom_str3` with `pf_payment_id`, gross, fee (stored positive — PayFast sends "-5.70") and net, and `orders.payment_option_key / payment_method_code` are stamped; picker on: a second COMPLETE with a **different** `pf_payment_id` on a paid order = `orders.payment_flag 'paid_twice'` (first payment kept, the extra one stored on a `paid_twice` attempt row, never re-confirmed), a gross that differs from `orders.total` by more than 1c = `'amount_mismatch'` (flagged, still completed — `orders.total` is browser-written and editable; live data already had legitimate differences), R0 orders get `payment_method_code 'zero'`; a repeat of the same ITN changes nothing, as before. `lib/timeslots.js runTick()` — `expirePaymentAttempts()` marks `started` attempts older than `no_answer_minutes` (30) `no_answer` every minute, timeslots on or off; a late success still confirms. `order-status.js` — `paidWith: { option_key, name, amount_gross } | null`.

**Database** (migrations `pp_payment_picker_schema`, `pp_payment_picker_rpcs`, `pp_payment_picker_review_fixes`; copies `docs/plans/sql/6_pp_…`, `7_pp_…`, `8_pp_…`): `site_settings` key `payments` `{ enabled, no_answer_minutes, itn_validate, options[{key, name, description, code|null, active, position, device|null}] }` seeded with Card cc, Capitec Pay cp, Instant EFT ef, Apple Pay ap (apple), Google Pay gp (android), Samsung Pay sp (samsung, off), More ways to pay (no code), validated by the `site_settings_payments_validate` trigger (`PAYMENTS_INVALID` + a readable detail); new table **`payment_attempts`** (one row per Pay press: order, option key, PayFast code, kind redirect/saved_card/zero, saved card id, amount, status started/paid/cancelled/failed/no_answer/paid_twice/refunded, times, `pf_payment_id`, gross/fee/net, device, note — staff read via RLS, writes only by the service role and SECURITY DEFINER RPCs); `orders.payment_option_key, payment_method_code, payment_flag ('paid_twice'|'amount_mismatch'), payment_flag_attempt_id, payment_flag_resolved_at` (fee/net per order stay in `orders.pf_response` — no copy). RPCs: `my_last_payment_option()`, `payment_attempt_cancelled(uuid, text)` (anon + authenticated), `payment_order_recheck(uuid)` and `payment_attempt_start(…)` (service role only), `admin_payment_report(from, to)` → `{from, to, rows[], totals}`, `admin_payment_flagged()`, `admin_payment_resolve_flag(order, note)`, `admin_paid_orders(from, to, limit)`, `admin_payment_attempts(order)` (admins; `ADMIN_ONLY` 42501 otherwise; EXECUTE revoked from PUBLIC first). Contract notes from the build: `docs/plans/payment-picker-contract-changes.md`.

**Final review (same day) — found and fixed:** (1) a buyer's own INSERT into `orders` (the anon/authenticated insert policies have no column limits) could pre-set `payment_flag = 'paid_twice'` or a made-up `payment_option_key` and so appear in Admin → Flagged orders — new BEFORE INSERT trigger `orders_payment_columns_guard` nulls the five payment columns for client roles (migration `pp_payment_picker_review_fixes`); (2) when the switch is on but no option is usable on the device, checkout's single "Pay on PayFast" fallback pays through the direct signer, which never runs `payment_order_recheck` — a reused pending order would have skipped the delivery-run rule after a cut-off, so that path now always inserts a fresh order (the insert trigger re-checks the run). Checked and OK: B↔A `begin-payment` request/response/error codes, C↔A RPC shapes (report object, flagged `extra`, attempts rows), D↔B storage keys; the signer's picker-off JSON body equals the pre-change snapshot; `payment_method` position; the ITN duplicate / paid-twice / INVALID / network paths; every element id checkout's script references exists in the new markup; no function from the pre-revamp page was removed; RLS/grants on `payment_attempts` and every new RPC; 16/16 node tests; `node --check` on every function. Rendered at 390 px on `netlify dev` against the live project: layout, dock, step ticks, picker rows (the switch was on for two minutes in the database — safe because production code does not read the key yet — then off again; no attempt rows were written), "Choose how you want to pay" with nothing selected and **no order created**, Capitec / Card labels, the Card row's sub-picker. No console errors (only the expected 405s from the warm-up GETs).

**Not tested (needs the founder — plan §11):** a real PayFast redirect per method (sandbox: a payment with `payment_method` set must load without a "signature mismatch" page; live: one small payment per method, then a refund); a real cancel return from PayFast; sign-in at checkout, `?store=`, Buy Now, service-only / R0, the closed-store popup, notify-me and priority were checked by code (functions and ids unchanged) but not clicked through on the new page; Admin → Payments was reviewed against the RPC shapes but not driven in a browser. **Deploy previews and production share one Supabase project, so the switch is global** (see the systems doc's gotchas): run picker-on QA (`docs/qa-payment-picker.e2e.js`) on a preview *before* this code reaches main, switch it off again, merge, watch two days of orders, do the live per-method tests, then switch on at a quiet time.

**Files:** checkout.html, checkout-success.html, checkout-cancel.html, admin.html, payments-admin.js (new), netlify/functions/begin-payment.js (new), generate-payfast-signature.js, payfast-itn.js, lib/complete-order-payment.js, lib/timeslots.js, order-status.js, docs/plans/sql/{6,7,8}_pp_*.sql, docs/plans/payment-picker-checkout-plan.md, docs/plans/payment-picker-contract-changes.md, docs/systems/payment-picker.md, docs/qa-payment-picker.e2e.js, CLAUDE.md.

---

## 2026-11-15: No more "Mark Ready"; riders get run trips 30 min early; customers promised a dispatch time only; priority ladder kept in runs

**Why (founder, after reading the timeslots build):** (1) stores are quick and semi-formal — the Mark Ready button only held riders back whenever someone forgot to tap it; (2) for a 12:00 run riders only heard about orders when stores tapped Mark Ready (from 11:45), too late to be at the store by 12:00; (3) "things happen" on the road, so customers must not be promised an arrival window — only that the order is dispatched by the run's start; (4) the timeslots build had forced priority orders strictly first among same-run orders, which broke the rule that a priority order slips back a little (max 8 min) when going to it first would slow everyone else.

**What changed:**
- **No Mark Ready, for every order (live as soon as deployed, not behind the timeslots switch).** The seller dashboard no longer has the button; it shows "Prepare now" (or "Do not prepare yet" before a run's cut-off) and the rider's status. The server releases every paid order's delivery to riders by itself: `lib/batch-dispatch.js releaseOrderDelivery()` from the after-paid hook (`timeslotAfterPaid` in `complete-order-payment.js`, release only so the PayFast path never waits on route planning) and `releasePendingDeliveries()` at the start of every sweep (rider heartbeat every 30 s, offer answers, and `timeslot-tick` every minute — which now sweeps even with timeslots off). A delivery whose goods store is closed (`order_closed_store`) waits until it opens. Staff screens: PENDING reads "Preparing", flagged "Not sent to riders" after 5 min.
- **Rider notice.** Run deliveries are released at `slot_window_start − rider_notice_minutes` (default 30 → 11:30 for 12:00) instead of at the cut-off; later payments (until cut-off + grace) are added onto those trips. New setting **Admin → Delivery → Delivery Times → Settings → "Tell riders (minutes before)"**. The rider app shows **"Be at the store by 12:00"** on the offer and the pickup stop (`get_driver_board` `collect_by`). Stores still start preparing at the cut-off.
- **Customer wording = dispatch time.** Checkout picker / Pay button ("Pay R142 · Today, dispatched by 12:00"), success page, tracking, home widget, profile badge, confirmation email ("Order confirmed — dispatched today by 12:00 — …") and the run-changed / running-late emails no longer mention a window end or arrival time. Store/admin emails keep the full window. Helper: `timeslot-mail.js dispatchLabel()`.
- **Priority in run mode:** the strict "priority run-mates first" filter is removed; the normal rule applies (as early as possible, may slip back up to 8 min for a faster trip). No "must arrive by the window end" rule was added, by decision.

**Tested:** rider-notice hold boundaries with a stubbed client (held at 11:29:59, released at 11:30:00, 45-min setting, switch off = no run); Fable's dispatch suite (14 pass; the 2 "held until cut-off" cases now fail by design because release moved to 11:30); `node --check` on every changed function; inline scripts parse; `complete-order-payment` loads. **Not tested end to end:** auto-release with a live rider online (watch the first orders after deploy: they should show "Finding a rider" within ~30 s of payment without anyone at the store tapping anything).

**Files:** seller-dashboard.html, logistics.html, admin.html, timeslots-admin.js, checkout.html, checkout-success.html, track.html, index.html, profile.html, netlify/functions/lib/{batch-dispatch,dispatch,route-insertion,timeslots,timeslot-mail,complete-order-payment}.js, CLAUDE.md, docs/systems/{delivery-timeslots,ops-panels}.md. Database: migration `timeslots_rider_notice_collect_by` (copy: docs/plans/sql/5_timeslots_rider_notice_collect_by.sql).

---

## 2026-11-14: Delivery timeslots — customers choose a delivery window; whole system built behind a master switch (OFF)

**Why:** the site told buyers "a driver is on it" the moment they paid, which was not true (one car, deliveries took over an hour). The founder's brief (delivery timeslots developer brief, 2026-11-14) replaces that with one promise that is always true: order before the cut-off and it arrives inside the window you chose. Plan: `docs/plans/delivery-timeslots-plan.md` (its FOUNDER DECISIONS block overrides the rest). Full prose: **`docs/systems/delivery-timeslots.md`**.

**State today:** everything is live in the database and code but **inert** — `site_settings` key `timeslots` has `enabled: false`. With the switch off every page, trigger, email and job behaves exactly as before (verified: triggers return the row untouched and null any client-sent slot columns; `timeslot_runs_for_cart` returns `{enabled:false}` so checkout renders the old ETA strip / priority card / closed-store popup; the tick exits after one settings read; `order-status.run` is null; tracking columns are null so every page falls through to today's wording).

**Where it lives in the admin portal:** **Admin → Delivery → Delivery Times** (`timeslots-admin.js`): the master switch (with confirm), slots (add/edit/on-off/delete with `SLOT_OVERLAP` / `SLOT_HAS_PAID_ORDERS` messages), settings (cut-off minutes, payment grace, days ahead, busy alert at), skip one run / pause a date, the "affected paid orders" warning with Move / Mark for refund (single or all), the run sheet for today + tomorrow (state, paid count, busy mark, orders per store with phone/address/items, needs-attention first, "Running late" per run), "Run cut-off job now", and the Alert emails list (`admin_alert_emails`, falls back to env `ADMIN_EMAILS` only when empty).

**How it works (one paragraph):** `timeslot_open_runs(seller_ids, at)` in Postgres is the single rule for "which runs can this cart order for at time T" (states off/paused/skipped/closed/store_closed/full/open; cut-off = window start − cutoff_minutes, exactly the cut-off moment is closed; stores with no `seller_availability` rows count as always open). Checkout's picker reads it through `timeslot_runs_for_cart`; the Pay tap is the existing browser insert into `orders`, which the BEFORE INSERT trigger checks atomically (`TIMESLOT_REQUIRED` / `TIMESLOT_CLOSED` + DETAIL json with the next open run) and stamps `slot_window_start/end` + `slot_pay_pressed_at` server-side. When `complete-order-payment.js` marks the order paid, the BEFORE UPDATE trigger applies R11/R12/R13 (stays in the run incl. grace; else moves to the next open run with a `delivery_run_moves` row; else `slot_needs_attention`) — the WHEN clause makes a duplicate PayFast ITN a no-op and no PayFast function was edited. A once-a-minute Netlify job (`timeslot-tick.js`) sends the cut-off summaries (one per store per run, claim-first), grace "Add to the run" messages, run-changed / needs-attention emails and busy alerts, each idempotent. Dispatch holds a run's deliveries until the cut-off and plans same-run orders onto one trip ("run mode"). Priority delivery is kept ("Delivered first in your delivery window"), per the founder.

**Workstreams / files:**
- A (DB + server): migrations `delivery_timeslots_schema`, `delivery_timeslots_rules`, `delivery_timeslots_reads`, and the review's `delivery_timeslots_review_fixes` (SQL copies in `docs/plans/sql/`); tables `delivery_slots`, `delivery_slot_exceptions`, `delivery_runs`, `delivery_run_moves`, `admin_alert_emails`; `orders.slot_*` columns; triggers `trg_timeslot_guard_insert/_update/_on_paid`; RPCs `timeslot_runs_for_cart`, `timeslot_public_config`, `get_run_sheet`, `admin_affected_orders`, `admin_runs_for_order`, `admin_move_order_run`; `get_delivery_tracking` + `get_ops_board` gained slot fields; `netlify/functions/lib/timeslots.js`, `timeslot-tick.js` (scheduled `* * * * *` in `netlify.toml`), `timeslot-admin.js` (tick / mark_refund / running_late), `order-status.js` (`run` object).
- B (checkout): `checkout.html` — picker in place of the ETA strip, server-anchored countdowns (RPC `server_now` + `performance.now()`, never the device clock), Pay label "Pay R142 · Today 12:00 to 13:00", Pay disabled when nothing is open, `slot_id`/`slot_run_date` on the insert, `TIMESLOT_CLOSED` handling (message, next run selected, buyer must press Pay again), closed-store popup skipped, priority copy swapped.
- C (admin): `admin.html` shell + `timeslots-admin.js` (see above).
- D (stores, emails, wording): `seller-dashboard.html` (orders grouped by run, "Do not prepare yet" → "Prepare now", Mark Ready hidden before the cut-off, run summary card from `seller_notifications` `run_summary`/`run_addition`); `netlify/functions/lib/timeslot-mail.js` (10 pure email builders); `lib/complete-order-payment.js` (additive: window in the confirmation subject + first line, closed-store note suppressed for slot orders, guarded `timeslotAfterPaid` hook); `checkout-success.html`, `track.html`, `index.html` widget, `profile.html` badge (Confirmed / Preparing / Out for delivery / Delivered wording for slot orders only).
- E (dispatch): `lib/dispatch.js` (`getRunInfo`/`isHeldForRun`/`getRunKeys`, `waiting_for_run`), `lib/batch-dispatch.js` (gate on every offer path, held deliveries don't starve the sweep, run-mates wait for a pending fresh-trip offer), `lib/route-insertion.js` (run mode: no 8-min / 60-min protection among same-run orders, priority run-mates first, 5-order cap unchanged). Also documented in `docs/systems/ops-panels.md`.

**Security fix found in the final review (pre-existing, not timeslot-specific):** the RLS policy "Users can update their own orders" had no column limits, so a signed-in buyer could PATCH their own order to `order_status='paid'` (the existing `trg_sync_payment_status` then set `payment_status='paid'`, and `create_delivery_on_payment` / `populate_order_items_on_payment` fired — the store would see and prepare an unpaid order; no email is sent because Node is not involved) or edit `total`/`items`/`shipping_cost` before paying. Anon could not (no update policy). Fix: BEFORE UPDATE trigger `orders_client_update_guard` (SECURITY INVOKER so it only bites DIRECT anon/authenticated writes; SECURITY DEFINER RPCs such as `claim_order_with_token` / `claim_my_email_orders` / `admin_move_order_run`, triggers and the service role are untouched; staff per `timeslot_is_staff()` exempt): customers may change only `order_status` (to Pending/Packaging/Fulfilled/Delivered/Returned, never from `pending_payment`) and `notes`; anything else raises `ORDER_COLUMNS_LOCKED` / `ORDER_STATUS_LOCKED` (42501). Every existing client write (profile Delivered/Returned + notes, checkout-success notes, seller-dashboard statuses) still works — tested. The customer DELETE policy was also narrowed to unpaid `pending_payment` rows (no client code deletes orders). Review also: internal helpers (`timeslot_settings/_enabled/_cutoff_at`) taken off the REST surface; `timeslot_guard_insert` treats a NULL `order_status` as "not a checkout order"; `loadRunOrders` leaves needs-attention orders out of store summaries / running-late mails; `complete-order-payment.js` loads the timeslot wording lib in a try (a broken lib can never block a PayFast completion); checkout handles `TIMESLOT_REQUIRED` even if the run list failed to load; mark-refund toast says when the delivery could not be cancelled.

**Tested (time-injected SQL in rolled-back DO blocks, no rows left behind):** 11:44 / 11:45:00 / 11:46 / 17:50 / 23:59 run lists; refusal at 11:46 with `next_open`; missing slot → `TIMESLOT_REQUIRED`; services-only passes; pressed 11:44 paid 11:48 stays (no move row); paid 11:52 → 14:00 with one move row; the same paid update twice adds nothing; last run + past grace + days_ahead 0 → needs attention; 21 paid orders accepted (no limit); store closing 17:30 → 18:00 `store_closed`; cut-off change / sent summary never reopens; slot edit keeps the sold window; overlap refused; skip/pause states; anon cannot forge or later change slot columns; switch off → slot columns nulled, no error; the new orders guard (above). `node --check` on every JS file and every inline script of the edited pages; mail builders smoke-run.
**Not tested yet (needs the deploy preview + PayFast sandbox with the switch on there):** the real browser flow end to end (picker → Pay → ITN → confirmation email), the tick job sending real emails (summary once per store, grace add, run-changed, busy at the 6th), dispatch hold/run mode with a real rider, the admin screens against live data, device-clock test. See the pre-switch-on checklist in `docs/systems/delivery-timeslots.md`.

---

## 2026-11-14: Store promos, home curation, drinks screen and spin gifts are now run from the admin portal

**Why:** new standing rule in CLAUDE.md ("Admin-manageable by default"): anything built must be runnable by the admin in the portal, not by editing code. Four things were hardcoded lists that only a code change could update.

**What moved where:**
- **Store promo pop-ups** (were `shop.html STORE_PROMOS` + `claim-store-promo.js PROMOS`, kept in sync by hand) → new table `public.store_promos`. **Admin → Marketing → Store promo pop-ups**: create/edit/switch off, pick excluded items, see codes given/used. `get-store.js` returns the running promo; `shop.html` builds the pop-up from it (end-date label worked out in SAST, "next N orders" from max_orders); `claim-store-promo.js` reads the same row. Trigger `store_promos_guard`: no two active promos overlapping on one store, and store/end time/prefix lock once codes exist (codes are matched to a promo by seller + prefix + expires_at). `store_promo_stats()` (admins only) counts codes. The two old promos (both ended) were copied in for history.
- **Home curation** (was `script.js HOME_CURATION` + hero slides + row titles in index.html) → `public.site_settings` key `home` (new small key→jsonb table for public, non-secret settings; everyone can read, admins write). **Admin → Home Page** (new tab): banner slides (upload/reorder/link), star row stores + texts, experience store + texts, "goes with your plate" categories + texts, per-store boost. Served with the catalogue by `get-catalog.js` (`home`), applied by `script.js applyHomeSettings()` (direct read if the catalogue failed; the old values stay as the stand-in so nothing flashes).
- **Drinks before checkout** (was `shop.html ADDON_STORES`; lib/spin.js had its own copy `WORKSHOP`) → `sellers.offer_house_addons` (admin-only via `sellers_guard_admin_columns`). **Admin → Home Page → Drinks before checkout** (checkboxes, save instantly). The free-drink spin gift links to these stores.
- **Spin & Win gifts** (were `lib/spin.js GIFTS` + `spin.html GIFTS`, with the code shapes hardcoded per gift) → `public.spin_gifts`. **Admin → Spin & Win → Gifts on the wheel**: add/edit (emoji, wheel label, title, description, % / R off / free drink, min order, max discount, order) and switch on/off via `spin-admin.js save_gift`. `spin_schedule.gift_kind` is now a foreign key to it; `claim_spin_gift()` skips switched-off gifts. spin.html draws the wheel from the table (stand-in until it loads). The 4 existing gifts were copied in with identical behaviour.

**Tested locally (netlify dev):** get-store/get-catalog return the new data; a 15-minute test promo on the Umzila Store page showed the pop-up from the DB, claim/same-code-again/status worked, overlap + locked-field changes were blocked by the trigger (test promo switched off and its code disabled afterwards — both had expired by 15:27 SAST the same day). Home page renders identically from the settings and responds to changed settings (rows, hidden experience row, rebuilt slides/dots). Spin wheel loads its 8 slices from spin_gifts. codeRowFor/useUrlFor unit-checked with a stub: same codes as before. No console errors. **Not clicked through:** the three admin screens themselves (needs an admin login; creating a temporary admin account on the live database was not allowed) — check them once in admin.html.

**Files:** admin.html, shop.html, script.js, index.html, spin.html, netlify/functions/{claim-store-promo,get-store,get-catalog,spin-admin,spin-play,send-spin-emails}.js, netlify/functions/lib/spin.js, CLAUDE.md, docs/systems/{house-addons,spin-wheel-spec}.md. Database: migrations `admin_managed_home_promos_addons_spin_gifts`, `store_promos_guard`, `store_promo_stats`.

---

## 2026-10-16: Specials show as a discount at checkout

**Reported:** an item on special (Isiqalo SPECIAL, R250 → R150) looked like a plain R150 at checkout, and the store's 10% promo code deliberately doesn't cover it, so the buyer saw no discount at all.
**Change:** checkout.html refreshCartItemsFromProducts stores `was_price` (products.price when sale + a lower sale_price). The line shows the normal price struck out. The summary shows the subtotal at normal prices, struck with the "Discount added" tag, a red "Special price −R…" line (#saleRow) and the struck before-total. Display only: charged prices are unchanged (validate-cart is still the authority), and was_price is carried over when validate-cart replaces the cart.
**Files:** checkout.html

---

## 2026-10-15: Removed drink came back at checkout; checkout stuck on a blank loading screen

**Reported:** on Isiqalo's page a drink was removed from the cart, "No thanks" on the drinks screen, yet checkout still showed the drink with no way to remove it. And checkout took long to appear, showing nothing while it loaded.

**Root causes:**
- **The account's saved cart went stale.** Store pages save the cart to the phone (`ss_cart`) at once and to the account's `carts` row in the background. Leaving for checkout straight away can cancel that background save, so the row kept the drink. Checkout (signed in) then either loaded that row (`loadCart` server path) or merged it into the phone's cart (`syncCartOnLogin` only ever adds lines). Either way the removed drink came back, and checkout saved it back to the account.
- **No remove button at checkout.** The order summary only listed lines.
- **Blank loading screen.** Before showing anything, checkout checked the saved code (`ss_coupon`) and the mystery-gift code with `validate-cart` (often a cold start), one after another, and again after sign-in.

**Fix:**
- `shop.html`: `saveCart()` keeps the latest save (`cartSaving`). "Check out" and the drinks screen's "No thanks / Continue" go through `goCheckout()`, which waits for it (max 2.5 s) before leaving.
- `checkout.html`:
  - A non-empty phone cart is the source when you arrive signed in. The account row is only read when the phone has no items, and is then brought up to date (`saveCartToServer`).
  - The merge runs only for a sign-in made on the checkout page (`state.arrivedSignedIn`).
  - An empty phone cart never overwrites a saved row that has items.
  - Product lines (incl. house drinks) get a × in the order summary that removes them from checkout, the phone cart and the account, then re-prices (code re-checked). Services and bookings still change on their store page.
  - The page shows as soon as cart + sign-in are known. Code checks run afterwards in the background; Pay re-validates server-side as before.
- Tested locally (signed-in test account, deleted afterwards): slow-save remove → checkout shows no drink; stale saved row ignored and corrected; × updates total, phone and account; empty phone cart keeps the saved items; checkout shows in about 1.3 s with saved codes.

Files: `shop.html`, `checkout.html`.

---


## 2026-10-15: Invites merged into Spin & Win, admin Spin tab, new footer, sell-on-Umzila rework, stuck orders, guest baskets

**1. "Share with friends" (home banner) was broken and could be abused. Now it's "Give a friend a spin".**
- **Was broken:**
  - `process-referral.js` needed no account. Anyone could call it with made-up emails and get a new R40 code each time (reproduced live: 2 calls, 2 codes).
  - The R40 codes weren't locked to anyone, so a stranger could use one as a guest.
  - The reward fired at sign-up: no order needed, email not even confirmed.
  - The friend never saw the 15% offer; guest checkouts ignored the referral; "Copy code" copied a code that couldn't be typed anywhere.
  - The emails linked to `/shop.html` and promised a link on the profile page, which doesn't exist.
- **Now:** one referral system, the spin one (spec §11).
  - Every customer has a personal `umzila.store/spin?ref=<code>`, held in `spins` as a `kind='share'` row (no gift). It comes from `lib/spin.js shareCodeFor()`: one link per person, and a spin reuses it.
  - Signed in: the banner shows the link (`spin-identify` mode `share`). Signed out: it goes to `/spin?share=1`, which identifies them and scrolls to their link. The "needs an order" screen also offers it.
  - The friend gets a first-order spin gift. The sharer gets R20 (over R60, sign-in, email-locked) only after the friend's first paid order with their code, max 5 a month (`send-spin-emails.js`).
  - `send-spin-emails.js` used to mark the reward as given even when its email failed. It now stores the code first and retries just the email on later runs, never making a second code.
  - The 26 old `profiles.referral_code` codes were copied into share rows (lower-case). Old `/?ref=CODE` links redirect to `/spin?ref=CODE`.
- **Removed:**
  - `process-referral.js` and `send-referral-email.js` (unused);
  - the `referral_tracking` table (only test rows) and its update in `complete-order-payment.js`;
  - `profiles.referral_code` and `profiles.referred_by`;
  - the sign-up modal's hidden referral field and `pending_referral`.

  The 6 test codes from reproducing the bug were deleted. No real unused R40 codes existed (the only real one had expired).

**2. Admin "Spin & Win" tab** (Growth group, on `spin-admin.js`):
- the gift being given right now;
- default gift;
- add slot (SAST start, minutes, max winners, overlap warning) and cancel slot;
- results (spins, used, conversion, order value, discount, friend rewards);
- latest spins.

Tested live with a temporary admin, which was removed afterwards.

**3. Home footer rebuilt** (`.site-footer` in style.css; about.html keeps its own).
- **What was wrong:** dead `#` links (Returns, socials), emoji social icons, © 2025, a navy logo on navy.
- **Now:**
  - brand + WhatsApp/Email pills;
  - "Specials in your inbox" with inline messages (no browser `alert()`s; it no longer reports success without saving);
  - link columns: Eat & shop (`#section=` links using the See-more handler), Stores, Help (orders/tracking, spin, returns), Umzila (about, terms, privacy);
  - © year from JS, "Secure card payments by PayFast".
- `about.html#terms`, `#privacy` and `#returns` now open the right modal.

No Umzila social accounts were found, so no social links. Add them when you have them.

**4. Sell on Umzila rebuilt** for how Umzila works now.
- **Pitch:**
  - Before: R100 fee, "no commission, keep 100%".
  - Now: free to join while free spots last, 15% per sale (matches seller-terms §24 and approve-seller's free slots), riders collect, store page at umzila.store/<slug>, and the 4 steps of what happens next.
- **Questions:** name, business, email, WhatsApp, what you sell (chips), where you're based, about the business, Instagram, terms. Dropped "delivery method" and "price range"; old rows still show them in admin as "(old form)".
- **Form behaviour:** the draft is kept while they read the terms, errors clear as you type, and the Instagram handle is cleaned so admin's link works.
- **Admin side:** the notify email and admin detail now show category, location, about and Instagram.
- **`seller_applications` RLS:**
  - Before: every signed-in user could read every application (names, emails, phones).
  - Admin "Reject" updated the row from the browser, which no policy allowed, so it silently did nothing.
  - Anyone could insert an application already marked `approved`.
  - Now: admins read and update everything; an applicant reads only their own row by `my_verified_email()`; public inserts must be `status='pending'`.

**5. Logistics "pending for no reason" + test orders.**
- **Cause:** 10 old checkout orders (Mar–Jul) were left at `order_status='paid'` with no `deliveries` row. They're from before the network existed, or tests from the founder's account with no PayFast ID. `orderState()` correctly showed them as "New — needs packing".
- **Cleanup:** 17 test orders deleted with their deliveries, routes, rider-pay rows, events, offers, feedback and logs (founder-approved list):
  - those 10;
  - the three R5 "Delivery test item" orders;
  - 4 test seller-fee / no-item rows.

  Every `ORD-…` manual order was kept. Nothing is stuck in logistics now.

**6. Seller dashboard: manual and cash orders no longer sit in New orders.**
- **Cause:** for an order without a delivery row, `isPastOrder()` only counted the seller's own item rows (delivered + buyer-confirmed). That never happens for orders logistics enters by hand.
- **Fix:** for those orders, logistics' status decides. Fulfilled, Delivered, Completed, Returned, Cancelled or Refunded means past.

**7. Guest baskets stayed "anonymous" after the person signed up or signed in** (Asanda Mbhele: ice cream added as a guest, account created an hour later, guest basket still listed and nothing on the account).
- **Cause 1 (`presence.js`):** it only re-synced when the basket or contact changed. Signing in changes neither, so `clear_guest_cart` never ran. Its signature now includes signed-in/out, it listens for `SIGNED_IN`/`SIGNED_OUT`, and a forced sync that arrives mid-sync is retried instead of dropped.
- **Cause 2 (`script.js`):** the `onAuthStateChange` listener was registered at load, while `supabaseClient` was still `null`, so it never existed. Any sign-in outside the login pop-up never moved the basket onto the account, and `mergeAnonFavourites` never ran. It's now registered once the client is ready, and skips repeat events for the same user.
- **Cause 3: email confirmation opens in another browser** (email apps), which has a different anonymous id and an empty basket.
  - Every `signUp` now sends `anon_id` (ss_anon_id) in the user metadata.
  - A new trigger `claim_guest_cart_on_confirm` on `auth.users` moves that browser's guest basket (or a guest basket carrying the now-verified email) onto the account the moment the email is confirmed. It merges if the account already has a basket. It never blocks sign-up and isn't callable by clients.
- Asanda's basket was moved onto their account by hand.
- **Tested:** in-page sign-in clears the guest row and the account gets the basket; trigger by browser id and by verified email with a merge. All test users, carts and subscriber rows were removed.

**Also:**
- `loadCartWithSync` uses `maybeSingle()` (no 406 for a new account).
- "Now on umzila" video overlays (light / dark / clean transparent PNGs) were made for marketing, outside the repo.

Files: `index.html`, `script.js`, `style.css`, `presence.js`, `spin.html`, `about.html`, `admin.html`, `checkout.html`, `seller-dashboard.html`, `netlify/functions/lib/spin.js`, `spin-identify.js`, `spin-friend.js`, `spin-play.js`, `send-spin-emails.js`, `notify-seller-application.js`, `lib/complete-order-payment.js` (dead referral block only), `lib/notify.js` (comment); deleted `process-referral.js`, `send-referral-email.js`. Migrations: `spin_share_rows`, `retire_signup_referral`, `seller_applications_rls_lockdown`, `seller_applications_insert_pending_only`, `claim_guest_cart_on_confirm`. See `docs/systems/spin-wheel-spec.md`.

---

## 2026-10-15: Spin & Win, stage 1: the /spin page and its server functions (admin tab still to come)

**Asked:** build the spin page the printed thank-you cards point at (spec: `docs/systems/spin-wheel-spec.md`).

**Built:**
- **DB (live):** `spin_schedule`, `spins`, `claim_spin_gift()` (atomic gift pick: live slot, else the default), `spin_is_staff_email()`. Admin-only RLS; every buyer path goes through service-role functions.
- **`netlify/functions/lib/spin.js`:** gift catalogue (`GIFTS`, mirrored in `spin.html`, so change both together), spin sessions (HMAC, 30 min), eligibility `getState()` (HAS_GIFT / CAN_SPIN_ORDER / CAN_SPIN_WELCOME_BACK / CAN_SPIN_FRIEND / NEEDS_ORDER), code rows and the gift emails.
- **Functions:**
  - `spin-identify.js`: signed-in account / this device's tracking links / email + last 4 phone digits, max 5 failed checks per email per hour.
  - `spin-friend.js`: someone who never ordered; `subscribers` source `spin`.
  - `spin-play.js`: rating → `delivery_feedback`, gift, a 5-day email-locked `SPIN…` code, prize email. Idempotent.
  - `send-spin-emails.js`: scheduled every 30 min. Day-3 reminder, last-day email, and the friend-referral R20 reward.
  - `spin-admin.js`: backend for the admin tab, not wired yet.
- **`spin.html`:** one screen at a time, mobile-first, no Supabase keys in the page.
  - Screens: welcome (a friend-link variant for `?ref=`), email, PIN, friend form, hello + one-tap rating, SPIN, result with code / countdown / "Use it now", WhatsApp share, already spun, needs an order.
  - Wheel: SVG; it keeps spinning until the server answers, then lands with a long ease-out anywhere inside the won slice (no fake near-misses).
  - Effects: WebAudio ticks / whoosh / chime with a mute toggle, Vibration API with an iOS 18 switch-checkbox fallback, confetti. Reduced-motion users get a short spin.
  - The code is saved to `umz_promo_code` (slug `spin`, so store pages ignore it) for checkout to fill in.
- **`netlify.toml`:** `/spin` now serves `spin.html` (it used to go to the home page). `send-spin-emails` runs every 30 min.
- **Staff spins** (admins / logistics / drivers / ADMIN_EMAILS) create **disabled** codes. They still count as that person's live gift, so staff can test the "already spun" screen.

**Bug fixed on the way: `lib/discounts.js` first-order-only.**
- Root cause: the signed-in check counted earlier orders with `order_status = 'paid'`. Delivered orders move on to `Delivered` / `Fulfilled`, so a returning customer passed as a "first order".
- Fix: both the signed-in check and the new guest-by-email check now use `payment_status = 'paid'`, which never changes after payment.

**Tested locally:** `netlify dev` with Resend off, headless Chrome at 390 px, real functions and data.
- Wrong / right PIN, staff test spin (disabled code, expiry 20 Oct 23:59 SAST, drinks-only scope), re-scan → "already spun".
- Friend with an ordering email → sent to the email path. A new friend → spin → active first-order code, which `validateCode` accepts for that email and refuses for another.
- Mocked: order spin with a 2-star rating + comment (sent with the spin), the network failing mid-spin ("Couldn't spin, tap to try again"), needs-order.
- Landing angle checked against the won slice.
- All test spins, codes and the test subscriber were deleted.
- Not yet checked: real-phone vibration and sound (needs the founder's Android).

**Still to do:** admin "Spin & Win" tab (schedule, live, log, totals) on `spin-admin.js`, then `docs/systems/spin-wheel.md` from the spec.

Files: `spin.html`, `netlify/functions/lib/spin.js`, `netlify/functions/spin-identify.js`, `spin-friend.js`, `spin-play.js`, `spin-admin.js`, `send-spin-emails.js`, `netlify/functions/lib/discounts.js`, `netlify.toml`, `docs/systems/spin-wheel-spec.md`, `CLAUDE.md`.

---

## 2026-10-15 — Home page: Isiqalo leads; one Workshop row with plates from both stores

**Asked:**
- Isiqalo in the hero (first slide, clickable), then Nceks, then Velaphi.
- The rows below should prefer Isiqalo and show both stores, not only Velaphi.
- One spot with all the plates so people can add to cart without thinking about which store. Both stores sit at the Workshop, Durban.

**Changed:**
- **Hero:** new `hero-isiqalo-kitchen.webp` (1600×900, same style as Velaphi's, using the store's real edited photo and logo). Slide order is Isiqalo → Nceks → Velaphi, each linking to its store. The preload now points at the Isiqalo slide.
- **`script.js` HOME_CURATION:**
  - `starStore` is replaced by `starStores: ['isiqalokitchen', 'velaphishisanyama']`. The first store is the preferred one.
  - Boost: Isiqalo 1100, Velaphi 1000, Nceks 600.
  - New `workshopPlates()`: each store's plates cheapest first, interleaved Isiqalo / Velaphi.
  - "🔥 Workshop Shisanyama" uses it, and its link is now "See all plates →", which opens `#section=workshop` with all the plates.
  - `complementUnderR100()` treats both stores as the star.
  - Featured Shops order: Isiqalo, Nceks, Velaphi.
- **Mixed baskets checked live:** `get-delivery-quote` for one Velaphi + one Isiqalo item returned one bundled delivery (R37 = R34 band + R3 for the second pickup), so checkout isn't blocked.

Files: `index.html`, `script.js`, `hero-isiqalo-kitchen.webp`.


## 2026-10-14 — Isiqalo Kitchen: better photos + 10% promo (same as Velaphi's)

**Asked:** make Isiqalo's food photos look appetising and professional (the AI photo on "Plata for 1" put people off), then run the Velaphi campaign on Isiqalo: prices +9%, the same pop-up with personal one-off 10% codes. The SPECIAL stays as it is, and the code must not reduce it further.

**Photos (data only):**
- Every Isiqalo photo is re-cropped to a square on the food, colour-graded (warmer, richer, sharper) and given a soft blurred/darkened edge. The wide SPECIAL shot sits on a blurred fill.
- Distracting backgrounds are cropped out: skincare products and sunglasses behind the curry, and the "Plata for 6 R300" text on the photo.
- "Plata for 1 (meat)" now uses the real stall photo; the AI cut-out is gone.
- All are the seller's own photos, nothing generated. Uploaded with new names (`<product>_<ts>_ed.w1280/.w480.webp`); `product_images` and `products.image` were updated.

**Promo:**
- `claim-store-promo.js` has a new entry: `isiqalokitchen`, ISIQALO… codes, 10%, ends Mon 19 Oct 23:59 (extended from Sat 17 Oct before launch), 100-order cap.
- New `excludeProductIds` option: the code row gets `scope 'products'` with every other product of the store, so `lib/discounts.js` never discounts the SPECIAL. That function already supported product scope, so no new discount logic was needed.
- `shop.html` STORE_PROMOS has a matching entry, with a "Not on the SPECIAL" note in both pop-ups.
- A code saved on the browser for another store's promo is no longer used for this store's "your code is waiting" check.
- `checkout.html`: a code with nothing eligible in the cart (SPECIAL only) now explains why instead of "Discount: R0.00". R0 codes are never recorded on the order (`coupon_code` only when the discount is > 0), so the code isn't burnt.

**Prices (data):** every Isiqalo item except the SPECIAL is set to price × 1.09 (R50 → R54.50 … R300 → R327). pg_cron `isiqalo-promo-revert-2026-10-22` restores the exact old prices at 00:00 SAST on 22 Oct, then unschedules itself. That is the same 5-day gap Velaphi had.

**Verified:** claim / repeat claim / status calls, and validate-cart with the test code:
- SPECIAL only → R0, `no_eligible_items`;
- SPECIAL + plate → 10% of the plate only;
- another email → `email_mismatch`.
The test code was deleted afterwards.

Files: `netlify/functions/claim-store-promo.js`, `shop.html`, `checkout.html`.


## 2026-10-13 — Isiqalo Kitchen: drinks add-ons + product clean-up

- **Requested:** the Umzila Drinks "Complete your order" screen before checkout on Isiqalo Kitchen too, plus a check of its products.
- **Change:** `shop.html` `ADDON_STORES` now includes `isiqalokitchen`. Drinks stay Umzila's (house seller); Isiqalo never sees them, same as Velaphi.
- **Product issues found and fixed (data only, no orders or carts existed):**
  - "4 Wings" had starch chips named "wings and pap" etc. It now uses the same per-plate starch picker as every other plate.
  - The plate/platter starch lists were lowercase and inconsistent: rice was missing on most, even though the seller lists it. All now offer Pap / Phuthu / Jeqe / Rice; the platters also offer "Meat only".
  - Platters (for 2/3/4/6, SPECIAL) now say "per platter", not "per plate".
  - Placeholder descriptions ("plata", "plate") were cleared.
- Files: `shop.html`, `docs/systems/house-addons.md`.


## 2026-10-13 — Clear "Check your email" panel for sign-up / sign-in

**Reported:** people signing up didn't realise they had to open an email and tap its link; they kept trying to sign in and ended up with several unopened confirmation emails, never signed in.
**Cause:** the instruction was one line of small (often red, error-looking) text, and every sign-in attempt before confirming silently sent another link.
**Changed:** new shared `auth-mail.js` (UmzilaAuthMail): a prominent panel — their email, three steps (open email → find Umzila, check Spam/Promotions → tap Confirm), "Open Gmail/Outlook/Yahoo/iCloud" shortcut, Resend with a 60-s wait, "Use a different email", and it switches to "You're signed in ✓" by itself once the link is opened (session check every 4 s). Links are re-sent only if none went out to that address in the last 10 minutes (shouldResend/markSent, localStorage). Used by the home sign-up and sign-in modals (script.js), the mystery-gift sign-in (index.html), checkout's step-1 sign-in and promo-code sign-in, and the seller/staff login (re-send limit + clearer text).
**Files:** auth-mail.js (new), script.js, index.html, checkout.html, login-admin.html.

## 2026-10-09 — Tracking: map on top, road route line from rider to customer

**Asked:** map above the animation; a line on the map between the rider and the delivery address.
**Changed:** track.html — map card first, status/ETA/rider card next, the animation in its own card at the bottom. New `get-delivery-route.js` (GET ?order=&t= or the owner's session): runs get_delivery_tracking() as the caller (so a rider position exists only while they're heading to that customer) and returns the road path via new `lib/road-distance.js getRoadPath()` (OpenRouteService directions geojson, thinned to ≤300 points; not cached — positions change). track.html draws a dashed straight line at once, replaces it with the blue road route, and re-asks only after ~400 m of movement or every 3 minutes; lines are removed when the rider isn't heading here.
**Files:** track.html, netlify/functions/get-delivery-route.js (new), netlify/functions/lib/road-distance.js.

## 2026-10-09 — Marketing source tracking (?src=); drinks screen no longer jumps to the top

**Asked:** know which creator / ad / group / poster brings orders; tapping + on a drink lower down jumped the add-ons screen back to the top.
**Changed:** presence.js remembers ?src= / utm_source from the landing link for 30 days (localStorage umz_src, last touch wins), logs one user_events 'source_landing' per browser+source, and exposes umzilaSource(); checkout.html writes it to the new `orders.source` column (lowercase a-z0-9_-, ≤40). get_site_traffic() returns `sources` (arrivals, paid orders, sales per source) and the admin Visitors card shows "Where orders come from". shop.html add-ons screen keeps its scroll position when + / − redraws the grid.
**Files:** presence.js, checkout.html, admin.html, shop.html, DB: orders.source, get_site_traffic(), CLAUDE.md.

## 2026-10-08 — Checkout totals: clear discount, delivery and priority lines

**Asked:** the discount looked like another number added onto the total; show what was taken off and what was added.
**Changed (checkout.html updateShippingAndTotal + summary markup):** with a code applied the subtotal is struck out with a green "Discount added" tag; the discount is its own line with a minus in red; Delivery shows the delivery fee only and ⚡ Priority delivery is its own line (the live quote's fee includes the priority fee — split out as priorityPart); delivery/priority/tip amounts in black; Total shows the before-discount total struck out and the amount to pay in green, or just the total when there's no discount. Delivery label no longer green; stray "·" after "No minimum order" removed.
**Files:** checkout.html.

## 2026-10-08 — Dashboards no longer load blank after login; honest seller analytics

**Reported:** logistics wouldn't load after logging in until refreshed several times; seller-dashboard analytics wrong.
**Cause (blank pages):** pages create their Supabase client after fetching get-client-config and then fire 'sb-ready'/'supabase-ready'; the listeners live in later <script> blocks. Since get-client-config became CDN-cached it can resolve before the parser reaches those scripts, so the event fired with nobody listening and the page sat empty. Logistics also awaited orders + ops board together with no error handling, so one failure left it blank.
**Changed:** the ready event now fires once the page is parsed (DOMContentLoaded) on logistics, seller-dashboard, admin, cart and profile; logistics init uses Promise.allSettled, always shows the overview and retries orders once.
**Seller analytics:** reuse loadProducts/loadOrders (same numbers as the Orders tab, incl. live delivery status); Umzila's staff test product (metadata.staff_test) excluded; cancelled/returned deliveries aren't sales; the always-"Paid" payment breakdown replaced by Delivered / In progress / Cancelled; new Last 7 days (orders, sales, items) + average order; per-product views → added to cart → sold (products.click_count/cart_count); store visitors now from site_visits (get_my_store_traffic; bots excluded). Removed Ntando Shazi's two unfinished test payments.
**Files:** logistics.html, seller-dashboard.html, admin.html, cart.html, profile.html, DB: get_my_store_traffic().

## 2026-10-08 — Umzila Drinks add-ons ("Complete your order") + automatic rating email

**Asked:** offer drinks (Coke, Fanta, Appletiser, Liqui-Fruit…) before checkout on Velaphi, sold by Umzila (Velaphi must not see them); rating email automatically ~10 min after delivery, redesigned.
**Changed:** see [docs/systems/house-addons.md](systems/house-addons.md). New house seller "Umzila Drinks" (`sellers.is_house`) with 8 drink products (metadata.addon, R21.90 500ml / R32.90 1.5L / R29.90 Appletiser can / R26.90 Liqui-Fruit can, stock 24, designed placeholder tiles). House items ride along in the store's delivery: no pickup stop / store fee / readiness wait (get-delivery-quote, validate-cart, create_delivery_on_payment, advance-delivery-on-fulfillment), rider sees "Also bring from Umzila stock" (get_driver_board + logistics.html), drinks-only carts refused (ADDON_ONLY). shop.html "Complete your order" grid between the cart and checkout on ADDON_STORES; checkout keeps drinks in a store-scoped checkout and never counts them as another store; home hides add-ons and the house store. Rating email: new scheduled `send-rating-requests.js` (every 5 min; delivered 10 min–2 h ago; exactly once via notification_log RATING_REQUEST; skipped if feedback exists), redesigned receipt-style `lib/rating-email.js` from mail.umzila.store. Past deliveries marked as already requested.
**Files:** shop.html, checkout.html, script.js, logistics.html, netlify.toml, netlify/functions/{validate-cart,get-delivery-quote,advance-delivery-on-fulfillment,get-catalog,send-rating-requests(new)}.js, lib/rating-email.js, DB: sellers.is_house, create_delivery_on_payment(), get_driver_board(), docs/systems/house-addons.md (new), CLAUDE.md.

## 2026-10-08 — Tracking shows minutes until the rider reaches you (incl. orders ahead)

**Asked:** a customer in Shireletso's position (collected, another drop first) should see how long until the rider reaches them.
**Changed:** new RPC `get_delivery_eta(order, token)` (same access rule as get_delivery_tracking; only from PICKED_UP to ARRIVING): walks the trip from the rider's live position (or the last completed stop if the position is stale) through every remaining stop up to this customer's drop — 2.2 min per straight-line km + 3 min per other customer's handover (+5 per pickup still ahead), calibrated on the 8 Oct trip (it would have said ~25 min at 13:29; she was reached at 13:54). Returns minutes only, never other stops' locations. track.html shows "⏱ About N min until it reaches you (around HH:MM)" (rounded up to 5 above 10 min), re-asked every poll. Also fixed: the step text for a collected order said the rider was still on the way to the store; and the empty 🚗 line when no car is known.
**Files:** track.html, DB: get_delivery_eta().

## 2026-10-08 — Honest delivery target; customers see the rider's car

**Reported:** the first real orders took 1 h 19 – 1 h 40 against a ~55 min checkout target (45 min prep at Velaphi, ~20 min rider-to-store + collection; the drive itself matched km × 2), and customers only saw the rider's first name.
**Changed:** checkout.html delivery target = road km × 2 + **45** min (was + 25). New RPC `get_delivery_vehicle(order, token)` returns `drivers.vehicle_description` (both founders: "Silver Hyundai i20 · DM99ZWZN") with the same access rule as get_delivery_tracking and only while the rider is heading to that customer (IN_ROUTE…PIN_REQUIRED); track.html shows it under "Your rider". (A separate RPC rather than a new column on get_delivery_tracking, because changing that function's return type needs a drop/recreate.)
**Files:** checkout.html, track.html, DB: get_delivery_vehicle(), drivers.vehicle_description data, CLAUDE.md.

## 2026-10-08 — 1–5 star delivery rating by email

**Asked:** a rating email after delivery (Shireletso, first promo order) with clickable 1–5 stars; 3 or fewer asks why; ratings and comments show in admin delivery feedback.
**Changed:** delivery_feedback gets a nullable `rating` (1–5). New `netlify/functions/rate-delivery.js`: each star in the email links to it (?d=delivery id&t=tracking token&r=1-5); GET returns a small page that saves the rating from the browser (so mail link-scanners can't record one), then asks "What went wrong?" for ≤3 or an optional comment for 4–5; POST upserts the one feedback row per delivery (≥4 compliment, ≤3 complaint, category "Email rating", seller/driver resolved from the route). Only DELIVERED deliveries; the tracking token (the private track link secret) is the only key. New `lib/rating-email.js` builds the plain order-style email from mail.umzila.store. admin.html Recent Feedback shows the stars and the customer's name.
**Files:** netlify/functions/rate-delivery.js (new), netlify/functions/lib/rating-email.js (new), admin.html, DB migration delivery_feedback_rating.

## 2026-10-08 — Store promo button; returning guests start checkout at the address step

**Asked:** a way back to the promo pop-up for people who closed it (Nomasonto went back from checkout to the store, where it no longer showed), and checkout should remember a guest's name/email/phone so a returning buyer only adds the address.
**Changed:** shop.html promoPill(): a small floating "🎁 Get 10% off" button ("🎁 Your 10% code" once they hold one) while the promo runs; tapping it opens the pop-up regardless of the once-per-visit rules (showStorePromo(seller, true)); hidden once the code is used or the promo ends. checkout.html guestSkipToStep2IfComplete(): a guest whose email/name/phone were filled from this browser (umz_guest_contact) and are all valid lands on page 2 (address + pay) with the Back link, like a signed-in buyer with a complete profile. Silent — never shows errors.
**Files:** shop.html, checkout.html.

## 2026-10-08 — Working unsubscribe links on every marketing email (+ one-click headers)

**Reported:** Resend flagged the Velaphi promo's `mailto:umzilaecommerce@gmail.com` unsubscribe link ("link URLs should match the sending domain"); it was used because the site's own unsubscribe link didn't work.
**Cause:** `UNSUBSCRIBE_SECRET` was never set in Netlify, so unsubscribe.js answered every link with "This unsubscribe link is invalid", and the signing code was copy-pasted in two senders; basket nudges (send-engagement-email) had no unsubscribe link at all and ignored unsubscribed people.
**Changed:** `UNSUBSCRIBE_SECRET` set in Netlify (secret; production, deploy-preview, branch-deploy). New `netlify/functions/lib/unsubscribe.js` (signUnsubscribe / unsubscribeUrl / unsubscribeHeaders) used by admin-direct-email, admin-manage-marketing, send-engagement-email and unsubscribe.js. Every marketing email now carries the umzila.store link plus RFC 8058 `List-Unsubscribe` / `List-Unsubscribe-Post` headers (Gmail/Apple show their own Unsubscribe button); unsubscribe.js accepts that one-click POST. Basket nudges refuse unsubscribed people and include the link. Bounced test/typo addresses (abumaps@, amazibuka382@, zakwe@gmail.com) removed from subscribers.
**Files:** netlify/functions/lib/unsubscribe.js (new), unsubscribe.js, admin-direct-email.js, admin-manage-marketing.js, send-engagement-email.js, CLAUDE.md.

## 2026-10-08 — Checkout fills in a returning guest's details; the applied code shows on step 1

**Reported:** Sanele came back from the win-back email in a new browser (Gmail's in-app browser), claimed his code in the store pop-up, added the plate, opened checkout and left within a minute. The code was in the box but not applied — it only applies once an email is in the checkout email box, which was empty — so he saw the full R76.30 + delivery and an empty form.
**Changed:** checkout.html fills empty contact boxes for a guest from what they already gave on this browser (presence.js umz_guest_contact: store pop-up / mystery gift / earlier checkout), so a saved promo code applies straight away; the "Ordering from" banner now shows an applied code (struck-out price → discounted price) on step 1. shop.html pop-up says "It's the same code we emailed you" when the person already had one (it is not re-sent), instead of "We've emailed it too".
**Files:** checkout.html, shop.html.

## 2026-10-07 — Visitor history: daily visitors, top stores, funnel, peak hours (admin dashboard)

**Asked:** turn the live-visitor heartbeat into history — how many phones visited today / yesterday / 30 days, most visited stores, etc.
**Cause:** site_presence keeps only each browser's latest beat (UNLOGGED, wiped after 10 min), so nothing could be counted afterwards; user_events only has clicks/store views, not plain visits.
**Changed:** new table `public.site_visits` (one row per browser × page × SAST day; first/last seen; RLS on, no policies, no grants — only security-definer functions touch it; rows older than 120 days deleted nightly by pg_cron `delete-old-site-visits`). `touch_presence` also upserts it (at most once per 2 min per page). New staff-only RPC `get_site_traffic(p_days)`: today/yesterday/7-day/period unique visitors, new today, returning, signed-in, avg minutes, per-day bars, top 10 stores, funnel (visited → store → cart → checkout → paid page), arrivals by SA hour; staff browsers (any session ever signed in as admin/logistics) excluded. admin.html dashboard: "📈 Visitors" card under Live now (7/30/90 days). presence.js no longer counts automated browsers (navigator.webdriver — test runs, crawlers) in the live counter, history or umzilaTrack events. Numbers start 7 Oct 2026 (no back-fill possible).
**Files:** presence.js, admin.html, DB migration site_visits_history (table, touch_presence, get_site_traffic, cron), CLAUDE.md.

## 2026-10-07 — Velaphi promo: "your code is waiting" pop-up for people who already have a code; auto-apply at checkout

**Asked:** people who got the promo email (and Sanele) shouldn't see the claim pop-up; show them once a pop-up saying to add to cart and that checkout will try to fill their code in; R250 plate also +9% until 15 Oct.
**Changed:** claim-store-promo.js action 'status' ({code} or {email}) says whether this visitor already holds a promo code (used → nothing shown). shop.html checks it first — from the email link's `?c=CODE` (removed from the address bar), a code saved on the browser, the signed-in email, or the guest email remembered in umz_guest_contact — and shows the "your code is waiting" pop-up once (localStorage umz_promo_held_*), never the claim form; everyone else gets the claim form every visit until they claim. checkout.html now says it's trying to add the saved code and applies it automatically once the cart and a valid email are there (falls back to a clear message; the code stays in the box). The 51 scheduled promo emails were cancelled and re-scheduled (Thu 8 Oct 10:30) with personal `?c=` links. Sanele got a Velaphi promo code (same expiry) so his browser is recognised. R250 plate → R272.50; a second pg_cron job (velaphi-promo-revert-250-2026-10-15) puts it back to R250, no sale, on 15 Oct.
**Files:** shop.html, checkout.html, netlify/functions/claim-store-promo.js.

## 2026-10-07 — Velaphi 10% promo: store pop-up codes, visible code box at checkout, temporary prices

**Asked:** a 10%-off Velaphi promo (emailed codes + codes for new visitors) until Sat 10 Oct 18:00, plate prices set to sale price + 9% for the promo and restored on 15 Oct, and the checkout code box visible instead of folded away.
**Changed:**
- **Store promo pop-up** (`shop.html` `STORE_PROMOS` + new `netlify/functions/claim-store-promo.js` `PROMOS` — keep the dates in sync). On a promo store, before `until`, a pop-up asks for an email and shows that person's own one-off code (also emailed). One code per email per promo (asking again returns it), locked to the email, single use, that store only, no account — plain `discount_codes` rows (type 'percentage', seller_id, expires_at = promo end), validated by lib/discounts.js like any code. Server stops issuing after the end date or once 100 promo codes are used. Shown once per browser; never after the end date, so it disappears by itself. The claimed code is saved in localStorage `umz_promo_code` and pre-filled at checkout.
- **Promo email**: 51 personal codes (same shape) emailed from news.umzila.store, scheduled in Resend for Thu 8 Oct 10:30 (sent by a one-off script, not a site function).
- **Checkout code box** moved out of the collapsed Order Summary to directly under "Payment", always open.
- **Velaphi prices (data, not code):** sale switched off and price = old sale price × 1.09 (R70 → R76.30, R99.99 → R108.99, R129.99 → R141.69, R159.99 → R174.39, R299.89 → R326.88; the R250 plate wasn't on sale, unchanged). pg_cron job `velaphi-promo-revert-2026-10-15` restores today's exact price/sale/sale_price at 00:00 SAST 15 Oct and then unschedules itself.
**Files:** shop.html, checkout.html, netlify/functions/claim-store-promo.js (new), CLAUDE.md.

## 2026-10-07 — Admin "Delivery markup %" now changes the customer's delivery price

**Reported:** founder wants the admin margin box to work like a dial: 5% → delivery costs 5% more, back to 0 → back to normal.
**Cause:** since the 2026-10-04 pricing (R34–R45 band in lib/delivery-price.js) `delivery_pricing_config.margin_percent` was saved but read nowhere — the box did nothing.
**Changed:** `withMarkup(fee, margin_percent)` in lib/delivery-price.js, applied last (after the R45 cap and any zone promo cap) in get-delivery-quote.js (every quote) and validate-cart.js (the no-quote R39 fallback, which also covers the guest PayFast signer via reprice-order). 5% → R39 becomes R40.95, R45 becomes R47.25; 0 → the band exactly. Rider pay is unchanged (payout trigger / payout-formula untouched) — the markup is Umzila's. Admin label renamed "Delivery markup (%) — customer pays this much more". checkout.html's offline preview (R39 before a quote exists) does not include the markup; the quote and the charged price do.
**Files:** netlify/functions/lib/delivery-price.js, get-delivery-quote.js, validate-cart.js, admin.html, CLAUDE.md.

## 2026-10-07 — Email + phone safeguards on every form

**Reported:** a guest (Wandile) saved his basket with `…@gmail.comw`; test entries used junk emails/numbers.
**Cause:** every form used a loose `x@y.z` regex (`gmail.comw` passes) and phones were stored however they were typed.
**Changed:** one rule set — `netlify/functions/lib/contact-check.js` (server) + `input-guard.js` (browser copy, `UmzilaInput`; change both together). Emails: syntax + typo check against popular providers (`gmail.comw`, `gmial.com`, `yahoo.con`, `.coza`) with a one-tap "Use it" fix; real look-alikes (ymail, mail.com, yahoo.ca…) allowed. Phones: SA assumed, any typed form → stored `+27XXXXXXXXX`, shown `+27 83 123 4567`; too short/long and obvious fakes (0711111111, 082 123 4567) rejected; `+44…` foreign numbers allowed. input-guard.js auto-attaches to every email/tel box (including ones added later) on index, checkout, cart, shop, track, profile, seller-dashboard, enroll-seller(-free), logistics, admin, reset-password, login-admin; submit handlers call `UmzilaInput.ok()` (checkout details, mystery gift, notify-me, newsletter, sell-with-us, sign-up, profile, shop settings, enrolment, logistics order forms). Server re-checks: validate-cart finalCheck (guest email → 400 BAD_EMAIL), claim-mystery-gift, subscribe, request-delivery-area. presence.js heals a remembered typo'd guest email before saving the basket. Wandile's basket email fixed in the DB. QA harness phone changed off the fake 082 123 4567. Not run end-to-end locally (address/routing keys are hidden secrets): checked by unit runs of the rules + a headless browser test of the hints.
**Files:** input-guard.js (new), netlify/functions/lib/contact-check.js (new), validate-cart.js, claim-mystery-gift.js, subscribe.js, request-delivery-area.js, presence.js, product-sheet.js, script.js, index.html, checkout.html, profile.html, seller-dashboard.html, enroll-seller.html, enroll-seller-free.html, logistics.html (+ script tag on cart, shop, track, admin, reset-password, login-admin), docs/qa-guest-checkout.e2e.js.

## 2026-10-06 — All emails send from mail.umzila.store

**Asked for (founder):** use the new Resend sending domain `mail.umzila.store` (DNS set up; verified in Resend with DKIM + SPF).

**Changes:**
- **New `netlify/functions/lib/mail.js` `mailFrom(name, local)`:** returns `{ from: "Umzila <orders@mail.umzila.store>", reply_to: "umzilaecommerce@gmail.com" }`. The subdomain is only for sending (no inbox), so every reply goes to the inbox the founder reads (founder's choice). Netlify env `MAIL_DOMAIN` / `MAIL_REPLY_TO` can override both.
- **All 21 senders in 16 functions use it.** `request-delivery-area` still sets its own reply-to (the buyer).
- **The PayFast-linked files** (`payfast-itn.js`, `lib/complete-order-payment.js`) changed only on their sender lines.

**Verified:**
- Resend API: `mail.umzila.store` verified (DKIM, SPF).
- Test emails from `orders@mail.umzila.store` were delivered to the founder's inboxes (umzilaecommerce@ and ntandob38@).
- Every changed function passes a syntax check.

**Same day, follow-up:**
- **Marketing domain:** `news.umzila.store` added in Resend via the API; its 4 DNS records (DKIM TXT, SPF MX + TXT, return-path CNAME) were added to Netlify DNS (zone umzila.store), and it is verified.
- **Which domain sends what:** `mailFrom(name, local, 'news')` sends from news. It is used by `admin-manage-marketing` (campaigns), `admin-direct-email` (promos) and `send-engagement-email` (basket nudges, now `hello@news.umzila.store`). Everything transactional stays on mail.
- **Tracking:** open and click tracking are on for both domains, through custom tracking subdomains `links.mail.umzila.store` / `links.news.umzila.store` (CNAME → links2.resend-dns.com, added in Netlify DNS). Resend's API ignores the tracking flags; this was set up in the Resend dashboard.
- **Verified:** test emails from `orders@mail` and `hello@news` were delivered.

**Rule from now on:** new emails use `mailFrom()`; never hardcode a from address.

---

## 2026-10-06 — One product pop-up everywhere + a starch per plate (replaces the "Choose your starch" size option)

**Asked for (founder):**
- every plate gets its own free starch, chosen per plate;
- a quick way to make them all the same;
- the +6 wings plate (R299.89) can have 1 or 2 starches, every other plate exactly 1;
- it must be obvious that + adds a whole plate (not a starch);
- the home "+" sheet should be minimal and fast;
- the home pop-ups should be the same as the store pop-ups.

**Why the earlier version wasn't enough:** the starch was stored as a size, so 5 plates added at once all got the same starch, and the home and store pop-ups were two separate implementations.

**Changes** (full write-up: [docs/systems/product-sheet.md](systems/product-sheet.md)):
- **New `product-sheet.js`:** one shared pop-up (full + quick "+" sheet) used by `shop.html` and the home page. Store quick-view markup and code were removed. Home goods open it (services keep the booking modal), and a product with nothing to choose adds straight from "+".
- **Per-item picks** (`products.metadata.picks`):
  - "🍽 Plate with pap [−] n [+]" rows, so the plate count is the total;
  - "Plate 1 — pick 1 or 2" for the +6 wings plate;
  - the summary and button count plates ("Add 3 plates · R210").
- **Cart lines** carry `picks` and `picks_cfg` through every cart list. In the cart sheet and cart page, + copies the last plate, − drops the last, and "Change starches" reopens the picker.
- **Checkout** shows "3 plates: 2 with pap · 1 with phuthu".
- **`validate-cart.js` + new `lib/picks.js`:**
  - picks are validated server side (`PICKS_REQUIRED`), with old "Pap" lines healed;
  - quantity = picks;
  - order `size` = "Pap ×2, Phuthu ×1", which the store card, rider and emails already show.
- **Seller dashboard:** an "Each item comes with its own choice" box (choice name, item name, choices, one or up to two each).
- **`script.js` `addToCart`** never adds a picked item without picks; it opens the picker instead.
- **Data:** migration `velaphi_plates_picks_config` (all plates max 1, +6 wings max 2). The old Pap/Jeqe/Phuthu size variants and `option_label` are removed by a follow-up migration after the deploy.

**Verified (local, real data):**
- Store "+" on the R70 plate, then Pap + Pap + Phuthu → "3 plates: 2 with pap · 1 with phuthu", "Add 3 plates · R210.00".
- +6 wings plate: plate 1 jeqe & phuthu (a third tap swaps), plate 2 pap.
- Cart sheet: + on the wings line copied pap, − on the R70 line dropped the last; Change opened "Update 2 plates".
- `validate-cart`: 200 with "Pap ×2, Jeqe ×1" / "Jeqe & Phuthu; Pap; Pap". Two starches on a single plate → 400; no picks → 400; an old "Jeqe" line → healed to "Jeqe ×2".
- Checkout line "3 plates: 2 with pap · 1 with jeqe".
- Home "+" quick sheet and home full pop-up (same as the store's); cart page summary, + and Change.
- Dashboard picks box round-trips the +6 wings settings. No page errors.

**After deploy `9be2788`:**
- The old Pap/Jeqe/Phuthu size variants (18) and `option_label`/`option_required` were removed from the 6 plates; `sizes` is back to One Size.
- The live guest-checkout matrix passed 10/10, with the harness picking a starch in the new sheet.
- Orders store `size` "Pap ×1" plus `picks`.
- Test orders, holds and baskets were deleted.

**Files:** `product-sheet.js` (new), `netlify/functions/lib/picks.js` (new), `netlify/functions/validate-cart.js`, `script.js`, `index.html`, `shop.html`, `cart.html`, `checkout.html`, `seller-dashboard.html`, `docs/qa-guest-checkout.e2e.js`.

---

## 2026-10-06 — Velaphi plates: choose pap, jeqe or phuthu

**Asked for (founder):** plate buyers choose their starch (pap, jeqe or phuthu) on the cards and pop-ups.

**How:** the existing option system (the same one used for clothing sizes), so the choice flows through cart → checkout → order items → seller order card, rider bag and emails with no new plumbing.
- **Data** (migration `velaphi_plates_starch_options`):
  - the 6 plates now have variants Pap/Jeqe/Phuthu (each with the plate's previous stock) and `sizes` set to match;
  - `metadata.option_label` = "Choose your starch", `metadata.option_required` = true;
  - the old "One Size" variants were removed, including one with a stale **R99** `price_override` on the R70 plate (masked by the sale price, but it would have charged R99 once the sale ended).
- **`script.js`** (home pop-up + "+" quick add):
  - `optionLabel()`/`optionRequired()`;
  - the label replaces "Size";
  - required options are never pre-selected (quick add gets a "Choose…" placeholder);
  - adding without a choice shows "Please choose one to continue."
- **`shop.html`** (store quick view): same label, no default, inline error; the cart sheet and toast show "Jeqe", not "Size Jeqe".
- **`checkout.html`:** a line shows "Jeqe • Qty: 1". Real clothing sizes keep "Size:".
- **`validate-cart.js`:** a required option that matches none of the product's options (e.g. an old cart line saved as "One Size") is refused with "Please choose your starch for …" (`OPTION_REQUIRED`).

**Seller dashboard (same day, follow-up):** a store can choose the options per product.
- **The bug found:** the editor's option chips only knew clothing sizes. Editing a plate showed nothing ticked, and saving replaced Pap/Jeqe/Phuthu with S/M/L/XL. The chip click handlers also stacked on every edit-open: after opening a 2nd product a tap toggled twice and looked dead.
- **Now:**
  - the product's own options show as ticked chips (`ensureSizeChips`);
  - "+ Add" creates any option (e.g. Rice);
  - unticking removes it from that product only;
  - per-option prices work as before;
  - "What do buyers see above these options?" saves `metadata.option_label`, and "Buyer must choose one" saves `option_required` (`withOptionSettings`, new and edit forms);
  - one delegated click handler per grid;
  - saving with nothing ticked keeps the current options instead of resetting to S/M/L/XL.
- **Verified** with the real dashboard functions in a harness page: a plate opened after a clothing product shows Pap/Jeqe/Phuthu ticked; untick Phuthu → [Pap, Jeqe]; add Rice → [Pap, Jeqe, Rice]; label/required saved, and cleared again when the label is set back to "Size".

**Any product can use this:** set `metadata.option_label` (+ `option_required`) and give it variants.

**Verified (local, real data):**
- Store quick view: "Choose your starch", nothing pre-selected; adding without a choice shows the error and adds nothing; choosing Jeqe adds a Jeqe line.
- `validate-cart` accepts it at R70; an old "One Size" line gets a 400 with the message.
- The checkout line reads "Jeqe • Qty: 1".
- Home pop-up and "+" quick add behave the same (Phuthu, Pap). No page errors.

**Files:** `script.js`, `index.html`, `shop.html`, `checkout.html`, `netlify/functions/validate-cart.js`.

---

## 2026-10-06 — Card nicknames: automatic default at checkout, rename in profile

**Asked for (founder):** buyers never fill in the card nickname box. Give it an automatic name they can change.

**Changes:**
- `checkout.html`:
  - the nickname box is pre-filled with "<First name>'s card" ("… card 2", "card 3" when the account already has cards; "My card" before a name is typed) and follows the first-name field until the buyer edits it (`defaultCardName`/`refreshDefaultCardName`, `data-touched`);
  - an emptied box saves the default, so a saved card is never nameless.
- `profile.html` → **Saved cards**: lists the account's cards (name, added, last used) with **Rename**. The token is never shown.
- New RPC `rename_my_payment_method(id, name)`: own card only, trimmed, max 40 characters, blank resets the name. `payment_methods` keeps no UPDATE policy, so tokens stay unwritable from the browser.

**Verified:**
- Checkout step 2 showed "Thandi's card" after typing "thandi"; once the buyer typed "Capitec debit", a later first-name change didn't overwrite it.
- RPC (rolled back): own card renamed (trimmed); another user's card refused and unchanged.

**Files:** `checkout.html`, `profile.html`. **Migration:** `rename_my_payment_method`.

---

## 2026-10-06 — Guests can save their card (added to their account once they sign in)

**Asked for (founder):** a guest who pays, then signs in, should never have to type card details again.

**How it works now:**
- **Checkout** shows "Save this card" to everyone again (on by default). Guests see: "Pay in one tap next time you sign in with this email."
- **`generate-payfast-signature.js` guest path (the only PayFast change):** a guest may now request `subscription_type=2` (PayFast ad-hoc card token) and nothing else. Mode 1 (fixed recurring) and any `billing_date`/`recurring_amount`/`frequency`/`cycles` are still refused. Field order, encoding and signing are untouched.
- **After payment** (`complete-order-payment.js`, unchanged):
  - the token is saved on the order (`pf_response`);
  - if that email already belongs to a **confirmed** account, the card goes straight into its saved cards;
  - otherwise `claim_my_email_orders()` adds it, with the nickname, when they sign in with the email confirmed.
- **Checkout runs the claim** before loading saved cards, so a guest who signs in and goes straight to checkout sees the card at once. Before, the claim ran only on the home, profile and track pages.

**Verified:**
- Signer tested against a real pending guest order:
  - no save-card: 200, signature **identical** to the live function;
  - mode 2: 200, signed with `subscription_type=2`;
  - mode 1: 401; mode 2 + `recurring_amount`: 401; wrong amount: 401.
- Claim tested in a rolled-back transaction: a paid guest order with a token and the email of a confirmed account → card added to that account with its nickname.

**Safety net:** if signing ever fails while a card token is requested, `submitToPayFast` signs again without it, so the buyer pays and the card just isn't saved. A save-card problem can no longer cost a sale (the 2026-10-06 morning incident).

**Live re-test after deploying `1d58639`: all 11 guest scenarios PASS with "Save this card" on.**
- Every case reached PayFast with `subscription_type=2`, and each order stored `pending_card_name` = the automatic "<Name>'s card".
- `safetyNet` (signer forced to refuse save-card once): signatures 401 → 200, PayFast reached without `subscription_type`, so the buyer still pays.
- Test orders, holds and baskets were deleted afterwards.

**Not testable without a real card:** PayFast returning a token for a guest payment. Signed-in tokenization already works live, and the guest request is byte-for-byte the same request.

**Files:** `netlify/functions/generate-payfast-signature.js` (guest guard only), `checkout.html`.

---

## 2026-10-06 — Guest checkout matrix on the live site; existing-account emails no longer block; one-tap per-store checkout

**Asked for (founder):** make sure every guest can check out. Test all cases and edge cases.

**Tested live** (headless browser, real data, stopped at the PayFast redirect; nothing paid):
- **PASS:**
  - phone, store-page checkout (R70 plate + delivery);
  - one store, 2 items, tip + note;
  - priority delivery;
  - 5 rapid Pay taps (exactly 1 order);
  - address typed without picking a suggestion;
  - outside the delivery area (blocked, no order);
  - Nceks ride booking (no address);
  - Nceks gift voucher.
- **Every PASS case:** signature 200, no `subscription_type`, the button showed "Checking your order…" on the first tap, no console errors.

**Bugs found and fixed (`checkout.html`):**
1. **An email that already has an account blocked the guest completely.**
   - Checkout demanded the password, and Pay then failed silently: the error was written into the hidden step-1 box.
   - Anyone who forgot their password, or never confirmed the account, could not buy.
   - Now signing in is optional ("Welcome back — sign in, or just carry on as a guest"), and a blank password means guest checkout. The order can be claimed into the account later via the confirmed-email claim.
   - A failed sign-in now also shows next to Pay.
2. **"Stores too far apart for one delivery" was a dead end** ("open the store and use its cart"). It now lists one-tap "Check out <store> only · R…" buttons (`checkout.html?store=<id>`). The other lines stay in the cart.

**Re-run after deploying `1e995e8`: all 10 PASS.** The existing-account email reached PayFast as a guest; the multi-store cart showed "Check out Velaphi Shisanyama only · R70.00" / "Check out Sweet Corner only · R16.95", and the first one went through to PayFast. The 18 test orders, 2 Nceks holds and 25 test baskets were deleted afterwards. The harness is kept as `docs/qa-guest-checkout.e2e.js` (run with `B=<site> node …` from a folder with puppeteer-core); re-run it after any checkout change.

**Not covered:** signed-in checkout (no test credentials; that path was not changed) and a wrong password for an existing account.

---

## 2026-10-06 — URGENT: guests could not pay ("Failed to obtain signed PayFast parameters")

**Reported (founder, live customer):** a guest checkout failed at Pay three times (3 pending R109.28 orders).

**Root cause:** the "Save this card" switch is on by default and was shown to guests too. Checkout then sent `subscription_type=2` (card token). `generate-payfast-signature.js` refuses any guest payment that asks for a token (401, by design: guest path rule "no card tokenization"), so every guest with the default switch on was blocked. The two were changed separately (pay-panel redesign vs. guest checkout) and never tested together for a guest.

**Fix (`checkout.html` only; the PayFast function is untouched):**
- The save-card switch and nickname show only to signed-in buyers.
- `subscription_type` and `pending_card_name` are sent only when signed in.

**Verified against the live signer with the customer's real order:** with `subscription_type`: 401; without it: 200.

**Gotcha for later:** any guest-visible option that adds PayFast fields must be checked against the guest path in `generate-payfast-signature.js` (amount must equal the re-pricing; no tokenization).

---

## 2026-10-06 — Mystery-gift email follows the guest's baskets

**Asked for (founder):** many guests type their email into the mystery-gift popup. Remember them from that point, so any basket they start later shows with their details, before they reach checkout.

**Changes:**
- `presence.js` remembers the guest's details on the browser (localStorage `umz_guest_contact`) and sends them with every basket save.
- `umzilaGuestContact()` now merges details: the popup gives an email, checkout adds a name and phone.
- `index.html`: a valid email in the popup calls `umzilaGuestContact({email})`.
- The popup line "We'll only use this for your gift" became "We'll use this for your gift and to keep your basket handy if you shop", so the promise stays true.
- Signed-in visitors are unaffected; the server ignores guest saves when signed in.

**Verified (local):** email given first, then a plate added later on the Velaphi page: the basket was saved with that email.

**Files:** `presence.js`, `index.html`.

---

## 2026-10-06 — Baskets tidy-up: 30-day window + nightly cleanup of expired guest baskets

**Asked for (founder):** keep logistics → Baskets from filling up with long-abandoned carts.

**Changes:**
- **Logistics → Baskets** lists only baskets changed in the last 30 days (`logistics.html` loadBaskets).
- **New pg_cron job** `delete-expired-guest-baskets` (daily 01:15 UTC) deletes guest baskets (`user_id` NULL) past `expires_at`. `save_guest_cart` sets that to 30 days after the last change.
- Signed-in buyers' carts are never deleted.

**Files:** `logistics.html`. **Migration:** `guest_baskets_cleanup_cron`.

---

## 2026-10-05 — Seller dashboard: delivered orders now move from Active to Past

**Reported (founder):** completed orders never leave "Active orders" on the seller dashboard.

**Root cause:** Past required this seller's `order_item_statuses` rows to be `delivered` **and** buyer-confirmed. On delivery-network orders the rider's PIN marks the *delivery* `DELIVERED` (`confirm-delivery-pin.js`) and never touches those rows, so no network order could ever become Past. The two lists also used different rules: Past checked only the item rows, while Active excluded an order only when both conditions held.

**Fix (`seller-dashboard.html`):** a single `isPastOrder()` drives both lists. An order is past when:
- its delivery is `DELIVERED`, `CANCELLED` or `RETURNED`; or
- the order is `Returned`; or
- it has no delivery row (e.g. self-arranged stores) and meets the old rule: delivered and buyer-confirmed.

The Past list labels each order Delivered, Cancelled or Returned.

**Parked on purpose (founder):** the service acceptance-window rework (about a 4 h window inside opening hours, reminders, alert staff instead of silently cancelling on expiry, instant confirm where possible). No accept-type services are expected for now. The `expire-overdue-service-acceptances` cron still cancels paid, unaccepted services after 24 h **without telling anyone or refunding**. Fix that before those services go live.

---

## 2026-10-05 — After-hours orders explained end to end; guest baskets, anonymous baskets and unfinished payments for staff

**Asked for (founder):** fix the after-hours gaps; show guest baskets (with contact details from checkout, and anonymous ones) plus unfinished payments to staff.

**After-hours, root cause:** the only after-hours handling was checkout's "store is closed" popup when Pay is pressed. Everything else ignored it:
- the checkout delivery target still promised "about 35 min";
- the success page, confirmation email and tracking page said nothing about the wait;
- admin/logistics flagged the overnight order as "Store not ready after 45 min".

**After-hours changes:**
- `checkout.html`:
  - the delivery target becomes "<Store> is closed — your order is made when it opens tomorrow at 09:00. You can still order now. Delivery takes about N min once it's ready." Opening hours are fetched with the seller info in `updateEstimatedDelivery`, and only for goods; services never get closed messaging.
  - The Pay path no longer waits on `updateEstimatedDelivery`, and the closed-store dialog reuses the store names already loaded (one less query on the Pay tap).
  - Agreeing to the dialog saves `ss_closed_order_note` for the success page; a fresh checkout clears it.
- `checkout-success.html` shows the note: "<Store> is closed right now and opens Tuesday 09:00. Your order is made when the store opens…".
- The confirmation email (`lib/complete-order-payment.js`, email content only, in its own try/catch; nothing about payment changed) adds the same note when a goods store is closed at payment time.
- New SQL helper `order_closed_store(order_id)` (internal) returns the closed goods store on an order that opens last. It feeds:
  - `get_delivery_tracking`, which now also returns `store_closed_name` / `store_opens_at` while the delivery is still PENDING. `track.html` then says "<Store> is closed right now — your order is safe and paid. It's made when the store opens (Tuesday 09:00)…".
  - `get_ops_board`, whose deliveries carry `store_closed` / `store_opens_at`. Admin Live now and the logistics Today board show "Store closed · opens Tue 09:00" and no longer count it as needing attention.

**Baskets, root cause:**
- guest carts only lived in the guest's browser;
- logistics Baskets read only signed-in buyers' `carts` rows;
- the Orders list hides `pending_payment` orders, so nobody saw people who pressed Pay and never paid.

**Baskets changes** (existing `carts` table, no new table):
- New columns `anonymous_id` (unique when set), `guest_email`, `guest_name` and `guest_phone`, plus a check that a row has a user or an anonymous id.
- A guest basket is written only through `save_guest_cart()`:
  - it is anon-callable and ignored when signed in;
  - it validates the id, size, email and lengths, and converts browser-shape items to the server shape;
  - an empty cart deletes the row.
- `clear_guest_cart()` clears it, and trigger `clear_guest_carts_on_paid` removes that email's guest baskets when an order turns paid.
- `presence.js` mirrors `ss_cart` for guests on every buyer page, only when it changed (`umz_cart_synced`; 5 s check plus storage events). For signed-in buyers it clears the guest row instead.
- Checkout attaches the details as they're typed (`umzilaGuestContact`), with a line under the email field: "We keep your basket with these details so we can help if your order doesn't go through."
- logistics → Baskets & unfinished payments, three lists:
  - 💳 Unfinished payments: `pending_payment` orders from the last 14 days, guests included, hidden once that email has paid since;
  - 🛒 Baskets with contact details: account or guest;
  - 👀 Anonymous baskets.

  Each item has a tap-to-email and tap-to-call link and Send Nudge where there's an email.

**Verified (local, real data):**
- Velaphi closed at night: the checkout strip showed "Velaphi Shisanyama is closed — your order is made when it opens tomorrow at 09:00".
- The success note rendered.
- `order_closed_store` returned Velaphi / 09:00 SAST for Velaphi orders.
- `get_ops_board` returns the new keys.
- A guest basket was saved within seconds and gained name, email and phone once typed. Invalid ids were ignored. Test rows were deleted.

**Not yet tested in the browser:** the logistics Baskets screen itself (it needs a staff sign-in); its syntax and queries were checked.

**Files:** `checkout.html`, `checkout-success.html`, `track.html`, `admin.html`, `logistics.html`, `presence.js`, `netlify/functions/lib/complete-order-payment.js` (email only).

**Migrations:** `guest_baskets_in_carts`, `after_hours_tracking`, `ops_board_store_closed`.

---

## 2026-10-05 — Buttons never look dead: instant Pay feedback, instant cart updates, page-switch bar

**Reported (founder):** in checkout the Pay button (and others) sometimes takes very long, with nothing visible happening, so they tap again and again. They want it faster, or at least a loading state, and the same for switching between stores and the home page.

**Root causes:**
- **Pay looked dead for the first steps.** The Pay button only showed its spinner *after* the account check, the store-hours check (2 queries) and saving the shipping details. Before that the button looked unchanged.
- **Extra taps could re-run the flow.** Only the order step was guarded, so extra taps re-ran the account step.
- **Cold starts landed on the Pay tap.** The first call to `generate-payfast-signature` after a quiet spell pays a cold start of about 1–2 s.
- **Back from PayFast left the button stuck.** Pressing back from PayFast restored the page with the button still disabled.
- **Cart buttons waited on the server.** Every + / − / remove / size change on cart.html waited for the account cart save AND a `validate-cart` call before the screen changed.

**Changes:**
- **checkout.html Pay buttons** (new card and saved card, desktop and mobile):
  - `setPayStage()` turns the button into a spinner with a label on the very first tap: "Checking your order…" → "Securing your order…" → "Opening secure payment…" (or "Charging your card…" → "Paid ✓");
  - `payBusy` ignores every extra tap;
  - `finally` restores the button unless the page is leaving;
  - `pageshow` (back from PayFast) un-sticks it;
  - the label sync no longer overwrites a stage label.
- **Function warm-up:** checkout sends a no-op GET to the payment functions on load (`generate-payfast-signature`, `validate-cart`, `get-delivery-quote`, `charge-payfast-token`) to warm them up, so the Pay tap doesn't pay the cold start. The PayFast functions are untouched; a GET returns 405 before doing anything.
- **cart.html:**
  - quantity, size and remove update the screen and the local cart instantly (measured 70 ms);
  - the account-cart save and the code re-check run in the background, collapsed for rapid taps;
  - "Proceed to Checkout" shows "Opening checkout…" with a spinner while it finishes any pending save.
- **presence.js:** a thin top progress bar appears the moment any link to another Umzila page is tapped (store ↔ home, back arrows, Check out). `umzilaNavigating()` shows the same bar for JS redirects (script.js, cart.html).

**Verified (local):**
- Pay reacts on the first tap with "Checking your order…".
- 3 rapid taps ran the flow once, and the button restored after a failed validation.
- The cart + updated in 70 ms, and the checkout button showed its busy state.
- The nav bar appears on link taps.
- No page errors.

**Files:** `checkout.html`, `cart.html`, `presence.js`, `script.js`.

---

## 2026-10-05 — Store pages served from the CDN; store visitor tracking (Nceks included); double-counted clicks fixed

**Asked for (founder):** cache the store pages next. They also couldn't see users on Nceks's custom store.

**Root causes:**
- **No tracking on store pages.** The live counter already worked on Nceks, but store pages (`shop.html` and bespoke storefronts) don't load `script.js`, so they never recorded a store visit, a product open or an add-to-cart. Admin and the store owner had no way to see who visited a store.
- **Every click and add was counted twice.** `script.js` `trackEvent` inserted every `product_click` / `add_to_cart` into `user_events` itself AND through `track-engagement.js`. 110 of the last 114 such events were pairs.

**Changes** (details in [docs/systems/site-speed.md](systems/site-speed.md)):
- New `netlify/functions/get-store.js`: one store's public profile, products, hours rows, open/closed status and sponsored ids, CDN-cached for 60 s per slug.
  - `shop.html` and `ncekeniquads/index.html` fetch it in parallel with the config, keep their direct-query fallbacks, and re-check open/closed live.
  - It returns only public seller columns. `shop.html` used to read `sellers.*`, which includes the owner's email and pickup pin.
- `presence.js` `umzilaTrack()` records `store_view`, `product_click` and `add_to_cart` on both store pages. Counter events go only through `track-engagement`.
- `script.js` no longer double-inserts counter events, and the historical duplicates were removed.
- Where it shows:
  - admin Sellers intelligence: "Store visits (30d)" with distinct people;
  - admin Live now: store names instead of slugs;
  - seller dashboard → Analytics → "Store visitors" (on your store now, 7- and 30-day visitors, 30-day visits) via the new `get_my_store_traffic()`, own stores only.

**Verified (local, real data):**
- Velaphi store: `get-store` loaded, then one `store_view` row, one `product_click` and one `add_to_cart`, each logged once.
- Nceks loads its rides and records a `store_view`.
- The legacy `?shop=` link uses the direct path.
- An unknown slug shows "Store not found", and a malformed slug gets a 400.
- `get_my_store_traffic` works for the Nceks owner and refuses another store.
- No page errors.

**Files:**
- New: `netlify/functions/get-store.js`.
- Changed: `shop.html`, `ncekeniquads/index.html`, `presence.js`, `script.js`, `admin.html`, `netlify/functions/admin-analytics.js`, `seller-dashboard.html`.
- Migrations: `user_events_dedupe_double_logged_clicks`, `live_visitors_store_names`, `get_my_store_traffic`.

---

## 2026-10-05 — Speed for 2,000+ visitors: WebP images, CDN catalogue, skeletons, live visitor counter

**Asked for (founder):** could Umzila handle 2,000 people at once? Can admin see how many people are on the site right now, signed in or not? Make everything as fast as possible without breaking anything. (They thought the images were already WebP. Only the Velaphi/Nceks designed images were.)

**Root causes:**
- **Images:** 361 of the store images were PNGs of 1–3 MB (about 590 KB on average), and cards loaded them full size. That's 8–10 MB of Supabase egress per home visit; the free plan allows 5 GB a month.
- **Database calls:** about 14 Supabase calls per home visit, some sequential:
  - the catalogue join and all variants;
  - 6 filter queries, 2 of them always 400 (`products.type` / `color` don't exist);
  - stores, a product count and 3 ad reads.
- **Waiting before loading:**
  - every page waited on an uncached Netlify function (`get-client-config`) before loading anything;
  - index.html loaded supabase-js twice, once render-blocking in `<head>`, unpinned and so only briefly cached;
  - the 3840 px hero images were up to 470 KB.

**Changes** (full write-up: [docs/systems/site-speed.md](systems/site-speed.md)):
- **Images:**
  - all 444 referenced images converted to WebP (`<name>.w1280.webp`, plus a `.w480.webp` card thumbnail; banners `.w1600`, logos `.w512`): 214.7 MB → 16.6 MB, and 690 rows switched;
  - originals kept, with the rollback map in `docs/design/product-images/optimize-map-2026-10-05.json`;
  - cards, suggestions, small thumbnails, cart/checkout/profile thumbnails and store-page cards load the 480 px thumbnail (`thumbUrl`, with a fallback to the full image);
  - new uploads (seller dashboard and admin) are shrunk in the browser by `image-upload.js`, with unique names and a 1-year cache.
- **Security fix found on the way:** any signed-in user could overwrite any file in `shop-assets`. Writes are now only for that store's owners (`my_seller_ids()`) or admins.
- **Catalogue:**
  - new `get-catalog.js` is CDN-cached for 60 s and returns products, variants, stores and ads;
  - the download starts as `script.js` parses, and it feeds `loadProducts`, the filters, the sponsored boost and Featured Shops, each with a fallback to its old query;
  - a guest home visit now makes **1** Supabase call (the visitor heartbeat), down from about 14.
- **Config:** `get-client-config` is CDN-cached, so there is no function cold start per page.
- **index.html:** supabase-js is pinned to `@2.117.2` everywhere, so it's cached for a year. The `<head>` preloads supabase-js, the config, the catalogue and the first hero slide, and the blocking duplicate is gone.
- **Skeletons:** the 3 curated rows show skeleton cards until the products arrive, and the always-hidden legacy rows no longer flash their headings.
- **Hero images:** shrunk to 1600 px (92 KB / 134 KB); `umzila.webp` went to 480 px (8 KB). Hero slides after the first load after the page; `netlify.toml` caches the site images.
- **Live visitor counter:**
  - `presence.js` sends a heartbeat on every buyer page to `touch_presence`, which writes the UNLOGGED `site_presence` table;
  - `get_live_visitors()` is staff-only;
  - admin → Live now shows "N on the site now · X signed in · Y guests" plus the top pages.

**Verified (local, real data, throttled phone):**
- Home shows skeletons immediately and real cards next, with no page errors.
- Cards request `.w480.webp` and the product modal the `.w1280.webp`.
- The guest home made exactly one Supabase REST call.
- The store page loads the thumbnails.
- `image-upload.js` turned a 9.6 MB PNG into a 205 KB WebP plus a 6 KB thumbnail; a video was uploaded untouched.
- Storage policy: own store folder allowed, another store's folder refused.
- `get_live_visitors` counted the test browsers by page; anon can't call it or read the table.

**Follow-up fix after deploy:**
- **Symptom:** live card photos stayed as placeholders.
- **Cause:** with the config and catalogue preloaded, the first render now happens *before* DOMContentLoaded, where `setupLazyLoading()` wraps `renderAll`, so those images were never observed.
- **Fix:** `setupLazyLoading()` now also observes the `img[data-src]` already on the page.

**Files:**
- New: `netlify/functions/get-catalog.js`, `presence.js`, `image-upload.js`, `docs/design/product-images/optimize-all.js`, `docs/systems/site-speed.md`.
- Changed: `netlify/functions/get-client-config.js`, `script.js`, `index.html`, `style.css`, `shop.html`, `cart.html`, `checkout.html`, `checkout-success.html`, `profile.html`, `track.html`, `ncekeniquads/index.html`, `seller-dashboard.html`, `admin.html`, `netlify.toml`, every page's supabase-js tag, hero/logo images.
- Migrations: `site_presence_live_visitors`, `site_presence_revoke_anon_read`, `shop_assets_owner_only_writes`.

---

## 2026-10-05 — Curated home page: Velaphi plates are the star, Nceks the experience

**Asked for (founder):** Velaphi items rank higher and other stores lower (except Nceks); the home page looked cluttered (hair, then noodles, then a R100 plate). Plates should be the star; rename rows to highlight "Workshop Shisanyama" and "Xperience of a lifetime with Nceks"; "Under R100" should be items that complement the store (e.g. Milky Pie), not a random tub of oats. Fewer, curated rows.

**Changes (`script.js` `HOME_CURATION`, `index.html`, `style.css`):**
- **Home rows**, down from 11 generic rows to 3 curated ones:
  - **🔥 Workshop Shisanyama** (Velaphi, cheapest plate first, "Order from Velaphi →");
  - **🏍️ Xperience of a lifetime with Nceks** (rides, then gift vouchers, "Book a ride →");
  - **🥤 Under R100 — goes with your plate** (Velaphi's under-R100 plates, then desserts, drinks, snacks).
- The other rows (Hot Deals, Trending, New Drops, Back to School, Best Sellers, Clothing, Food, Services, Accessories, Beauty) are hidden; their code is kept. Other stores are reached through Featured Shops / All Shops, the category bubbles and search.
- **Ranking everywhere:** `computeScore()` adds `storeBoost()` (Velaphi +1000, Nceks +600), so they lead in search, categories, "See all" and the default "popular" sort. Featured Shops lists Velaphi, then Nceks, first.
- **Hero carousel:** trimmed to the Velaphi and Nceks slides. The laundry slide linked to "FreshFold", which isn't on Umzila. The Hot Deals bubble now opens the full Hot Deals list (its row is hidden).
- **Bug avoided:** `showFilteredView()` hides home rows by a fixed list, so the new rows were added to it (otherwise they'd sit above search/category results).

**Verified (headless, local, real products):**
- Phone and desktop show the 3 rows in order, Featured Shops leads with Velaphi and Nceks, and "goes with your plate" starts with the R70 plate, then Milky Pie.
- Food category lists all Velaphi plates first; the rows hide in results and return on Back. No page errors.

**Fix (same day):** "Book a ride →" / "Order from Velaphi →" showed an "All items" list (plates) instead of the store page — the global `.section-see-more` click handler intercepted every link with that class. It now ignores links without `data-section`.

**Note:** the "BEEF & WORS + 4 wings" plate is hidden as sold out — its product stock is 50 but its "One Size" option stock is 0 (sold-out rule uses the option). Left as the seller set it.

**Files:** `script.js`, `index.html`, `style.css`.

---

## 2026-10-05 — Multi-drop edge cases tested; orders offered to an on-trip rider when nobody else is free

**Asked for (founder):** test edge cases:
- new / returning-not-signed-in / signed-in buyers;
- orders arriving minutes apart (while the rider heads to the store, while at the store, ~10 min after collecting);
- "while it's still us delivering, we should be able to accept an order as it comes in, no matter where we are or how many orders".

**Change:** `lib/batch-dispatch.js#offerDelivery()` is the one rule for offering a ready order, used by Mark Ready (`advance-delivery-on-fulfillment.js`) and every heartbeat sweep:
1. add it to a trip under the normal rules;
2. else a free rider;
3. else — no free rider — offer it to an on-trip rider anyway (**relaxed**: no 5-order or 60-min cap; existing customers keep the 8-min protection; with 5+ orders the new stops go at the end).

`respond-to-driver-offer.js` re-plans relaxed offers in the same mode. Rider screen: an order added while the rider is already at the store joins the visit (no second "I'm at the store").

**Verified — one simulated shift, real database + real function code** (real payment-completion path `completeOrderPayment`, real `driver-heartbeat` for rider movement + sweeps, rider token mocked in-process; test rows removed; rider, product stock and the test buyer's saved cart restored). **32/32:**
- **Buyers:**
  - new guest: delivery created, no account, private-link tracking, checkout note visible;
  - returning buyer not signed in: order + delivery linked to their verified account;
  - signed-in buyer: delivery on their account.
- **Timing:**
  - order 2 added while the rider is still heading to the store;
  - order 3 added while the rider is at the store, joining the same visit;
  - partial collection;
  - order 4 ~10 min after collecting while driving → offered (relaxed) and accepted, the drop in progress kept first, back to the store before its drop.
- **Rider choices and safety:**
  - a declined order is not pushed back onto that rider;
  - two simultaneous sweeps → exactly one offer;
  - a stale screen gets 409;
  - a wrong PIN is refused.
- **Customers:** each saw the live map only on their own turn, "order/s ahead" while waiting; all 4 delivered with their own PINs; trip completed; rider paid for 4 deliveries (R139.28).
- **Regression:** founder scenario 29/29 and planner units 8/8 still pass.

**Files:** `netlify/functions/lib/{batch-dispatch,route-insertion}.js`, `netlify/functions/{advance-delivery-on-fulfillment,respond-to-driver-offer}.js`, `logistics.html`, `docs/systems/ops-panels.md`.

---

## 2026-10-05 — Multi-drop trips: riders carry up to 5 orders; priority delivery at checkout

**Asked for (founder):** riders take several orders per trip (win on volume), following the delivery spec (§31–35: optional additions, insertion points, underway riders). Rules confirmed:
- up to 5 orders per trip;
- an added order may make anyone already on the trip at most **8 min** later;
- the rider earns the full delivery price per added order;
- orders at one store are collected in one visit;
- drop-off order is the most efficient whole trip (not simply closest first);
- priority goes first unless a close drop costs it ≤ 8 min.

Customer side:
- A waiting customer sees "picked up" plus "There is an order/s ahead of you" (no count; not for priority).
- The live map appears only once the rider is heading to *them*.
- Priority must be easy to add and visible, with a **?** saying only that it arrives first.

**Was:** batching appended to the end of a moving rider's route, but `advance-route.js` and the rider screen handled one delivery per route, so an added order got stuck. On 2026-10-04 it was switched off and busy riders were skipped.

**Now:** see [docs/systems/ops-panels.md — Multi-drop trips](systems/ops-panels.md).
- `advance-route.js` is stop-driven (current stop, same-store visit groups, `stopId` guard).
- New `lib/route-insertion.js` planner (whole-trip optimisation, 8-min rule, priority rule, 5-order cap).
- `lib/road-distance.js#getRoadMatrix` (one ORS matrix call, every pair cached).
- `lib/batch-dispatch.js` uses the planner, has `sweepWaitingDeliveries()`, and is ON again.
- `respond-to-driver-offer.js` re-plans and applies on accept, then immediately offers other waiting orders to this rider (two orders from one store reach one rider within seconds).
- `driver-heartbeat.js` runs the sweep.
- Rider screen: "Trip · N orders · Stop x of y", the store visit with one bag per customer's full name, "Then" list, "Add to your trip" offer at the top.
- Tracking: per-order stops, `orders_ahead`, "Order picked up".
- Checkout: priority toggle + **?**.
- Logistics Today: "On a trip · N orders".

**Verified:**
- Planner unit runs: same-store merge; opposite directions; 8-min rule; priority close/far; 6th order refused.
- Rolled-back SQL: `apply_route_sequence` re-orders and refuses to move a started stop or drop one.
- **End-to-end on the real database and real function code** (rider token mocked in-process; test rows removed; rider restored):
  - **Founder's scenario:** 29/29 — offer A → accept → B offered as an addition at once → accept → A,B collected in one visit → near A first → B "picked up · order/s ahead", no rider visible → A live → A's PIN → B "heading your way" + live → B's PIN → trip done, rider paid R70.
  - **Priority variant:** 29/29 — far priority B delivered first, A sees "ahead", rider paid R70 (priority fee kept by Umzila).
  - **5-order trip:** a 6th order not added, all 5 PINs, paid R172.40.
- Headless 390 px: store-visit card, second drop, "Add to your trip" offer at the top; checkout priority toggle +R15, ? tooltip, fee R34.46 → R49.46 (quote stand-in locally — no ORS key on this machine).

**Files:** `netlify/functions/{advance-route,respond-to-driver-offer,driver-heartbeat,get-delivery-quote}.js`, `netlify/functions/lib/{route-insertion (new),batch-dispatch,road-distance}.js`, `logistics.html`, `track.html`, `checkout.html`. Migrations: `multi_drop_routes_core` (`driver_offers.insertion`, `get_route_plan_input`, `apply_route_sequence`, `find_batchable_routes` v2), `delivery_plan_point`, `driver_board_multi_drop`, `tracking_multi_drop` (+ ops board trip count).

---

## 2026-10-04 — Rider pay follows the delivery price

**Asked for (founder):** change rider pay to reflect the new R34–R45 delivery price.

**Was:** R4 + R4/km (min R20) + R10 per extra stop + R1.50/min over 30 min (`formula_v1_2026_09_17`) — e.g. the 16 km test route paid R49.92.

**Now:** per delivery on the route, the same band as the customer price — R34 for the first 3 road-km + R0.40/km (the quote's road distance), +R3 per extra store, max R45; R39 if the distance is unknown; paid even when the customer got free delivery. `compute_driver_payout_on_route_completion` (authoritative, method `delivery_price_band_2026_10_04`, per-delivery lines in `calculation_basis`) and `lib/payout-formula.js` (offer estimate, now built on `lib/delivery-price.js`). Verified in a rolled-back re-run of the founder's completed test route: R39.22 (was R49.92); JS estimate 16 km → R39.22, 2 km → R34. Existing payout rows unchanged. Admin pricing text updated.

**Files:** `netlify/functions/lib/{payout-formula,delivery-price}.js`, `netlify/functions/get-delivery-quote.js`, `admin.html`; migration `rider_payout_matches_delivery_price`.

---

## 2026-10-04 — Delivery price R34–R45 by distance; saved address priced on load

**Reported (founder):** signed in with a saved address, checkout showed the flat R42.50 (and no delivery target / time saved) until the address was re-picked. Price too high to compete (~R68 to Reservoir Hills) — wanted R34 minimum, R45 maximum, around R39 for the Umgudulu direction.

**Root causes:**
- The saved address filled the form as text only — no coordinates — so no live quote was requested until the buyer re-picked a suggestion. Profiles have `saved_address_geo` but nothing ever wrote it (0 of 19 profiles).
- The quote price was the rider-payout estimate × (1 + margin), uncapped.

**Changes:**
- Checkout locates the saved address on load (`useSavedAddressLocation`, single-flight, runs once both cart and profile are known): the saved pin if present (EWKB hex decoded in the browser), else a geocode of the text → live quote → price, delivery target and time saved show immediately. Each order now stores the picked location on the buyer's profile (`saved_address_geo`) for next time.
- New `netlify/functions/lib/delivery-price.js`: **R34 for the first 3 road-km, +R0.40/km after, max R45** (bundles/overflow included); fallback without a distance **R39** for every size. Used by `get-delivery-quote.js` (live price) and `validate-cart.js` (fallback + clamp); `checkout.html` mirrors the fallback. Examples: 2 km R34 · 10 km R36.80 · 16 km R39.22 · 20 km R40.80. Rider payout unchanged; admin's pricing panel explains that `margin_percent` no longer sets the customer price.

**Verified:** headless Chrome, fake signed-in buyer with saved "34 Umgudulu Rd": with a saved pin → R39.22, "Delivery target: about 57 min", time saved shown, only the quote call; text only → geocode + quote → same. Guest Berea → R34.46. No page errors.

**Files:** `checkout.html`, `admin.html`, `netlify/functions/{get-delivery-quote,validate-cart}.js`, `netlify/functions/lib/delivery-price.js` (new).

---

## 2026-10-04 — Log out on phones, hamburger "Profile" goes to the profile, delivery target from road distance

**Reported (founder):** no way to log out once signed in; the hamburger menu's "Profile" opened the login popup even when signed in; where does "estimated delivery 2–4 hrs" come from? — wanted: road distance × 2 min/km + 25 min, worded as a target, not a guarantee.

**Root causes / changes:**
- Hamburger: `updateAuthUI` only relabelled the item; its click always opened the login modal. Signed in it's now **My profile** (→ profile.html). Log out lives only on the profile page (founder: not a standalone menu item).
- profile.html hid its "Log out" button at ≤600 px, so phones had no logout anywhere — now shown (compact).
- Checkout ETA strip used the store's own "ready within" text mapped to fixed ranges ("1 hour" → "~2–4 hours", "Same day" → "today"…; before that "usually within 1–3 days") — no distance at all. Now: **Delivery target: about N min** = live quote road km × 2 + 25 (same road route as the price), with "We aim to get it to you in this time or sooner — a target, not a guarantee." Before an address: "Add your address to see your delivery time"; services-only carts hide it. Recomputed whenever the quote changes.

**Verified:** headless Chrome — guest menu → Sign In opens login; fake signed-in session → "My profile"; no page errors. Checkout with a Berea address → "Delivery target: about 33 min".

**Files:** `index.html`, `script.js`, `profile.html`, `checkout.html`.

---

## 2026-10-04 — Seller orders auto-refresh + product-first cards, notes everywhere, widget clears after delivery, one job per rider, seller activation by application

**Reported (founder):** the test item (said to be at 0) was still orderable; the home widget stays after delivery; seller orders need manual refresh and should lead with what was ordered (buyer's full name to tell orders apart at pickup); checkout notes should show everywhere; can a rider take several orders at once / multi-stop routes?; switch seller activation to the application's account; hide the test item; free delivery off.

**Findings & changes:**
- **Stock was right:** 2 → 0 after the two founder test orders; it was restocked to 3 for the saved-card test and the third order came after that (now 2). The test item is now hidden, stock 0, free delivery off.
- **Home widget** re-checks every minute while the page is open and shows "Order delivered ✓" for only 5 minutes after the PIN (was 2 hours; and it never updated without a reload).
- **Seller dashboard orders:** refresh themselves every 3 minutes and when the tab is reopened ("Updates automatically · last checked …"), with a "🛎 New order — <name>" alert and a highlighted card. Each card now leads with the products (big "2× Quarter chicken & chips", size), labelled "For <buyer's full name>" + time + short ref, the buyer's note highlighted, and phone / area / amount / paid on one small line.
- **Checkout note everywhere:** seller cards, rider job screen (already), logistics detail (already), admin → Deliveries (new "Customer & note" column), customer profile order card ("Your note"), tracking page (`get_delivery_tracking` now also returns `delivery_note`), confirmation + seller emails (already).
- **Several orders per rider — not safe yet, now prevented:** an order with several stores (one customer) works end-to-end. But (1) the batching path (`lib/batch-dispatch.js`) could offer a moving rider a second customer, while `advance-route.js` and the rider screen only progress ONE delivery per route — an accepted batch would leave the added order stuck; (2) `find_nearest_eligible_drivers` didn't skip riders already on a route or holding an open offer, so a busy rider could get a second route and the rider screen would show only the newer one. Batching is switched off (`BATCHING_ENABLED = false`) and busy riders are skipped; waiting orders go to the next free rider (the heartbeat re-offers them). Proper multi-drop routes = a follow-up build.
- **Seller activation (payfast-itn.js):** the enrollment payment now activates the store linked to the application (`sellers.application_id`, set by initiate-seller-enrollment) instead of looking the user up by `profiles.email` (user-editable).

**Files:** `index.html`, `seller-dashboard.html`, `admin.html`, `profile.html`, `track.html`, `netlify/functions/payfast-itn.js`, `netlify/functions/lib/batch-dispatch.js`; migrations `tracking_returns_delivery_note`, `one_job_per_rider_until_multi_drop`.

---

## 2026-10-04 — Checkout pay section redesigned (save card by default, named cards); saved cards can't be hijacked via profile email

**Asked for (founder, after confirming saved-card payments work live):** make people more likely to save their card, let them name it and pick it by name next time, confirm whether several cards can be saved, and make the bottom of checkout uncluttered and flowing — no thinking about boxes.

**Multiple cards:** yes — every saved card is its own `payment_methods` row (one PayFast token each, unique per user+token), so naming matters.

**What changed (checkout.html):**
- One "How do you want to pay?" panel: saved cards listed by nickname ("Last used …"), most recent preselected, plus "A new card". New card → "You'll type your card on PayFast next", a **Save this card** switch that is **on by default**, and a **Card nickname** field right under it (hidden if the switch is off).
- One button matching the choice ("Agree & pay" / "Agree & pay with FNB debit"; phone bar "Pay with FNB debit"). Terms are agreed by pressing it — the line sits right above it (and next to the phone pay bar); the old checkbox is kept hidden and ticked on press so validation and `terms_accepted_at` are unchanged.
- Order note became "+ Add a note for the store or rider". "Send me deals from Umzila shops (unsubscribe anytime)" is pre-ticked (POPIA allows this for a buyer's own purchase, with an easy opt-out).
- Tokenizing now follows the switch (it used to be forced for anyone with a saved card); the nickname is only stored when saving.
- Guests can save too: the token stays on the order and is added to their saved cards when they confirm that email (`claim_my_email_orders`).

**Security fix (complete-order-payment.js):** after payment it linked a guest order — and saved the guest's card — to whichever account had that email in `profiles.email`, a field users can edit. Someone could set their profile email to a victim's and receive the victim's saved card (chargeable). Now only an account that proved the email by confirmation link (`verified_user_id_for_email`, service-role only) is linked, and a signed-in buyer's order is never moved.

**Verified:** PayFast token lookup (read-only) accepted our signature on live and the founder's saved-card payment succeeded. Headless Chrome 390/1280 px: guest (switch on, nickname, one "Agree & pay"); signed-in with 2 fake saved cards (named + unnamed fallback "Card added …", most recent preselected, button "Agree & pay with FNB debit", "A new card" reveals switch + nickname, switch off hides nickname); no page errors.

**Not changed (flagged):** `payfast-itn.js` seller-enrollment activation also finds the user by `profiles.email`; left alone (PayFast ITN rule) — worth switching to the application's own user id.

**Files:** `checkout.html`, `netlify/functions/lib/complete-order-payment.js`; migration `verified_owner_for_cards_and_orders`.

---

## 2026-10-04 — Every paid delivery order now reaches a rider; seller "Fulfillment" dropdown removed

**Reported (founder's 2nd live test, signed in, R5 free-delivery item):** paid, showed on the seller dashboard with a Pending/Packaging/Fulfilled/Delivered/Returned dropdown (makes no sense for a seller), never appeared in logistics, and stayed "Pending" in the buyer's profile.

**Root cause:** the order was saved with `delivery_quote_id = null` although a valid quote for the same buyer existed 24 s earlier. In a signed-in checkout the saved cart can finish loading while the quote request is in flight; `ensureFreshQuote()` then saw a quote that no longer matched the cart, didn't ask again, and sent no quote. `create_delivery_on_payment` only created a delivery when `delivery_quote_id` was set → no delivery → nothing for logistics/riders, and the seller dashboard fell back to the legacy dropdown (it shows "Mark ready" only for orders with a delivery). Choosing in that dropdown then wrote `order_status = 'Pending'` over `'paid'` — why the profile said Pending. Same hole for any order without a live quote (e.g. stores without a pickup pin).

**Fixes:**
- `create_delivery_on_payment`: a paid order with a delivery address and physical items **always** gets a delivery. With no quote attached, it creates a stand-in quote (`destination_snapshot.source = 'payment_fallback'`, fee = what was charged, distance = straight line ×1.3 from the first store's pickup pin, used only for rider ranking/payout) and links it. Stores delivering themselves within `self_arranged_radius_km` are skipped (same rule as `get-delivery-quote.js`).
- Checkout: `ensureFreshQuote()` asks once more for exactly this cart when the in-flight quote no longer matches.
- Seller dashboard: no dropdown. A seller sees **Mark Ready for Pickup**, then "✓ Ready for Pickup" + the delivery stage ("Finding a rider", "Rider on the way to you", "Out for delivery", "Delivered to customer"…). Never writes `orders.order_status`.
- The test order was repaired: status back to `paid` (payment confirmed by PayFast) → delivery created (PENDING, waiting for the store).

**Verified:** rolled-back DB test on the real order → quote linked, delivery PENDING with tracking token, 1 order item. Headless checkout (picked and typed address) → order insert carries `delivery_quote_id` in both (the typed case previously never reached the insert).

**Still to do (ops):** only Sweet Corner and Velaphi have a pickup pin; deliveries from other stores are created but can't be offered to a rider until the store's pickup location is set — they show on the logistics Today board as "No rider".

**Files:** `checkout.html`, `seller-dashboard.html`; migrations `every_paid_delivery_order_gets_a_delivery` (+ `_fix_status`, `_skip_self_arranged`).

---

## 2026-10-04 — Admin revamp: grouped menu, "Live now" strip, phone layout

**Asked for (founder):** admin needs the same revamp as logistics (faster, more accurate, better on mobile).

**What was wrong:** the dashboard's "Pending Orders" counted every order still at `order_status = 'paid'` — including ones already delivered by the network and seller enrollment fees — and fetched the rows to count them. On phones, 16 flat menu items lived in a hidden drawer, the header showed a product search on every section, and many sections use inline multi-column grids and wide tables that overflowed the screen.

**What changed:**
- Dashboard **Live now** strip (same `get_ops_board()` as logistics, every 30 s while on the dashboard): open deliveries, needing attention (with reason), delivered today, riders online, and the top items needing attention — with a jump to Delivery Ops. The "Pending Orders" card became **Open Deliveries** from the same data; `updatePendingCount()` no longer queries.
- Sidebar grouped: Overview · Delivery · Sellers · Catalogue · Orders · Growth · System.
- Phone: bottom bar Home / Delivery / Shops / Products / Menu (drawer); header shows the current section's name (product search only on Manage Products); inline grids stack, KPI cards 2-across, wide tables scroll inside themselves, detail modals become bottom sheets, toasts sit above the bar. No sideways page scroll (checked at 390 px).

**Verified:** headless Chrome with stubbed data at 390 px and 1366 px — Live now renders with the attention reason, menu groups, bottom bar switches sections, Service Areas has 0 px horizontal overflow; no page errors.

**System doc:** [docs/systems/ops-panels.md](systems/ops-panels.md) — rider board, ops board, attention rules, gotchas.

**Files:** `admin.html`, `docs/systems/ops-panels.md`.

---

## 2026-10-04 — Logistics panel revamp: live "Today" board, real order status, safer edits, mobile layout

**Asked for (founder):** logistics needs a revamp — faster, more accurate, better looking and interactive on mobile.

**What was wrong (accuracy):**
- Logistics staff can't read `deliveries`, so the panel had no idea where an order was: every network order sat at "Pending" (`order_status = 'paid'` was shown as Pending) even after delivery. Seller enrollment payments (also in `orders`) showed up in the delivery queue.
- **Changing an order's status rewrote the whole row**: `saveOrder()` set `orders.user_id` to the rep (the customer lost the order from their profile), rewrote `payment_status`, and wrote "Pending" over `paid`.
- The order detail recomputed totals in the browser from item fields that differ between order types (often R0) instead of the charged `orders.total`. Delete was offered on paid orders.
- Leaving the Deliver tab stopped the rider's GPS heartbeat + offer polling.

**What changed:**
- New staff-only RPC `get_ops_board()` (admins or active logistics/admin `user_roles`, same rule as `orders_manage_staff`): every open delivery + the last 2 days, time in current state (last `delivery_events` row), stores, customer, area, rider; riders (online = heartbeat within 3 min, on a route, last seen); and a delivery-status map per order.
- **Today** (replaces Overview): KPIs (open deliveries, needing attention, delivered today, riders online, paid orders + sales today), a "Needs attention" list with the reason (no rider for 3+ min, offer unanswered, store not ready after 45 min, long pickup/trip, PIN locked, failed), lanes (waiting for store → finding a rider → rider collecting → on the road), riders, delivered today. Auto-refreshes every 15 s; tap a card for the order.
- **Orders**: status = the live delivery state when there is one (else the legacy status); filters Needs action / In progress / Delivered / Cancelled / All with counts; seller fees tagged, not queued; History uses the same real state. Detail: live status + time + rider + the reason it needs attention, Call / WhatsApp / Map buttons, delivery instructions, "Charged" = stored total, manual status buttons only for orders not in the delivery network, Delete hidden for paid orders.
- `saveOrder()` on an existing order no longer writes `user_id`, `created_at` or `payment_status`, and writes `order_status` only when a rep actually changed it.
- Faster: orders query selects only the columns used and skips unpaid checkouts server-side; products for the order form load in the background.
- Mobile: bottom bar Today / Orders / Deliver / Tasks / More (sheet: history, baskets, stores, analytics, settings, sign out), card-style order rows, compact header; refreshed tokens.

**Verified:** `get_ops_board()` as the logistics test account returned the real delivery and rider. Headless Chrome with stubbed data at 390 px and 1366 px: Today (KPIs, attention reasons, lanes, riders), Orders filters/counts, detail, More sheet — no page errors.

**Files:** `logistics.html`; migrations `ops_board_for_staff`, `ops_board_drop_ready_items`.

---

## 2026-10-04 — Rider app rebuilt: the rider sees the customer, the customer sees the rider's name

**Reported (founder):** the rider "sees nothing" yet they're the one moving — they need all the customer's details; the customer should only know the rider's name.

**Root cause:** the rider panel (`logistics.html` → Delivery) only ever showed a store name and "Navigate" buttons — it never loaded the customer (name, phone, address, instructions), the order number, the items to hand over, or the store's phone. It also made ~6 separate queries per 10 s refresh, only polled while the Delivery tab was open (offers were missed on any other tab), showed "offline" after a reload while dispatch still had the rider online, and used low-accuracy one-off GPS fixes every 30 s.

**What changed:**
- New RPC `get_driver_board()` (SECURITY DEFINER, caller's own driver row only): offers (payout, expiry, store(s) + area, drop-off area, distance/time, item count, parcel size — never the customer's identity) and the active route with every stop's store (name, address, phone), items (+ collected), coordinates, and for the drop: customer name, phone, address, area, postal code, delivery instructions/notes, order ref, PIN-locked flag. Customer contact details exist only while the route is active.
- Rider screen rebuilt (mobile-first): online switch that resumes the real state on load; GPS as a continuous high-accuracy watch with a status line (blocked / weak / good); offers with countdown, Accept/Decline, vibration + beep and a badge on the Delivery tab even when on another tab; job view with a stepper (stores → customer), big Navigate (Google Maps directions to the exact pin) / Call / WhatsApp buttons for store and customer, item checklist, delivery instructions highlighted, sticky main action ("I'm at the store" → "Collected — continue" → "Start trip to customer" → "I've arrived" → PIN). Heartbeat every 12 s on the way to the customer (30 s otherwise). Server actions unchanged (`advance-route`, `confirm-delivery-pin`, `respond-to-driver-offer`, `driver-heartbeat`).
- Customer: `get_delivery_tracking` also returns `driver_name` (first name only); `track.html` shows "🛵 Your rider: <name>" and uses it in the headline.

**Verified:** `get_driver_board()` as the test rider on the real (temporarily re-opened, rolled back) route returned store, items, customer name/phone/address. Headless Chrome (390 px) with stubbed data rendered every stage — offline, waiting, offer, go to store, at store (checklist), picked up, driving, PIN — with no page errors. `track.html` on the real order shows "Your rider: Ntando".

**Files:** `logistics.html`, `track.html`; migration `driver_board_and_driver_name`.

---

## 2026-10-04 — Email confirmation on: signing in now proves you own the email

**Asked for (founder):** a buyer signed in with the order's email should be able to track from their profile without hunting for the email link; turn on "Confirm email" so future accounts confirm, and past accounts go through confirmation the next time they sign in.

**Root cause of the gap:** Supabase "Confirm email" was off — every account was auto-confirmed within a second of creation (no email ever sent), so an account's email proved nothing. Anything matched by email was therefore readable by whoever registered that address first: guest orders (orders RLS matched `auth.email()`), discount codes / gift vouchers (matched `profiles.email`, which users can edit themselves) and newsletter subscriptions.

**What changed:**
- **Supabase Auth → "Confirm email" turned ON** (by the founder in the dashboard). Past accounts: `email_confirmed_at` reset so they confirm on their next sign-in (existing sessions keep working).
- New `public.my_verified_email()`: the caller's email only if it was confirmed by a link (confirmed > 10 s after the account was created — auto-confirmed and admin-created accounts don't count).
- RLS now uses it: `orders` ("by uid or verified email"), `discount_codes` (own codes by verified email or profile id), `subscribers`.
- New `claim_my_email_orders()`: a verified buyer's guest orders (same email) get `orders.user_id` / `deliveries.customer_id` set to them. Called by profile, the homepage widget and `track.html` — so profile tracking and the widget work on any device once the email is confirmed. (`claim_order_with_token` still links via the private link without waiting for confirmation.)
- `handle_new_user` fills `profiles.email/first_name/last_name` from the sign-up (there's no session yet when confirmation is on, so the browser can't).
- Every sign-up passes `emailRedirectTo` = the current page (checkout comes back signed in; the saved code re-applies on load) and, without a session, shows "we sent a confirmation link to …" instead of closing. Every sign-in that fails with "Email not confirmed" re-sends the link and says so: main modal (`script.js`), checkout (code-box panel, account card, inline sign-in), mystery gift (`index.html`), `login-admin.html`. Fixed `script.js` passing sign-up options as a second argument (the name was silently dropped).

**Needs in Supabase (dashboard):** Auth → URL Configuration → Redirect URLs must allow the live site with `/**` after it (the SITE_BASE_URL value) (otherwise links land on the Site URL); Auth emails must go through a real SMTP (e.g. Resend) — Supabase's built-in mailer only reaches team addresses and a few emails per hour.

**Files:** `script.js`, `checkout.html`, `index.html`, `login-admin.html`, `profile.html`, `track.html`; migrations `verified_email_ownership`, `reset_past_accounts_email_confirmation`.

---

## 2026-10-04 — Guest orders: profile "Track delivery" and the homepage widget now work

**Reported:** after ordering, the homepage "your order is on the way" widget never appeared, and profile → Track delivery said "No live tracking for this order on your account" (signed in on a phone), while the email link worked on another device.

**Root cause:** the test order was placed as a guest, so `orders.user_id` and `deliveries.customer_id` are null. The profile lists it anyway (the orders RLS also matches on account email), but the widget looks deliveries up by `customer_id` and `get_delivery_tracking` only accepts the owner or the token — and the profile link carries no token. Matching tracking on email alone is not safe: sign-ups are auto-confirmed (every `auth.users` row is confirmed within a second of creation, no confirmation email), so anyone could register someone else's email and get their live location + PIN.

**Fix:** a guest order is linked to an account only with proof:
- New RPC `claim_order_with_token(p_order_id, p_token)` (authenticated only): sets `orders.user_id` / `deliveries.customer_id` when the private tracking token matches **and** the signed-in email equals the order email, and only if not owned by someone else.
- It runs whenever a signed-in buyer opens the tracking link (`track.html`), lands on the payment-success page, or opens the homepage with a link saved on that device. After that, profile and widget work everywhere.
- Device memory: `ss_track_links` (localStorage, last 5, 14 days) is written by the success page and track page. The homepage widget shows guests' active deliveries from it (via `get_delivery_tracking` with the token, link includes `&t=`); `track.html` without `?t=` uses a saved token for that order.
- `track.html`'s signed-in "not linked" message now says to open the email link once to link the order.

**Verified:** RPC — wrong email → false, wrong token → false, matching email + token → linked (in a rolled-back transaction). Headless Chrome locally: widget hidden with no links, shows "Your order is on the way" with the token link for a saved link, hidden for a bad token; track page without `?t=` but with a saved link shows live tracking. No page errors.

**Known gap (not changed):** the existing orders RLS policy still shows orders whose `customer_email` matches the account email — with auto-confirmed sign-ups that exposes a guest's order details (address, phone) to whoever registers that email. Fix = turn on email confirmation in Supabase Auth, or drop the email clause (guest orders then appear only after claiming).

**Files:** `track.html`, `checkout-success.html`, `index.html`; migration `claim_guest_order_with_tracking_token`.

---

## 2026-10-04 — First live delivery test: "Mark Ready" did nothing, guests couldn't track, duplicate orders

**Reported (founder's live test, R5 free-delivery item → 34 Umgudulu Rd):** the order went through, but the rider app showed nothing when online; "Mark Ready for Pickup" appeared to do nothing; a buyer who isn't signed in can't track and isn't told where to; after creating an account, tracking said "No live tracking".

**Root causes:**
1. **Every paid order got its items twice in `order_items`** — the `populate_order_items_on_payment` trigger *and* `complete-order-payment.js` both inserted them. (A regression from the 2026-10-03 `.catch()` fix: before it, the JS insert crashed and never ran.) `advance-delivery-on-fulfillment.js` then compared 2 item rows to 1 "fulfilled" mark → "awaiting other sellers" → silently skipped; the delivery stayed `PENDING`, so dispatch never ran and the rider app had nothing.
2. **Tracking only worked for the signed-in account that placed the order** (`get_delivery_tracking` matched `customer_id = auth.uid()`). Guest orders have no customer, `track.html` bounced anyone not signed in to the homepage, and nothing gave guests a link. Creating an account afterwards doesn't attach the guest order (and auto-attaching by email would be unsafe: sign-ups aren't email-verified).
3. **Duplicate pending orders:** Pay could be pressed twice in the first seconds (before the button disabled) → two `orders` rows.

**Fixes:**
- `complete-order-payment.js` skips its `order_items` insert when the trigger already wrote them; `advance-delivery-on-fulfillment.js` counts distinct lines (product + size) per seller. The test order's duplicate was removed; only that one paid order was affected.
- **Private tracking link:** new `deliveries.tracking_token`; `get_delivery_tracking(p_order_id, p_token)` accepts the owner *or* the token (anon-callable). The link (`/track.html?order=…&t=…`) is on the payment-success page ("Track your delivery", via `order-status.js` → `trackPath`), in the order confirmation email ("Track my delivery") and in the delivery emails. `track.html` works with the link and no account; without one it explains where the link is.
- Checkout: `preparePendingOrder()` is single-flight — one order per Pay press.

**Verified:** the test delivery advanced `PENDING → READY_FOR_DISPATCH` and was offered to the online rider immediately; the founder then accepted it and progressed it to picked up / on the way live. Locally: `order-status` returns the link for the paid order; `track.html` with the link (no sign-in) shows "On the way to you", live rider position and the PIN; no link → explanation; wrong token → "couldn't find live tracking".

**Files:** `netlify/functions/{advance-delivery-on-fulfillment,order-status}.js`, `netlify/functions/lib/{complete-order-payment,notify}.js`, `track.html`, `checkout-success.html`, `checkout.html`; migration `delivery_tracking_token`.

---

## 2026-10-04 — Rider dispatch no longer stalls: missed offers released, waiting orders re-offered

**Found while preparing the founder's first live end-to-end delivery test:** dispatch only ran once, at the moment a seller marked an order ready. If no rider was online right then, the delivery sat at `READY_FOR_DISPATCH` forever (the code comments mentioned a "heartbeat or admin redispatch" that was never built). An offer nobody answered within its 2 minutes left the delivery stuck at `OFFERED` forever too — it was only marked expired if a rider tried to accept it late.

**Fix (`driver-heartbeat.js`):** on every heartbeat from an eligible online rider (every 30 s while the rider app is online): pending offers past `expires_at` are marked expired and their delivery goes back to `READY_FOR_DISPATCH` (`OFFER_EXPIRED` event); then the oldest waiting deliveries are offered via the existing `dispatchDelivery()` (nearest eligible online rider, never double-offers). Best-effort — never fails the heartbeat.

**Also:** a R5, free-delivery test item was added to Velaphi ("Delivery test item (Umzila staff)", stock 2, `metadata.internal_test`) for the founder's live test — hide it afterwards.

**Rider steps confirmed manual by design** (no GPS geofence): Accept → Start route → pickup checklist → Start delivery → "I've Arrived" → customer's 4-digit PIN. GPS (every 30 s) only drives the customer's live map.

**Files:** `netlify/functions/driver-heartbeat.js`; data: test product.

---

## 2026-10-04 — No delivery outside the zones ("notify me" instead), KZN-only province, free-over-R600 off, store-level free delivery

**Asked for (founder):** addresses outside the zones we draw must not be deliverable — no default R42.50 (e.g. a Cape Town order) — with a button that tells us their name, address and cart so we expand from real demand; the province dropdown should reflect that only KwaZulu-Natal works; turn off free delivery by cart value; free delivery toggleable per store and per product in admin.

**Why the founder still saw R42.50 on the live site:** the previous commit's production deploy was **skipped by Netlify — "account credit usage exceeded"** — so umzila.store was still serving the version without the live-quote display. (Every push to `main` is a production deploy and costs credits; changes are now batched into one push.)

**What changed:**
- **Outside coverage = not deliverable.** `get-delivery-quote.js` returns reason codes (`outside_area` for outside every zone or past the 20 km road cutoff, `multi_seller`, `self_arranged`); a routing outage or a store without a pickup address *after* the zone check returns 503 `inArea:true` (standard fee still allowed). Checkout: outside → "We don't deliver to this address yet" + **Notify me when you deliver here**, delivery "Not available", nothing added to the total, Pay blocked; stores too far apart → asked to check out each store separately; a typed address (no suggestion picked) is geocoded (new `address-search.js?action=geocode`, all of ZA so Cape Town lands in Cape Town) before paying; any failed check blocks rather than guessing. Editing the address clears stale coordinates.
- **Server enforcement:** `validate-cart.js` final pre-payment check (`finalCheck` + `destination`) refuses physical delivery outside every active zone (`OUTSIDE_AREA`) or without coordinates (`ADDRESS_REQUIRED`).
- **Notify me:** new `request-delivery-area.js` → new `delivery_area_requests` table (name, email, phone, address, coordinates, reason, cart re-priced from the real listings, status). Same email+address within 24 h isn't saved twice; email to `ADMIN_NOTIFY_EMAIL` (falls back to the Umzila inbox) with a map link and reply-to the buyer. Admin → Service Areas → **Delivery requests**: top areas + list with status (new/contacted/covered/dismissed).
- **Province:** checkout defaults to KwaZulu-Natal; others show "— coming soon" and choosing one immediately shows the notify-me note. HERE's "Kwazulu Natal" now matches the dropdown (it silently didn't); saved profile spellings are matched loosely.
- **Free delivery by cart value is off** (was "free over R600") in checkout, `validate-cart.js` and quotes (`delivery_pricing_config.free_delivery_threshold` now nullable, set to null = off; admin's pricing field blank = off).
- **Store-level free delivery:** new `sellers.free_delivery` (admin-only — added to `sellers_guard_admin_columns`), toggle in admin → Manage Shops; applied with OR alongside the existing product switch in checkout, `validate-cart.js` and quotes.

**Verified (local, real functions + DB; HERE answers and the notify endpoint simulated in headless Chrome):** Cape Town picked → blocked, notify works, Pay refused; Cape Town typed → geocoded at Pay → blocked; Western Cape province → blocked; Durban → R20.61 and through every area check to order creation (an earlier run reached PayFast — that pending order was deleted, unpaid; it carried `delivery_quote_id`, confirming the dispatch link). Server: Cape Town → `OUTSIDE_AREA`, Durban → ok, no address → `ADDRESS_REQUIRED`. Notify function (email off): saved with re-priced cart, repeat ignored, bad email refused, test row deleted. R899.67 cart now pays R42.50 delivery; store free delivery on → R0 (switched back off).

**Files:** `checkout.html`, `admin.html`, `netlify/functions/{request-delivery-area,address-search,get-delivery-quote,validate-cart}.js`; migrations `delivery_area_requests`, `store_free_delivery_and_threshold_off`.

---

## 2026-10-04 — Delivery price now actually follows road distance; orders enter dispatch/tracking; time saved uses the road route

**Reported:** delivery always showed R42.50 instead of varying with distance/zones; "time saved" changed but it was unclear whether it used straight-line or road distance; does tracking now work.

**Root causes (three, stacked):**
1. **Checkout threw the live price away.** `fetchDeliveryQuote()` got the road-distance quote but kept only its id; the delivery line always showed the class fallback. The quote was only used invisibly at payment — and only if it hadn't expired (15 min) and the cart hadn't changed.
2. **Almost all of Durban was "outside the delivery area".** The only `service_zones` row was the pre-rebrand "westville campus" zone (Berea/Westville/Pinetown). The CBD — where Velaphi is — Umhlanga, Chatsworth, Umlazi etc. got `eligible:false` → fallback.
3. **"Time saved" used straight-line (haversine) distance** × 2.5 min/km, never the road.
Consequence: **0 orders had ever carried a `delivery_quote_id`, so `trg_create_delivery_on_payment` never created a delivery** — nothing ever reached rider dispatch, live tracking or PIN confirmation.

**What changed:**
- `checkout.html`: the live quote is the delivery price on screen ("4.2 km by road · 1 seller"); it re-quotes automatically when the cart changes or the quote nears expiry, and `ensureFreshQuote()` runs right before payment so the price shown is the price charged and the order is linked to the quote. Addresses that can't be live-priced show a plain note and the standard (fallback) fee. Time saved now uses the quote's real road route and drive time (hidden when there's no road quote); the straight-line helpers were removed.
- `get-delivery-quote.js`: also returns `roadKm`/`driveMin` (one-way, farthest store → customer) for the time-saved line; customers still never see the fee breakdown.
- `validate-cart.js`: an applied quote now replaces only *product* delivery — rep collection/return fees for services in the same cart were being dropped.
- DB: new **"Durban metro"** core zone (20 km circle around the CBD). Doesn't widen where orders are accepted (they always were, at the fallback); it lets the city be priced by real distance. The 20 km road cutoff per store still applies. Hillcrest (~27 km) stays on the fallback. Editable in admin → Service Areas.

**Verified on a draft deploy with the real keys, real browser checkout (390 px):** 35 Musgrave Rd → **R20.61**, "4.2 km by road", time saved 32–42 min; 7 Westville Rd → **R55.45**, 12.9 km; 17 Inanda Rd Hillcrest → R42.50 + outside-area note; `validate-cart` with the quote → `productDelivery 20.61, quoteApplied true`. The delivery-creation trigger needs only `delivery_quote_id`, which paid orders now carry. Not run: a real paid order through to a rider (1 driver registered; they must be online in the rider app to receive offers).

**Files:** `checkout.html`, `netlify/functions/{get-delivery-quote,validate-cart}.js`; data: `service_zones` "Durban metro".

---

## 2026-10-04 — Address search tuned on real Durban addresses (keys live)

With `HERE_API_KEY`/`ORS_API_KEY` added, tested real searches. HERE Autocomplete alone: exact house numbers for "400 Umgeni Road", "35 Musgrave Road", "10 Problem Mkhize Road", "5 Jan Hofmeyr Road Westville" — but "12 Florida Road" ranked Evander (Mpumalanga) first, anything with the suburb typed ("120 Florida Road Morningside", "1 Ridge Road Umbilo") returned **nothing**, and places by name ("Gateway", "Wushwini Arts Centre") weren't found.

**Changed (`address-search.js`):** results limited to the Durban metro (80 km circle); when Autocomplete finds fewer than 3, HERE Discover (free-text) runs in the same area and is merged — now "120 Florida Road Morningside" → 120 Florida Rd, "1 Ridge Road Umbilo" → 1 Peter Mokaba Ridge (the road's new name), Gateway / Wushwini Art Centre / The Pavilion found; places show their name first. Pages (checkout, profile, seller dashboard): when HERE only knows the street, the house number the buyer typed is kept.

**Verified on a draft deploy with the real keys:** the searches above; lookup of 35 Musgrave Rd → exact coordinates; a real OpenRouteService quote from Velaphi → 4.15 km → **R20.61** (payout formula), second quote from the cache. Real customer quotes were already filling the cache (Velaphi → Westville, 16 km). Test quotes deleted.

**Pricing note for the founder:** live quotes are the driver-payout formula (R4 + R4/km, min R20, margin 0%), so short trips now price *below* the R42.50 fallback (≈R20 at 4 km, ≈R44 at 10 km, ≈R68 at 16 km). Raise `margin_percent` (admin → Delivery Pricing) to add profit on top.

---

## 2026-10-04 — Delivery: R42.50 fallback, HERE address search, OpenRouteService distance with a permanent cache (Google removed)

**Asked for:** remove Photon address suggestions; use HERE Geocoding & Search (better Durban house-number coverage); price delivery by OpenRouteService distance (traffic doesn't change distance); only use HERE/TomTom for times if times are shown; cache distances so usage stays far below free limits; and first, fix the fallback so a medium parcel (e.g. any Velaphi plate) is R42.50 when live pricing isn't available.

**Fallback price (the part customers pay today):** without a live distance quote — which was *every* order, since the Google key never existed — delivery used the class prices. Re-based on the founder's R42.50 average: **small R23 · medium R42.50 · large R96.50**, cap **R155** (all ×1.93 from R12/R22/R50/R80). Per-extra-seller (R3), large-overflow (R10) and the R600 free-delivery threshold unchanged. Server (`validate-cart.js`, authoritative) and checkout preview changed together; admin's package-size labels updated. Verified: a single Velaphi plate → `productDelivery: 42.5`.

**Address search:** new `address-search.js` (HERE Autocomplete + Lookup, server-only `HERE_API_KEY`, Durban-biased, ZA only) replaces `google-places.js` (deleted) **and every direct Photon call** in checkout, profile and the seller dashboard's pickup address. Same response shape, so the pages only changed their fetch; Photon branches/constants removed. Suburb + city go into the City field ("Morningside, Durban"). Responses are cached at Netlify's edge (suggestions 1 day, coordinates 7 days). Without the key: no suggestions (503), buyers type the address, checkout uses the fallback price — nothing breaks.

**Distance:** new `lib/road-distance.js` — OpenRouteService directions (driving-car), server-only `ORS_API_KEY` — replaces Google Routes in `get-delivery-quote.js`. Every leg (store → address, store → store) is cached forever in the new `route_distance_cache` table (service-role only; points rounded to ~11 m), so a store's distance to a saved address is fetched once. Bundles are priced as sums of cached legs (A→B→customer vs B→A→customer). Pricing logic itself (payout formula, margin, 20 km cutoff, zone promos) unchanged.

**Times:** checkout only shows the store's turnaround ("~2–4 hours"), not drive times, so no HERE/TomTom time lookup was added (per the instruction).

**Verified:** without keys — address search 503s cleanly, quote fails cleanly → fallback R42.50; with HERE stubbed (HERE's documented response format) — suggestion/coordinate mapping correct; with ORS stubbed at 9 km — full quote against the live DB returned R40 (payout formula), the second identical quote was served from the cache with **no** routing call; test quotes/cache rows deleted. **Not yet verified against the real HERE/ORS services** — needs the two keys in Netlify (then re-test house-number search on real Durban addresses).

**Files:** `netlify/functions/{address-search,get-delivery-quote,validate-cart}.js`, `netlify/functions/lib/road-distance.js`, `netlify/functions/google-places.js` (deleted), `checkout.html`, `profile.html`, `seller-dashboard.html`, `admin.html`, comments in `lib/{dispatch,batch-dispatch,payout-formula}.js` + `advance-delivery-on-fulfillment.js`; migration `route_distance_cache`.

---

## 2026-10-04 — Product images point to the button; Nceks "Pick your ride" shows the full design; Velaphi plates redesigned

**Asked for:** Nceks ride images that show everything and point to the button below to book; redesign Velaphi's images if needed.

**What changed:**
- **Nceks product images (v2):** the "Book a time" pill inside the image looked like a button but wasn't one — replaced with a "Tap **Book** below" / "Tap **Buy gift** below" cue and an orange arrow pointing bottom-right at the real button (homepage card "+"/Book, modal button). New filenames (`-v2`) so the 7-day image cache can't keep the old ones.
- **Nceks "Pick your ride" cards (bespoke page):** now show a 4:5 card version of the design (`ncekeniquads/img/card-<m>.webp`) that fits the 4:5 card exactly — nothing cropped — with the arrow pointing at that card's Book button. Top corners and bottom-left are kept clear for the best-value tag, gauge and next-time tag. The booking summary thumbnail keeps the photo. Changed via `build-nceks.js`/`nceks-script.js` (`RIDE_ART[m].card`).
- **Velaphi:** each plate keeps its own photo, now labelled "BEEF & WORS" + bold "PLATE" / "FOR TWO" / "+2…+6 WINGS" + "FREE SIDES" chips — the five wing plates were indistinguishable before. Originals were 1.6–2.9 MB PNGs; the designs are ~70–180 KB WebP (much faster on phones). Originals stay in each product's gallery.
- Design source moved to `docs/design/product-images/` (was `nceks-product-images/`), now covering both stores.

**Files:** `ncekeniquads/index.html`, `ncekeniquads/img/card-*.webp`, `docs/design/product-images/*`; storage + product rows (data, live immediately).

---

## 2026-10-04 — Forgot password: fixed end to end

**Tested every entry point** (homepage sign-in modal + Mystery Gift sign-in, checkout quick sign-in, checkout "welcome back" card, checkout code-box panel, profile → Security) and the landing page.

**Real bugs found and fixed:**
- `reset-password.html` redirected to `/login.html` after a successful reset — a page that doesn't exist (it only reached the homepage by accident via the store-link fallback). Its "failed to load" fallback could never fire (`window.supabase` is always the library). Expired/used links just said "Invalid or expired" with no way forward.
- `profile.html`'s reset link pointed at the **homepage**, which never handled recovery links — the buyer was silently signed in and never asked for a new password.
- Two checkout handlers (and the new code-box one) said "reset email sent" even when sending failed — `resetPasswordForEmail` returns `{error}`, it doesn't throw (e.g. Supabase's email rate limit).

**What changed:**
- `reset-password.html` rebuilt (site-styled, mobile): checks the link (implicit `#access_token…type=recovery` and PKCE `?code=`), new + confirm password with show/hide, ≥6 chars, "must differ from old" message, then "Password updated ✓ — you're signed in" with Continue / Profile buttons. Expired, used or broken links — or opening the page directly — show a "send me a new link" form right there (neutral wording, doesn't reveal whether an account exists). Tokens are cleared from the address bar.
- Homepage (`index.html` head): any `type=recovery` link that lands on it is forwarded to `/reset-password.html` before anything consumes the token — covers Supabase falling back to the Site URL if the reset URL isn't allow-listed.
- `profile.html` now redirects to `/reset-password.html`.
- `checkout.html`: one `sendPasswordReset()` for all three "Forgot password?" buttons, checks the error, plain-language rate-limit message. `script.js` homepage modal: same rate-limit wording.

**Verified locally:** reset page opened directly → request form; expired-link hash → "This reset link has expired" + form; fake token → "doesn't work any more" + form; homepage with a recovery hash → forwarded to the reset page; "send me a new link", homepage modal and checkout inline forgot all succeed (non-existent test addresses, so no emails sent) and validate empty email. **Not run:** a real reset email → new password, because that needs a real account and inbox.

**Files:** `reset-password.html`, `index.html`, `profile.html`, `checkout.html`, `script.js`.

---

## 2026-10-04 — Once-per-person codes: create the account right at the code box

**Asked for:** a guest typing a code that needs an account (reusable, once-per-person promo codes) shouldn't be sent away — explain, show a password field, create the profile, apply the code, carry on paying.

**What changed (`checkout.html`):**
- When such a code is entered (or restored from the cart page) and the buyer isn't signed in, a panel opens right under the code box using the email from step 1: new email → "R20 off with CODE — just add a password" + **Create account & apply**; existing account → "Sign in to use CODE" + **Sign in & apply** + Forgot password. On success the panel disappears, the code is re-checked against the new account and applied. Sign-ups on this project confirm instantly, so it's one step. Needs ≥6 characters; the phone order summary auto-expands so the panel is seen.
- Sign-in/sign-up logic now lives once in `signInOrCreateAccount()`, shared by the step-1 password card and this panel.
- Fixed: a failed code's specific reason ("already used", "first orders only"…) was immediately overwritten by a generic "Invalid or expired".
- **Decision — not every code:** one-off codes (gift vouchers, mystery-gift, referral) stay guest-usable. They can only be used once in total, so an account adds no protection, and requiring one would add friction for gift recipients. Only reusable "once per person" codes need an account, because that rule can only be enforced against a real login.

**Verified locally (test code, deleted after):** guest + new email shows the create-password panel with the right amount; empty/short password errors; existing-account version (simulated) shows Sign in & apply + Forgot password; zero-amount wording; panel no longer clipped. Not run: the actual sign-up/sign-in against the live auth service (same calls the existing step-1 card uses).

**Files:** `checkout.html`, docs.

---

## 2026-10-04 — Designed product images for Nceks; voucher cards read as gifts

**Reported:** every Nceks listing used a generic quad photo, and each ride and its gift voucher shared the *same* photo, so you had to read titles carefully to tell a booking from a voucher.

**What changed:**
- 8 designed images (1200×1200 WebP) uploaded to `product-images/stores/ncekeniquads/` and set as each listing's primary image (`product_images` order 0 + `products.image`; the photos stay in the gallery). **Rides:** photo full-bleed, huge duration ("1 HOUR", "1½ HOURS"…), "Quad bike ride", orange "Book a time" pill. **Vouchers:** cream gift card with ribbon + bow over a blurred photo, "Gift voucher", "Emailed instantly · valid 3 years". Key content stays inside the crop-safe centre (3:4 cards, 4:3 phone modal). Source + render/upload scripts in `docs/design/product-images/` (renamed later the same day).
- Homepage cards (`script.js`): gift vouchers now show a "Gift" badge, "🎁 Gift voucher · emailed" and a "Buy gift" button instead of "Service · Digital delivery · Request".
- The bespoke `/ncekeniquads` page keeps its own photos (only its bag line uses the listing image).

**Files:** `script.js`, `docs/design/nceks-product-images/*`; storage + product rows (data).

---

## 2026-10-04 — Sold-out items: listed on their store, search-only on the homepage

**Asked for:** keep "Sold out · Notify me" on storefronts; on the Umzila homepage sold-out items must not show or rank anywhere in browsing — only in search results, marked sold out, with Notify me in the modal.

**Root cause of the old behaviour:** the `auto_hide_out_of_stock` trigger set `visible=false` the moment stock hit 0 (and back on restock), so sold-out items vanished everywhere — including their own store — and the back-in-stock sign-up was unreachable.

**What changed:**
- DB: trigger + function dropped (migration `keep_sold_out_products_visible`). `visible` now only means "listed by the seller/admin". The 3 approved physical products hidden purely for being sold out were re-listed (Lumina "Water bottle", Sweet Corner "Sweets 200ml", Lemé "Protection hairstyles"); a hidden service was left alone.
- **Real bug this exposed, fixed:** `validate-cart.js` capped quantity with `itemStock || Infinity`, so stock 0 meant *unlimited* — previously masked because sold-out products were invisible (dropped as "not found"). Now physical stock is a hard cap (0 → line dropped); services keep their old uncapped behaviour. Verified: a sold-out line is removed, an in-stock line passes.
- Homepage (`script.js`): new `browsableProducts()` (listed + in stock) feeds every browse section, "See all" views, the homepage section helper and "Frequently bought together". `applyFilters()` includes sold-out items **only when there's a search term**, sorted after everything in stock; category views still exclude them. Cards get a "Sold out" badge (greyed image); search suggestions say "Sold out" instead of a price; the product modal hides quantity/delivery/Add to Cart and shows "Notify me when it's back".
- Store pages already list sold-out items last with "Sold out · Notify me" — now they actually appear there.

**Verified locally:** homepage browse doesn't contain Velaphi's sold-out 4-wings plate; searching "wings" lists it last, badged; its modal shows the sign-up with Add to Cart hidden; Sweet Corner's store shows "Sweets 200ml · Sold out · Notify me".

**Files:** `script.js`, `style.css`, `index.html`, `netlify/functions/validate-cart.js`, docs, `CLAUDE.md`.

---

## 2026-10-04 — Back-in-stock emails actually sent, buyer identity from tokens, service stores never "closed", Nceks way back to Umzila

**Asked:** how "Notify me" works (and whether signed-in buyers still type their email); fix the client-trusted `userId` gap; no closed-store friction for calendar/service businesses (only mixed stores, saying services book normally and goods may be delayed); the Umzila pill/arrow on the Nceks store.

**Back-in-stock alerts — root cause:** "Notify me" saved a `stock_alerts` row (and fed the marketing-email list via the existing capture trigger), but **nothing ever sent an email** — no function read the table and `notified_at` was never set. Also: the homepage modal ignored the insert's `{error}` (Supabase doesn't throw) and always said "You're on the list"; repeat taps created duplicates; signed-in buyers had to type their email.
- New scheduled function `send-stock-alerts.js` (`netlify.toml`, every 15 min): pending alerts whose product is visible, in stock and from an active store → one email per address listing everything that's back (image, store, price, "View it" → `/<slug>?product=<id>` via SITE_BASE_URL), then `notified_at` is stamped. Max 40 emails/run, 600 ms apart. Scheduled functions can't be hit by URL in production.
- Unique pending index `stock_alerts_one_pending` (product + lower(email) where not yet notified) — a repeat tap is "You're already on the list"; after an alert is sent they can sign up for the next restock.
- Signed in: no email box — one tap, sent to the account email (store page quick view + homepage modal).
- Note: at the time, `auto_hide_out_of_stock` hid products at 0 stock, so "Notify me" was rarely reachable — removed in the entry above.

**Security — buyer identity from the session token:** `validate-cart.js` took `userId` from the request body and used it for the saved-cart upsert, delivery-quote ownership and first-order / per-user discount checks — anyone could overwrite another user's saved cart or borrow their discount allowances. Now it reads the user from the `Authorization: Bearer` token (server-side callers pass `event.trustedUserId`, which no HTTP request can set — used by `lib/reprice-order.js`). Same fix in `get-delivery-quote.js` (quote owner). `checkout.html` (`validateCartHeaders()`) and `cart.html` now send the token; checkout's coupon re-check also sends `persistCart:false` for scoped/Buy Now carts. Verified: a spoofed body `userId` is ignored (no cart row written), a bad token is treated as a guest, pricing unchanged.

**Closed-store rules:** only **goods** wait for a store to open. Services (bookings, drop-offs with collection slots, digital, vouchers) never trigger anything — their calendars already follow store hours. Service-only store page: just "Opens today at 09:00" (no warning, note or popup). Goods-only: unchanged. Mixed store: note/popup say services can be booked as normal and goods may be delayed. Checkout popup only counts goods lines.

**Nceks:** the same navy strip ("‹ Umzila home" pill, "Track an order") and a back-arrow beside the Nceks logo, added through the build script; nav/"Book now" kept on one line at mid widths (nav hides below 1080px).

**Files:** `netlify/functions/{send-stock-alerts,validate-cart,get-delivery-quote}.js`, `netlify/functions/lib/reprice-order.js`, `netlify.toml`, `shop.html`, `checkout.html`, `cart.html`, `index.html`, `script.js`, `ncekeniquads/index.html`, docs, `CLAUDE.md`; migration `stock_alerts_one_pending_per_email`.

---

## 2026-10-04 — New default store template, store sections, saved stores, opening hours, per-store cart & checkout

Full write-up: [`docs/systems/store-pages.md`](systems/store-pages.md) (cart side also in [`checkout-cart-loading.md`](systems/checkout-cart-loading.md)).

**Asked for:** every store (except bespoke ones like Nceks) on the supplied template, with store-specific filter groups ("Plates with wings"); a "Save store" list; working Open/Closed from store hours, with a pre-checkout "store is closed — expect a delay" popup (not for bookings); a review of the booking calendar; a quiet but findable way back to Umzila; store-specific bottom nav and cart; a per-store checkout that doesn't wipe the main cart.

**What changed:**
- **`shop.html` rebuilt from the template**, wired to live data (store by slug, products + images, sponsored boost, favourites, stock alerts, share). Store accent `sellers.theme_color` (new nullable column, seller-editable). "Umzila home" pill + logo back-chevron; bottom nav = Store / Search / Saved / this store's Cart.
- **Store sections:** `products.metadata.store_section` (no new column), set per product in the seller dashboard (with suggestions); falls back to the category. Velaphi's six plates set to *Plates* / *Plates with wings*, and its accent to the template's red. Product edits re-read the current metadata before saving so an admin approval in between isn't undone.
- **Opening hours:** reuse `seller_availability` (already the booking hours); new **Dashboard → My Shop → Opening Hours** editor; new SQL `get_store_hours_status()` (SAST, server-side) used by the store page and checkout. Checkout's `confirmClosedStores()` popup runs inside `preparePendingOrder()` (Pay Now + saved card); skips timed bookings and vouchers; never blocks on a failed lookup.
- **Saved stores:** new `saved_stores` table (own rows only); guests keep a local list merged in at sign-in; homepage "Your saved stores" row.
- **Per-store cart/checkout:** drawer shows this store's lines from the one shared cart; `/checkout.html?store=<id>` pays only those, keeping the rest (`scopeCart`, `cartRest`, `persistLocalCart`); "Want to check out everything together?" → `/cart.html`; `ss_cart_after_paid` keeps unpaid lines after success.

**Real bugs found and fixed on the way:**
- Store-page cart changes were never saved to a signed-in buyer's `carts` row, so the homepage/checkout (which read the row first) brought removed items back / dropped added ones.
- `cart.html` mixed cart shapes: it copied the saved row's `product_id`-shaped items into `ss_cart` (other pages read `id`) and saved `id`-shaped items to the row (checkout reads `product_id`).
- **Buy Now wiped the buyer's whole cart after payment** (success page cleared `ss_cart`), and validate-cart overwrote the saved cart with the single Buy Now item; `reprice-order.js` (R0 orders / guest signing) also overwrote a signed-in buyer's saved cart with the order's items.
- Booking calendar: changing a held time to a slot that turned out full cancelled the old hold first and left the buyer with nothing — `hold-service-booking.js` now restores the previous hold. The Nceks page's start-time grid fell back to 60 min while the server falls back to the ride length (latent: Nceks has 60 set) — aligned.
- Calendar otherwise checked and correct: SAST throughout, slot grid/lead time/horizon match the server, peak-load maths identical in browser, Nceks page and DB trigger, capacity races serialised by the trigger.
- Homepage shop cards inserted shop names/logo URLs unescaped.

**Verified locally (netlify dev, live DB):** Velaphi + Sneaker Cleaners on the template at 390px and desktop; sections; quick-add → drawer shows only Velaphi with the "2 items from another store" line; `?store=` checkout priced only the R70 plate (+R22 delivery, `persistCart:false`) while `ss_cart` kept both; closed popup ("opens tomorrow at 10:00") — "Not now" wrote nothing, "Yes" continued to the order step (insert blocked by the test; no order created); Sneaker Cleaners "Closed now · opens today at 09:00"; guest saved store shown on the homepage; hold-restore tested live (old hold back to `held`); bespoke `/ncekeniquads` unaffected. Test hours, holds and carts removed.
**Not verified in a browser (needs a seller login):** the dashboard Opening Hours / colour / store-section fields (syntax-checked; same patterns as the existing quiz). Signed-in saved-stores sync tested by code path only.

**Known / not done:** services on the template still hand over to the homepage modal for setup; hours can't cross midnight; the client-sent `userId` gap was fixed in the entry above.

**Files:** `shop.html` (rewritten), `checkout.html`, `checkout-success.html`, `cart.html`, `index.html`, `seller-dashboard.html`, `ncekeniquads/index.html`, `netlify/functions/{validate-cart,hold-service-booking}.js`, `netlify/functions/lib/reprice-order.js`, `CLAUDE.md`, docs; migration `store_template_saved_stores_hours_status`.

---

## 2026-10-03 — New favicon, compact featured shops, slim mobile filters, Nceks booking card below the bikers

- **Favicon:** the old `umzila.webp` icon was a thin blue logo that disappeared at tab size. New `favicon.svg`: a white "u" on a navy rounded tile, drawn as a route that ends in an arrow under the red destination dot (the same dot as the wordmark), with a faint white edge so it reads on light and dark tabs. All 16 pages link it, with `umzila.webp` kept as the fallback icon.
- **Featured shops (homepage):** three tall centred cards (60 px logos, ~230 px of the phone screen) became slim horizontal cards: a 44 px ringed logo, name, item count, inline "Featured" pill and a chevron. That's three across on desktop, and on phones (≤640 px) a swipe strip where the next shop peeks in. The section is now ~116 px tall. Markup is in `index.html`'s top-3 render; styles are the `.shops-top3`/`.shop-card*` rules in `style.css`. The old mobile top-border override was removed.
- **Mobile filters:** the white card with a "Filters" heading and a big navy "Show Filters" button is now a single 44 px row (sliders icon, "Filters · Price, size & sort", chevron). The panel only becomes a card while open (`:has([aria-expanded="true"])`), and its controls were tightened (small-caps labels, pill size chips). `script.js` now toggles `aria-expanded` instead of rewriting the button text, which would wipe the icon. Filter logic is unchanged; verified that Apply still closes it.
- **Mobile category tiles, follow-up:** fitting all seven tiles across the row (previous entry) looked cramped. They are back in a sideways-scrolling row, but kept small (48 px, 14 px gaps, edge-to-edge so the next tile peeks in as a scroll hint).
- **Nceks (`/ncekeniquads`) on phones:** the booking card overlapped the biker animation by 70 px, so people missed the bikes. It now sits 6 px below the scene (`.hero-scene` bottom margin in `ncekeniquads/index.html`).

## 2026-10-03 — Checkout terms prompt, faster checkout start, mobile category tiles, Velaphi hero link

- **Terms prompt hidden on mobile:** the "agree to terms" error rendered in `#paymentError` above the fold while buyers pressed the sticky Pay bar, then vanished after 5 s — it only became visible if "More options" happened to shift the page. Now `promptForTerms()` scrolls to the checkbox, highlights it and shows the message beside it; `showError()` scrolls any off-screen error into view (8 s).
- **Checkout start-up:** signed-in load was a ~4.5 s chain of sequential requests. `loadCart()` and `checkAuth()` now run in parallel (`state.cartReady` gates `syncCartOnLogin()` so the saved-cart merge still runs after the local cart, and never for Buy Now). `get-client-config` (public values only) now sends `Cache-Control: public, max-age=600`, removing a ~0.9 s function call on repeat page loads site-wide. Realtime tables were considered and not used — they help live updates, not first load.
- **Mobile category tiles:** a late mobile rule set 70 px tiles (7 × 70 px didn't fit a ~330 px row). Phones now get 46 px tiles (40 px ≤360 px), labels that wrap instead of clipping (`Acces&shy;sories`), and the hero gains 16 px width. Measured at 360/390/430 px: no clipped labels or page overflow; tile row 126 → 89 px; hero 331×187 → 347×196 at 390 px.
- Hero slide 1 now links to `/velaphishisanyama` (store renamed from Isqalo; old `/isqalo-shisanyama` links no longer resolve).

**Files:** `checkout.html`, `netlify/functions/get-client-config.js`, `style.css`, `index.html`.

---

## 2026-10-03 — Nceks Quad Biking launch: co-owners, booking engine, gift vouchers, guest checkout, services per kind

Full write-ups: [`docs/systems/service-orders.md`](systems/service-orders.md), [`docs/systems/bespoke-storefronts.md`](systems/bespoke-storefronts.md).

**Asked for:** a new store (Nceks Quad Biking, `/ncekeniquads`, owned by ntandob38@gmail.com) built from a supplied bespoke HTML design; multiple owners per store; fix the untested service system; gift vouchers; each service kind handled properly.

**Real bugs found and fixed (root causes):**
- `.catch()` on Supabase query builders (they have none) threw mid post-payment: paid service orders never confirmed their booking hold or notified the seller (and skipped later service lines); **product stock was never decremented after any paid order** (`rpc().catch` aborted the stock/order_items loop); referral emails and the profile drop-off notification also aborted.
- **Guest checkout never worked**: orders insert RLS `auth.uid() = user_id` is NULL = NULL for guests; and `generate-payfast-signature` required a session. Fixed with a pending-only anon insert policy and a verified guest signing path (amount must equal the server's own re-pricing).
- Slot pickers queried `service_bookings` under buyer RLS → every slot looked free; no DB guard against double-booking beyond one-per-seller; expired holds blocked slots forever; checkout accepted expired holds; signed-in buyers' saved carts (`script.js`, `checkout.html`, `validate-cart.js`) dropped booking/intake fields.
- Self-service privilege escalation: users could set their own `profiles.role`/`is_admin`; sellers could change their store's `status`; any signed-in user could claim any owner-less store.
- Seller dashboard injected buyer-supplied names/items unescaped (stored XSS); never showed booked times.
- 5 active stores had no `sellers.email` and silently never received order emails.
- In-person/digital services saved as `intake_kind='item'` (buyers saw collection steps); emails/success page/checkout treated every service as "accept → deliver back" with "ships"/delivery/tip wording.

**What changed:** `seller_members` + `my_seller_ids()` (all ownership RLS), admin owner management; capacity booking engine (`booking_capacity`, `units`, trigger, `get_booking_load`, `hold-service-booking`), instant confirm, Bookings tab; gift vouchers (balance, 3 years, star-this-email + WhatsApp/copy block); `complete-zero-total-order` (R0 via server re-pricing, shared `lib/reprice-order.js`); `order-status` for guests' success page; six service kinds with per-kind checkout lines, emails, success page, profile timeline and seller actions; booking↔service-line sync trigger; rep pickers guest-friendly; Nceks bespoke storefront (`/ncekeniquads`), listings, images, hours.

**Verified (local `netlify dev`, live DB, PayFast intercepted, ITN simulated with emails captured not sent):** guest quad booking (3 quads) → hold → checkout → signed PayFast params → paid → booking confirmed, instant `accepted`, seller "booked & paid" email with time; voucher purchase → code issued + voucher email; voucher-covered booking → R0 completion path; tampered R0 order refused; guest signature refuses wrong amount/email/paid/tokenization; guest shoe cleaning with collection/return slots → paid → correct service record; capacity/expiry/re-activation/rejection rules in rolled-back DB transactions; every kind × status rendered from the real seller-dashboard/profile code. All test orders/codes/bookings deleted afterwards; Nceks listings left hidden (`visible=false`) until launch.

**Not verified in the browser (needs a real login):** admin Owners panel, seller Bookings tab / booking settings / card buttons, buyer profile timeline — logic tested via harness only.

**Files:** `ncekeniquads/`, `netlify/functions/{hold-service-booking,complete-zero-total-order,order-status,validate-cart,generate-payfast-signature,manage-discount-codes,submit-marketing-campaign,process-referral}.js`, `netlify/functions/lib/{complete-order-payment,discounts,reprice-order}.js`, `checkout.html`, `checkout-success.html`, `profile.html`, `seller-dashboard.html`, `admin.html`, `shop.html`, `script.js`; migrations `store_co_owners_and_ownership_guards`, `service_bookings_capacity_engine`, `orders_allow_guest_pending_insert`, `sync_booking_with_service_status`.

---

## 2026-10-03 — Clean store URLs: umzila.store/<store-name>

**What was reported:** store links looked like `umzila.store/shop.html?shop=Sweet%20Corner` — ugly to share, and keyed on the display name, so renaming a shop broke every shared link (sellers can rename their own shop). The name lookup also used `ilike`, where `%`/`_` act as wildcards.

**What changed:**
- **DB (applied live):** `sellers.slug` (NOT NULL, unique, format-checked). `sellers_assign_slug` BEFORE INSERT/UPDATE-OF-slug trigger generates it from `shop_name` for every new seller, whichever function creates the row (approve-seller, activate-free-seller, complete-seller-enrollment, admin…): lowercased, accents folded, non-alphanumerics → hyphens, ≤40 chars; reserved page names get `-store`; collisions get `-2`, `-3`. Sellers editing their own row can't change it (silently kept); admins/service role can, with a readable error if the link is reserved or taken. Helpers `seller_slug_base()` / `seller_slug_reserved()`. Backfilled all 18 existing stores (e.g. Sweet Corner → `sweet-corner`, Lemé → `leme`, LondyM's store → `londyms-store`). No existing table/column changed; existing `select('*')` callers just get one more field.
- **Routing:** `netlify.toml` rewrites `/:slug` → `/shop.html` (200, URL stays clean). Real files are served first, so `/cart`, `/style.css`, `/about.html` etc. are unaffected; the SPA fallback is unchanged for multi-segment paths.
- **`shop.html`:** resolves the store from the path (`.eq('slug', …)`), or from a legacy `?shop=<name>` link, then `history.replaceState`s to the canonical lowercase `/slug` keeping `?product=`/`?q=`. Trailing slash stripped before assets load (relative paths would otherwise break). Unknown slug → "Shop not found"; a page name typed without `.html` (e.g. `/cart` if ever routed here) → that page.
- **Links switched to `/slug`:** homepage featured shops + all-shops list + Isqalo hero slide, homepage product modal "Sold by" + share link (`script.js` product select now includes `slug`), shop page "Sold by" + share, profile favourites "Sold by", seller dashboard "View shop", marketing campaign CTA (shop and product destinations — product links now resolve the product's own store, which also fixes admin-created product CTAs that used to land on "shop not found").
- **Admin:** Manage Shops shows each store's link with an editor + "Open ↗" (confirm before changing an existing link, since old shared links stop working).

**Verified:** trigger rules in rolled-back transactions (duplicate name → `sweet-corner-2`, reserved "Cart" → `cart-store`, explicit admin handle normalised, non-admin seller rename keeps slug, taken handle rejected). On `netlify dev`: `/sweet-corner`, `/sweet-corner/`, `/Sweet-Corner?product=…` (modal opens, URL canonicalised), legacy `shop.html?shop=Sweet%20Corner&q=cake` → `/sweet-corner?q=cake`, unknown store → not found, `/cart` still the cart; homepage store/slide/modal links all clean.

**Known:** changing a slug in admin breaks old copies of the previous link (no redirect history kept). Homepage "clothing" hero slide still points at `shop.html?shop=FreshFold`, a store that doesn't exist (pre-existing dead link).

**Files:** `netlify.toml`, `shop.html`, `index.html`, `script.js`, `profile.html`, `seller-dashboard.html`, `admin.html`, `netlify/functions/submit-marketing-campaign.js`, `CLAUDE.md`; DB migrations `sellers_slug_clean_store_urls`, `sellers_slug_backfill_and_constraints`.

---

## 2026-10-03 — Tracking page: animated stage scenes, interactive timeline, PIN show-to-rider

**What changed (owner request — make `track.html` "interactive and fun", building on the looping route-dot animation from the homepage "How delivery works" popup):**
- Hero card per stage with a small looping SVG scene (delivery-network-spec.md §52/§93): preparing (items dropping into a bag beside the store, ticking clock), collecting (car drives up to the store, pin bobs), on the way (dot travels store → your pin, LIVE badge), arriving (car pulls up at your home, PIN bubble), delivered (bag at the door, check pops, confetti), plus a static problem scene. Shared artwork lives once in a hidden `<svg><defs>` (store/home/car/bag/pin symbols) and scenes reference it with `<use>`.
- Tapping the scene shows a short playful bubble ("Beep beep! 🚗") — never covers the PIN or blocks anything (§95).
- Horizontal step timeline with icons and an animated fill rail; tapping any step explains it in past/present/future tense.
- PIN shown as digit tiles (pulsing border while arriving), with a "Show rider" full-screen high-contrast view. PIN card hides once delivered/cancelled.
- "Live · updated Xs ago" ticker; "About X km away" chip from straight-line rider→destination distance (labelled "about"; no ETA claimed — `get_delivery_tracking` returns none). Hidden once the rider is at the door.
- ARRIVING vs PIN_REQUIRED now worded separately ("Rider arriving" / "Your rider is here!") — the pill used to say "Rider has arrived" for both.
- Scenes only re-render when the stage changes, so the 20s poll doesn't restart animations.
- Reduced motion (§54): CSS animations off via media query; SMIL scenes are frozen on a representative frame (`data-freeze` + `pauseAnimations()`). All state is also in text.

**Unchanged:** auth/redirect, `get_delivery_tracking` RPC, polling, Leaflet map + staleness logic, feedback prompt, support card.

**Verified:** temporary mocked copy of the page on `netlify dev` (deleted afterwards) — walked PENDING → ASSIGNED → IN_ROUTE → PIN_REQUIRED → DELIVERED → CANCELLED in one session; pill/title/scene/timeline/PIN/ticker all updated; show-rider overlay opens/closes; no horizontal overflow at phone width; freeze-frame path works. Not yet seen against a real live delivery.

**Also:** service-order seller email (`lib/complete-order-payment.js`, text only) no longer mentions a "campus collection point" — drop-off services now say Umzila collects the item from the customer and drops it off (or the seller collects it themselves where relevant); in-person/digital services get the short version.

**Files:** `track.html`, `netlify/functions/lib/complete-order-payment.js`.

---

## 2026-10-03 — Rebrand off "campus marketplace" + Mystery Gift fun facts now earn a real 2% bonus

**What was reported:** Google showed Umzila as a "campus marketplace"; homepage copy (footer, section titles, Sell modal, fun facts, "How delivery works") still described a UKZN-student, bike-delivery, order-number-handover operation. Separately, the Mystery Gift popup's fun-fact step offered "a little extra value" but gave nothing extra — every claim got the same 10% code, only the email copy differed — and only one random fact was shown, for 2.5s.

**What changed:**
- SEO: `index.html` title/meta description/og tags → "Umzila | Durban's Best Local Businesses, Delivered". `og:url` deliberately omitted (CLAUDE.md: never hardcode the site URL in the frontend; crawlers default to the fetched URL). `about.html` title fixed (was "About-Streetsale") + meta description + long About paragraph.
- Copy: footer tagline (index/shop/about), "Trending on Campus" → "Trending on Umzila" (index.html + script.js `SECTION_KEY_MAP`), Sell modal intro, seller location field ("Your location", no campus), fun facts rewritten for the Durban-businesses positioning, "How delivery works" (myP7) → address at checkout / track live / show 4-digit code.
- Mystery Gift bonus: prompt now reads "Want a bonus added to your mystery gift?" — deliberately never names the 2% or the base 10% (owner rule: the gift must stay a mystery until checkout; keep percentages out of all user-facing popup/email copy). "Yes, add the bonus" shows all 4 facts in a list with a "Claim my gift + bonus" button (no auto-advance timer). Backdrop-click on the facts pane claims with the bonus (it used to auto-claim after 2.5s, so a close-without-claim would otherwise be a regression). `claim-mystery-gift.js` issues `amount: 12` when `fun_fact` is true (10 otherwise); checkout already applies `mystery_gift` codes as a percentage of `amount` (`lib/discounts.js`), so no checkout change. The client no longer sends `fact_text` and the server no longer echoes client text into the email — the fun-fact email now confirms a bonus was added, without naming it. Reinstate email reads the code's real `amount` instead of hardcoded "10%". The fun-fact step is only offered when `code_state === 'none'`, so the bonus only ever lands on a freshly minted code.

**Verified:** popup walked end-to-end on local `netlify dev` with the claim call stubbed in-page (no real code/email); handler run against a mocked Supabase/Resend: `fun_fact:true` → amount 12 + bonus email, `false` → amount 10 + plain email.

- Email templates: every "campus marketplace" header/footer line (24 across 12 functions, incl. `payfast-itn.js` and `lib/complete-order-payment.js` — footer text only, no logic touched) → "Durban's best local businesses"; "campus shoppers"/"campus sellers"/"Welcome to the campus marketplace" reworded likewise.
- Icons: homepage category bubbles redrawn where they didn't fit — Clothing (hanger outline → t-shirt), Beauty (generic sparkles → lipstick), Services (sun burst → wrench), Hot Deals (lightning → flame, matching the section's 🔥). "How delivery works" illustrations replaced: bike → animated live-tracking map (store → pin, moving dot, LIVE badge); hands → phone showing a 4-digit code handing over a bag.

**Left as-is:** `lib/complete-order-payment.js` seller email still says the customer will drop off "at the Umzila campus collection point" — operational instruction, not branding; confirm whether that flow still exists before rewording.

**Files:** `index.html`, `about.html`, `shop.html`, `script.js`, `netlify/functions/claim-mystery-gift.js` + 11 other email-sending functions under `netlify/functions/` (footer text only).

---

## 2026-09-26 — Checkout: split the value-anchor line from the time estimate, scale wait time per store

**What changed (founder follow-up to the time-saved anchor below):**
- The italic reframe line ("Delivery is based on distance, not basket size...") moved from inside `#timeSavedBlock` to directly below the order Total in the price summary — reads as the reason for the number the buyer is looking at, right where they're looking. The time-saved figure itself stays where it was (below the address, above the summary).
- Wait time now scales per store instead of a single flat 30-45min: `WAIT_MIN_PER_STORE_LOW`/`HIGH` (20-30min) × the number of distinct sellers in the cart, not just the farthest one. Reasoning: a customer collecting a 2-store order themselves genuinely queues twice, not once — the old flat range understated multi-seller orders. A single-seller order's range also shifted slightly (was 30-45min base, now 20-30min base) since that's the same per-store unit, just ×1.

**Verified:** live against `netlify dev`. Single real seller (Isqalo, 8.98km straight-line): "1hr5min – 1hr15min" (down from the old flat-wait "1hr15min – 1hr30min", as expected from the lower per-store base). Real 2-seller cart (Isqalo + Lumina, only one with a known pickup point — travel distance still keys off whichever seller's location is known, but the wait time counts both stores): "1hr25min – 1hr45min", matching the formula by hand. Confirmed the italic line now renders directly under the Total row. Test cart data cleaned up afterward.

**Files:** `checkout.html`.

---

## 2026-09-26 — Checkout: time-saved value anchor, replacing the earlier fee-ratio note

**What changed:** replaces the same-day "anchor note under the delivery fee" entry below with a more prominent, always-on version per founder follow-up. A new block sits below the delivery address and above the price summary — on-screen with the total the buyer is about to pay — showing `⏱ Time saved compared to collecting yourself: <range>` plus a short italic line ("Delivery is based on distance, not basket size — we handle the trip, fuel and hassle, so you don't have to."). The old ratio-gated note under the "Delivery" line in the Order Summary is removed; this supersedes it with one clearer message instead of two competing ones in different places.

**Calculation (founder-specified formula):** straight-line (haversine) distance from the farthest cart seller's `pickup_geo` to the picked delivery address, × 2.5 min/km, doubled for the round trip, plus a 30–45min wait-in-queue range — e.g. 11km → 55min round-trip travel + 30–45min wait = "1hr25min – 1hr40min". Straight-line, not real road distance, since `GOOGLE_ROUTES_SERVER_KEY` still isn't live — a known approximation (real road distance is typically meaningfully longer; e.g. the Isqalo→Umgudulu Rd order used in earlier testing is 8.98km straight-line but 14.63km by real road). Swap in the real `distanceKm` from a `get-delivery-quote.js` quote once the key lands, instead of this client-side estimate.

**Implementation:** `sellers.pickup_geo` (already public-SELECT via existing RLS, no policy change needed) is decoded client-side from PostgREST's hex-encoded EWKB — a browser port of `get-delivery-quote.js`'s existing `parseGeographyPoint()` (`DataView`/`Uint8Array` instead of Node `Buffer`, same algorithm) since there's no shared module between a Netlify function and a static page. Piggybacks on the existing `updateEstimatedDelivery()` seller fetch (added `pickup_geo` to its existing `.select()` — no new query).

**Verified:** live against `netlify dev` with the real Isqalo Shisanyama pickup point and a real Umgudulu Rd/Palmiet address — decoded coordinates matched the known real values exactly (cross-checked against a direct SQL `ST_X`/`ST_Y` read), and the rendered text ("1hr15min – 1hr30min" for the real 8.98km straight-line distance) matches the formula by hand. Confirmed the block correctly stays hidden until both a real address and a seller pickup point are available. Test cart data cleaned up afterward.

**Files:** `checkout.html`.

---

## 2026-09-26 — Checkout: anchor note when the delivery fee looks steep next to a small basket (superseded, see above)

**What changed:** `checkout.html`'s Order Summary now shows a small italic note under the delivery fee — "Flat fee no matter your basket size — still less hassle (and often less cash) than the round trip yourself." — whenever the fee is at least 40% of the cart subtotal (`DELIVERY_VALUE_NOTE_RATIO` in `updateShippingAndTotal()`). Reasoning: a real live-tested payout-based fee (see the entry below) can be a large fraction of a small order's price even when it's objectively a good deal against the alternative (an Uber round-trip to fetch it yourself runs R140+, a taxi round-trip R32 plus two waits and a walk) — the sticker shock comes from comparing the fee to the order price, not to the real alternative, so the note deliberately anchors against the latter instead of trying to justify the number against the former. Reflows automatically as the cart changes; doesn't reference a fixed time estimate since that varies too much to state as fact.

**Files:** `checkout.html`.

---

## 2026-09-26 — Delivery pricing overhaul: fee now tracks real driver cost, hard 20km cutoff, per-zone launch promo

**What was broken:** a live test (real Isqalo Shisanyama order to a real Umgudulu Rd address, ~14.6km real road distance) showed the existing `distance_tiers`/`max_delivery_fee` model would charge a student **R80** for that delivery — capped down from a nominal R85. Checking the same distance against the real driver-payout formula showed the driver would only be paid **R62.54** for that route: the R80 fee wasn't sized to actual cost. Worse, because the payout formula scales unbounded with distance while the old fee capped at R80, **any order past ~19km was already losing money**, before this change and independent of it. The founder decided: since deliveries are currently done in-house (no hired drivers), the fee should equal real cost, no more, no arbitrary cap.

**Root cause:** the distance-tier table and the driver-payout formula were two independent, hand-tuned pricing models for the same real-world cost — a classic "two sources of truth for one concept" flaw, not just a wrong number.

**What changed:**
- `get-delivery-quote.js`: base delivery fee is now `estimatePayout(...)` (the exact function that pays the driver, from `lib/payout-formula.js`) × `(1 + margin_percent/100)`. `margin_percent` defaults to 0 — fee == driver pay today; raising it later (admin panel, one field) is the entire "turn on profit once real drivers are hired" step. The old `distance_tiers`/`max_delivery_fee`/`extended_zone_fee` columns and the `resolveDistanceBaseFee()` tier lookup are gone.
- New hard cutoff: `delivery_pricing_config.max_service_distance_km` (default 20) — a real route longer than this is refused outright rather than priced, replacing the old cap-and-still-serve behavior that was quietly losing money on long routes.
- New per-zone, time-boxed launch promo: `service_zones.promo_active`/`promo_cap_fee`/`promo_expires_at` — lets a zone's delivery fee be capped **below real cost** for a launch window (e.g. first few days), with an optional auto-expiry. `find_service_zone_for_point()` now returns these alongside the zone match so pricing needs no extra query.
- `admin.html`: replaced the tier-editor UI in Delivery Pricing with `margin_percent` + `max_service_distance_km` fields; added a "Launch promo" column with inline cap/expiry controls to the Service Areas table (same direct-update pattern as the existing self-arranged-radius control).
- Incidental fix: the pricing-editor's version-insert never carried `max_bundle_leg_km` forward, so every past edit through the admin panel would have silently reset it to the column default (15) instead of the founder's real value (3). Now preserved on save.

**Verified:** `GOOGLE_ROUTES_SERVER_KEY` still isn't live, so the new code can't be exercised over real HTTP past the Google Routes call (same limitation as everything else blocked on that key) — confirmed instead by extracting the exact new logic and running it against the real active config + a real OSRM road distance for the same order used in the live test (margin=0 reproduces the real payout exactly; margin=20% scales correctly; the 20km cutoff is exact at the boundary; the promo cap correctly overrides cost, correctly ignores expiry, correctly persists with no expiry set). Confirmed live against `netlify dev` that the missing-key error path is unchanged. Did not click through the new admin.html UI live (no admin credentials this session) — recommend a quick visual check.

**Files:** `netlify/functions/get-delivery-quote.js`, `admin.html`, migration `delivery_payout_based_pricing_and_zone_promo`.
**Full write-up:** `docs/systems/delivery-network-spec.md` §AA.

---

## 2026-09-18 — Stage 4 live end-to-end test: two real bugs found and fixed

**What happened:** tested the full multi-seller bundling flow live (seller → rider → customer) with `max_bundle_leg_km` temporarily raised to 15km so the real Isqalo/Sweet Corner pair could be used, since the real value (3km) is below their real distance. A real order was built through the actual payment triggers (not faked) since the Google Routes key still isn't live. The whole flow worked end to end — readiness gating, real 2-store pickup sequencing (correctly picked whichever store was actually nearer the driver, disagreeing with the quote's guess), partial-pickup handling, PIN confirmation, and a real GPS-computed payout (R75.30, correctly including the extra-pickup component).

**Two real bugs found and fixed:**
1. `advance-route.js`'s `start_delivery` couldn't handle `PARTIALLY_PICKED_UP` — a pre-existing gap (not introduced by Stage 4) where a partially-collected pickup could never start its delivery leg, since the state machine only allows `PICKED_UP → IN_ROUTE`, not `PARTIALLY_PICKED_UP → IN_ROUTE`. Fixed by upgrading to `PICKED_UP` first when needed.
2. `get_delivery_tracking()` (built in an earlier part of this session, before bundling existed) threw a real SQL error for any bundled delivery — its pickup-status subquery assumed exactly one pickup stop per route. `track.html` silently swallowed the error as "no tracking available," hiding the failure from the customer entirely. Fixed to report the earliest not-yet-completed pickup stop.

**Verified:** both fixes confirmed via SQL first, then live in the browser. All real test data cleaned up, zero leftover rows. `max_bundle_leg_km` dropped to its real target of 3 after the live pass succeeded — Stage 4 is now fully closed out.

**Files:** `netlify/functions/advance-route.js`, migration `fix_get_delivery_tracking_bundle_regression`.
**Full write-up:** `docs/systems/delivery-network-spec.md` §Z.
**Commit:** *(pending — see this entry's own commit; not pushed yet, per founder instruction)*

---

## 2026-09-17 — Admin-set self-arranged radius: skip the delivery network for hyperlocal sellers

**What shipped:** hyperlocal sellers (e.g. a residence student selling ice-cream/water) can now be flagged by an admin, via `admin.html`'s Manage Shops section, with a radius (km) within which their free-delivery orders never enter the driver/delivery pipeline at all — buyer and seller coordinate the handoff directly, same as every order did before this build. Mechanism: `get-delivery-quote.js` now checks this before the paid Google Routes call and returns `ineligible('self_arranged')`, which the existing checkout flow already silently treats as "no delivery quote" — zero changes needed to checkout.html or the delivery-creation trigger. New `sellers.self_arranged_radius_km` column; new admin-only RLS policy `sellers_admin_all` (there was no admin UPDATE policy on `sellers` at all before this).

**Files:** `netlify/functions/get-delivery-quote.js`, `admin.html`, migration `sellers_self_arranged_radius`.
**Full write-up:** `docs/systems/delivery-network-spec.md` §X.
**Commit:** *(pending — see this entry's own commit; not pushed yet, per founder instruction)*

---

## 2026-09-17 — Stage 4: real multi-seller cart bundling

**What shipped:** a cart spanning up to 2 distinct sellers now gets bundled into one delivery with multiple pickup stops before its one drop, instead of being refused. New migration adds `delivery_pricing_config.max_bundle_leg_km` (real target 3km, seeded at 15 during build) and changes `find_nearest_eligible_drivers` to rank across multiple sellers, plus a new `order_pickups_by_driver_distance` to sequence pickups from the driver's real position. `get-delivery-quote.js` prices a 2-seller cart via 2 plain Google Routes calls (cheaper than `optimizeWaypointOrder` for just 2 orderings) and stores the winning visiting order. `advance-route.js`'s `complete_pickup` now resolves the current pickup stop server-side and only transitions `deliveries.status` once every stop for a delivery is done (partial pickups no longer block moving to the next store). Fixed a real correctness bug this surfaced in `advance-delivery-on-fulfillment.js`: it was transitioning to `READY_FOR_DISPATCH` the instant any one seller on a shared order called it, correct only by accident for single-seller orders — now waits for every seller.

**Verified:** full transactional lifecycle test including the real (unmodified) payout trigger firing correctly for a 2-pickup route; live HTTP regression tests against `netlify dev` for the refusal/self-arranged paths. **Not yet verified:** the real Google Routes API call (no live key) and the live driver-auth HTTP/UI flow (no active browser session) — both named, tracked limitations, not silently skipped. `max_bundle_leg_km` stays at 15 (not dropped to the real 3) until those pass for real.

**Files:** `netlify/functions/get-delivery-quote.js`, `netlify/functions/lib/dispatch.js`, `netlify/functions/respond-to-driver-offer.js`, `netlify/functions/advance-route.js`, `netlify/functions/advance-delivery-on-fulfillment.js`, `netlify/functions/lib/batch-dispatch.js`, `logistics.html`, migration `delivery_stage4_multi_seller_bundling`.
**Full write-up:** `docs/systems/delivery-network-spec.md` §Y.
**Commit:** *(pending — see this entry's own commit; not pushed yet, per founder instruction)*

---

## 2026-09-17 — Founder correction: seller "ready" toggle, premature "delivered" popup, tracking-activation gate

**What was broken:** the seller dashboard let sellers pick any of 5 states (`Pending/Packaging/Fulfilled/Delivered/Returned`) for delivery-network orders. Marking `Fulfilled` (packed, not yet shipped) wrote `order_item_statuses.status='fulfilled'`, which `profile.html` reads as "Seller marked this as delivered. Did you receive it?" — so customers were prompted to confirm delivery before the order had even left the store. Root cause: an earlier same-session design correction (§J, Stage 7) reused this existing 5-state dropdown instead of building the plan's own §40 "simple binary ready toggle" — the aggregation logic was reused correctly, but the semantics ("fulfilled" == "delivered" from the customer's POV) weren't.

**What changed:**
- `seller-dashboard.html`: delivery-network orders (have a `deliveries` row) now get a binary `[Mark Ready for Pickup]` → `✓ Ready for Pickup` control instead of the 5-state dropdown; non-delivery-network orders are unaffected. New `sellers_select_own_order_deliveries` RLS policy on `deliveries` (there was none for sellers before) makes this possible.
- `profile.html`: delivery-network orders now derive customer-facing status from the real `deliveries.status`, not the `order_item_statuses` aggregate; the premature "did you receive it?" self-report prompt is suppressed for these orders — the driver's real PIN confirmation is now the only thing that can show "Delivered".
- `track.html`: fixed a related copy bug found while closing this out — the "no rider assigned yet" fallback text was still shown whenever driver coordinates are hidden by the earlier tracking-activation gate, even once a rider actually is assigned and collecting (just not yet visible per design). Now shows accurate copy for that state.
- Confirmed `advance-route.js`'s pickup-acceptance path never gated on seller readiness in the first place (verified by reading it, no change needed) — a biker showing up before the seller clicks "ready" was never blocked.
- Answered the standing "is order bundling built" question: multi-store cart bundling (different sellers in one delivery) is deliberately deferred per §B.2 (only one store exists to test against); multi-delivery route batching (different customers on one route) is already built and live (`evaluateBatchCandidates`, Stage 11).

**Files:** `seller-dashboard.html`, `profile.html`, `track.html`, migration `sellers_select_own_order_deliveries`.
**Full write-up:** `docs/systems/delivery-network-spec.md` §W.
**Commit:** *(pending — see this entry's own commit; not pushed yet, per founder instruction)*

---

## 2026-09-17 — Delivery network Stage 14 (notification system) built

**What happened:** Eleventh implementation stage, built entirely by me (touches the shared `lib/delivery-state.js` central to every delivery function, kept out of subagent hands). Plan §168 asks for centralized notification triggering rather than scattering calls across dispatch/pickup/PIN functions — `notify()` is now called from a single place, `transitionDelivery()` itself, so every future status-changing code path gets notifications automatically.

**Scope decision, made explicitly:** email only, not email+in-app. No customer-facing in-app notification feed exists anywhere in this codebase, and `track.html` (Stage 12) already gives customers live in-app status visibility — building a duplicate in-app notification center wasn't justified for a pilot with no real delivery volume yet. The `channel` column still supports `'in_app'` for later.

**What shipped:** new `notification_log` table with a unique dedup index (plan §111/169 — never double-send the same delivery-status email); new `netlify/functions/lib/notify.js` sending Resend emails for the 5 delivery states a customer actually needs to know about (`IN_ROUTE`, `ARRIVING`, `DELIVERED`, `FAILED`, `CANCELLED`), in the plan's specified warm/expressive tone, with the delivery PIN and a `track.html` link embedded directly in the relevant emails. `transitionDelivery()` now calls it on every successful transition (awaited, not fire-and-forget — a Netlify Function process can freeze the instant its handler resolves, so this matches the existing awaited-but-error-tolerant pattern already used for dispatch).

**Reconciled, not rewritten:** `send-on-the-way.js` (the existing service-collection "rep is on the way" email, a separate live system) had its own inline copy of the exact email header/footer chrome `lib/notify.js` also needs — per the plan's explicit "reconcile, don't duplicate... extend/wrap, don't rewrite" instruction, only that shared chrome now comes from `lib/notify.js`'s exported `emailShell()`/`esc()` helpers. The function's own trigger logic, auth, and rate-limiting are completely untouched. Verified byte-for-byte identical HTML output before/after via a side-by-side Node script — a true no-op refactor of a live path, not a behavior change.

**Verified:** all 3 touched files pass `node --check`; `notify()`'s two fast-paths (missing `RESEND_API_KEY`, non-notifiable event) unit-tested directly with a garbage Supabase client to guarantee no accidental real call; the dedup unique index tested for real against the database (exact duplicate correctly rejected, different event correctly allowed); `send-on-the-way.js`'s refactored output confirmed byte-identical to the original. Security advisor sweep clean relative to this stage. No PayFast/checkout/seller-dashboard/admin/logistics file touched.

**Known limitation, tracked not hidden:** no real Resend send was exercised end-to-end in this session's sandbox (no `RESEND_API_KEY` available locally) — verified at the unit/DB level only, same class of limitation already flagged for other frontend/integration work this session.

**Full write-up:** `docs/systems/delivery-network-spec.md` §P.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Founder decisions applied: real payout formula, real batch threshold, support contact, Google address search

**What happened:** Immediately after Stage 17 closed the full plan, the founder answered every remaining open item in §C in one message. Applied same-session: real driver payout formula, real batching ETA threshold, real support contact number, and the Photon→Google address-autocomplete switch.

**What shipped:**
- **Payout formula** (`base + per_km*route_km + per_extra_drop*(drops-1) + per_extra_pickup*(pickups-1) + per_min_over*max(route_minutes-free_minutes,0)`, real Rand values) replaces the old 75%-of-fee placeholder in both the authoritative Postgres completion trigger (uses the route's real final distance/duration/stop-count) and the pre-acceptance JS estimate shown to drivers (`netlify/functions/lib/payout-formula.js`).
- **Batching threshold** (90min hard cap, ~60min target) replaces the old flat-distance placeholder — estimated without an extra paid Google Routes call by combining a straight-line proxy for the unknown leg with the delivery's own already-real quoted duration for the known leg.
- **Support contact** (+27797662768) added as a real "Need help?" WhatsApp/call entry point on `track.html`.
- **Google Places autocomplete** replaces OpenStreetMap Photon on `checkout.html`/`profile.html`/`seller-dashboard.html`, via a new server-side proxy (`netlify/functions/google-places.js` — never a browser-facing key). **Ships with an automatic Photon fallback**, added after flagging the regression risk to the founder: since the real Google key isn't in Netlify yet and checkout is a live, payment-adjacent flow, a hard cutover would have broken address entry everywhere until the key is added. Google is preferred when available; Photon is the safety net until then, with zero further code changes needed once the key lands.

**Verified:** payout formula tested against two real completed-route scenarios with hand-computed expected amounts (both matched exactly, including the minimum-floor clamp); the Photon-fallback control flow tested via simulation (Google-success/Google-failure/aborted-request all behave correctly). All 8 touched/new files pass syntax checks. Security advisor sweep clean. No PayFast file touched.

**Known limitation, tracked not hidden:** the Google Places integration can't be live-tested until the real key exists in Netlify — built faithfully from documented API shapes, not yet exercised against a real response.

**Full write-up:** `docs/systems/delivery-network-spec.md` §U.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Full live end-to-end browser test finds and fixes two real production-blocking bugs

**What happened:** discovered mid-session that `umzila.store`'s Netlify deploys had silently stopped after Stage 6 — the account ran out of build-credit minutes, and every deploy since has failed with `"Skipped due to account credit usage exceeded"` (confirmed via the Netlify API's deploy history). Nothing from Stage 7 onward had ever run for real anywhere. Linked the local repo to the real Netlify site and ran `netlify dev` (pulling real env vars directly from Netlify, never through chat), then drove a real test order through the entire real pipeline across three real, separately-logged-in browser tabs (customer/seller/driver).

**Two real bugs found, both invisible to every earlier SQL-only test:**
1. **Every delivery offer acceptance was silently broken in production.** `transitionDelivery()` never selected `quote_id`/`destination_geo` on its `deliveries` queries; `respond-to-driver-offer.js` reads both directly off its return value, so both were always `undefined` and route creation failed with `reason: 'no_quote'` on every real accept, every time, silently reverting to `REASSIGNING`. A driver could never actually be assigned a route in this entire build until this test caught it. Fixed by adding both columns to `lib/delivery-state.js`'s two `SELECT`s.
2. **The pickup checklist could never load for a real order.** The live checkout flow has never once written to `order_items` (confirmed by a full codebase grep — zero write sites anywhere); only `orders.items` (jsonb) is reliably populated, but the Stage 9+10 pickup checklist and `route_stop_items`'s real foreign key both depend on `order_items`. Root-cause fixed (not a read-path patch) with a new trigger, `populate_order_items_on_payment()`, mirroring the existing `create_delivery_on_payment()` trigger exactly — purely additive, fires for every paid order.

**Verified:** both fixes re-verified live in the same browser session immediately after fixing — the full order flowed all the way through to `DELIVERED`, with a real auto-computed payout (R20.00, matching the real formula exactly), real live tracking, real feedback submission visible on the seller and admin dashboards, and 3 real confirmation emails sent via Resend (confirms Stage 14 genuinely works). All 4 new admin tabs confirmed rendering correctly with real data for the first time, including Stage 16's subagent-built Delivery Ops map. All test data (order, delivery, route, driver, feedback, notification log) cleaned from the real database afterward — zero leftover rows.

**Why this matters:** every prior stage's database-level testing this session was real and rigorous, but this was the first time the actual integration between functions — not each function's logic in isolation — was exercised. Both bugs were integration bugs, invisible to any test that manually assembled the data a function expected rather than actually calling the function that was supposed to produce it.

**Full write-up:** `docs/systems/delivery-network-spec.md` §V.
**Commit:** *(pending — see this entry's own commit; not pushed yet per founder instruction, Netlify is out of deploy credits)*

---

## 2026-09-17 — Delivery network Stage 17 (analytics) built — the full 196-section plan is now complete

**What happened:** Fifteenth and final implementation stage of the delivery network build. Unlike every other stage, the plan itself frames this one as explicitly lowest priority and "post-pilot-validation... not part of the launch checklist," since it needs real operational data to be meaningful — built anyway, structurally correct, per the founder's standing "nothing gets left out" instruction, with the honest caveat that it will show near-empty numbers until real delivery volume exists.

**What shipped:** two Postgres views (`route_profitability_v`, `delivery_analytics_summary_v`) over existing tables, no new tables. Exposed only through two admin-gated `SECURITY DEFINER` functions (cross-seller/cross-customer aggregates have no natural per-row RLS scoping, so the admin check lives inside the function, same pattern as `get_delivery_tracking`). New "📈 Delivery Analytics" admin tab: a KPI summary grid and a per-route profitability table matching the plan's own "ROUTE #348" breakdown example.

**Deliberately incomplete, documented not hidden:** average pickup time, rider acceptance time, and customer ETA accuracy (plan §99) need per-event timestamp diffing against `delivery_events` — a meaningfully bigger, harder-to-verify piece of SQL, left out and tracked (noted both in the docs and directly in the admin UI) rather than shipped untested. Per-service-zone analytics (plan §144) would need a real schema addition (deliveries don't currently retain which zone they matched) — not added casually for the lowest-priority stage of the build.

**Verified in the database:** both RPCs tested for real — non-admin correctly rejected, admin correctly sees results, and a constructed test scenario's exact arithmetic checked (a R40 delivery, R30 driver payout → R10 remaining, computed correctly). All test data cleaned up. Security advisor sweep clean relative to this stage.

**Full write-up:** `docs/systems/delivery-network-spec.md` §T.
**Commit:** *(pending — see this entry's own commit)*

**This closes the full 196-section delivery network plan.** All 17 stages are built (Stage 4's bundle engine remains a deliberate, founder-approved no-op; Stage 13b, found missing mid-session, was built rather than left out). What remains is entirely founder-side: the outstanding items in the spec's §C action list, and watching the system run once real delivery volume exists to validate what this stage's numbers actually show.

---

## 2026-09-17 — Delivery network Stage 13b (delivery feedback / compliments & complaints) built

**What happened:** Fourteenth implementation stage — the gap found and flagged while closing out Stage 11 (a real stage added during the original plan reconciliation, between Stage 13 and 14, that got missed while working through 12/13/14/15/16 in a different order). Built now, in full, per its original spec. Built entirely by me.

**What shipped:** new `delivery_feedback` table (one submission per delivery, enforced by a unique index) and `netlify/functions/submit-delivery-feedback.js` — the only place a row is created. Resolves `seller_id`/`driver_id` itself from the delivery's actual route rather than trusting the client, a deliberate tightening beyond the plan's literal "customer can insert their own" RLS wording: there is no client-facing INSERT policy at all, closing off a possible complaint-misattribution path before it could be a problem. Three frontend surfaces: `track.html` gets a post-delivery "How was your delivery? ♡ Loved it / Something went wrong" prompt (plan's exact copy) with category buttons for complaints; `seller-dashboard.html` gets a new "Feedback" tab scoped to the seller's own shop; `admin.html` folds a feedback list into the existing Stage 16 Deliveries section (as the plan itself said to do, not a separate admin build), each entry linking into the existing delivery-timeline drill-in.

**A testing mistake caught mid-session, not a product bug:** an RLS negative-test initially tried to reuse a `set_config('role', 'authenticated', ...)` call from a separate, earlier tool call — those settings don't carry across connections, so it silently ran as the bypass-RLS service connection and gave a false pass. Caught by checking the row actually existed afterward, and correctly re-verified within a single transaction (the same pattern already used successfully for every other RLS test this session).

**Verified:** all 4 touched files pass syntax checks; the seller_id/driver_id resolution logic tested against a real route; the one-per-delivery unique index tested for real; RLS re-verified correctly (unrelated user sees nothing, raw client INSERT correctly rejected). Security advisor sweep clean relative to this stage. No PayFast/checkout/logistics file touched, and no changes anywhere outside this stage's own three frontend surfaces plus the one new function.

**Known limitation, tracked not hidden:** no local Netlify dev environment to visually confirm any of the three frontend surfaces render correctly — same class of limitation as every other frontend piece this session.

**Full write-up:** `docs/systems/delivery-network-spec.md` §S.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Delivery network Stage 11 (optional dynamic batch offers) built — and a missed Stage 13b found

**What happened:** Thirteenth implementation stage. Explicitly marked optional by the plan itself, built anyway per the founder's standing "nothing gets left out" instruction. Built entirely by me (touches the shared dispatch/accept code path). While closing this out, found that "Stage 13b — Delivery feedback (compliments/complaints)" — a real stage added during the original plan reconciliation, between Stage 13 and 14 — was never built, having been missed while working through 12/13/14/15/16 in a different order. Tracked explicitly, not silently dropped; it's next.

**What shipped:** new `find_batchable_routes()` RPC (mirrors `find_nearest_eligible_drivers`'s exact pattern/lockdown) finds an already-moving driver's route close enough to a new pickup to add it as a batch stop. `netlify/functions/lib/batch-dispatch.js`'s `evaluateBatchCandidates()` tries this first when a delivery becomes `READY_FOR_DISPATCH`, only falling through to the existing idle-driver dispatch if nothing's close enough. `respond-to-driver-offer.js`'s accept path now branches on `offer_type` — a `'batch_addition'` offer appends (pickup, drop) stops to the end of the existing route instead of creating a new one, closing a gap that file's own Stage 10 comment had explicitly flagged and left open. Deliberately simplified to append-only (not the plan's fuller 3-option route-insertion comparison) — tracked as a future enhancement once a driver carries 3+ simultaneous stops.

**Founder input still pending, used as a placeholder, not invented silently:** the real ETA-impact threshold (already tracked in the spec's action list) has no live routing/duration available internally, so it's a straight-line-distance proxy (1.5km) until a real number is given and Google Routes is live.

**Verified in the database:** the new RPC tested for real (fresh nearby driver found; stale/not-yet-started routes correctly excluded); a full batch scenario mirrored at the SQL level end to end (existing route, new delivery, candidate found, offer created, stops correctly appended at the right sequence, delivery correctly linked to the shared route) — all cleaned up, zero leftover rows. Security advisor sweep clean relative to this stage. No PayFast/checkout/seller-dashboard/admin/logistics/track file touched.

**Known limitation, tracked not hidden:** no local Netlify dev environment to exercise the real HTTP path end to end — verified via direct SQL mirroring the JS's exact operations, plus syntax checks, not a live function invocation.

**Full write-up:** `docs/systems/delivery-network-spec.md` §R.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Delivery network Stage 15 (homepage active-delivery widget) built

**What happened:** Twelfth implementation stage. The plan itself notes this is "substantially delivered by Stage 12," kept as its own stage only for numbering — cosmetic polish per plan §50's exact state-by-state widget spec. Built entirely by me, small and self-contained, no new migration.

**What shipped:** a widget at the top of `index.html`, above the hero carousel, shown only to a signed-in customer with a non-terminal or recently-delivered `deliveries` row. Status-driven copy through "being prepared" → "with a driver" → "on the way"/"arrived" → "delivered ✓" (which then correctly disappears again 2 hours after `delivered_at`, per §50's "no need to permanently occupy homepage real estate").

**One deliberate scope narrowing:** §50's "During active travel" example text is a literal ETA ("Arriving in about 7 minutes") — this build has no ETA-recompute engine (consistent with the founder's own early instruction ruling out in-page routing machinery), so a fabricated minutes figure would be dishonest. Used honest status copy instead, the same principle `track.html`'s staleness label already applies.

**Verified:** `index.html`/`style.css` inline scripts syntax-check clean; the widget's exact `deliveries` query tested for real against the database as the owning customer, confirmed correct. No new migration or RLS change — reuses the existing `deliveries_select_own` policy.

**Full write-up:** `docs/systems/delivery-network-spec.md` §Q.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Delivery network Stage 16 (admin operations dashboard) built — closes Stage 13's PIN-unlock gap

**What happened:** Tenth implementation stage. The plan's own text for this stage was terse but its execution breakdown flagged it as the most parallelizable stage in the whole build (6 independent units, disjoint files/tables). Fixed a security prerequisite and built the pricing editor personally; dispatched two genuinely parallel subagents for the rest — same pattern as Stage 8, every claim independently re-verified against the real database and every diff hunk read personally before trusting it.

**Prerequisite gap found and fixed first:** `deliveries`, `delivery_events`, `delivery_quotes`, `driver_offers` had no admin RLS policy at all (unlike every other delivery-network table) — admins couldn't read them from the browser. Added the standard `*_admin_all` policy to all 4, verified with a real RLS test.

**What shipped, in `admin.html` only:**
- **Delivery Ops** — live Leaflet/OSM map of online drivers (new `list_online_driver_locations()` RPC, `SECURITY INVOKER`) + a riders roster with an eligible⇄suspended toggle.
- **Deliveries** — recent-deliveries list with a click-to-expand `delivery_events` timeline, and an exceptions view surfacing PIN-locked deliveries (with a real **Unlock PIN** action — clears the lock and logs a `PIN_UNLOCKED` event, closing the exact gap Stage 13 flagged and tracked), stale unaccepted offers, and failed deliveries.
- **Delivery Pricing** — `delivery_pricing_config` editor. Every save inserts a new version row and only flips the old one's `is_active` off; version numbers and their numeric fields are never mutated, so historical quotes stay accurate against what they were actually priced under.

**Verified:** RLS prerequisite tested directly (non-admin sees nothing, admin sees/writes everything); new RPC tested against real inserted-then-cleaned-up driver rows; the PIN-unlock query/update/event-log path tested end to end; the pricing-versioning insert/deactivate logic tested and restored to the original single-version production state (zero net data change). Security advisor sweep clean relative to this stage. Full `admin.html` diff read hunk-by-hunk, confirmed scoped to this stage only — no PayFast/checkout/seller-dashboard file touched.

**Known limitation, tracked not hidden:** `drivers` has 0 rows in production right now (dispatch has never fired against a real order yet), so the map/roster couldn't be visually smoke-tested — DB-level and syntax verification only, same class of limitation already flagged for `track.html` in Stage 12.

**Full write-up:** `docs/systems/delivery-network-spec.md` §O.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Delivery network Stage 12 (customer tracking) built

**What happened:** Ninth implementation stage, built entirely by me. Chosen next because Stage 13 had just closed the pipeline's last hard blocker, making this the customer-facing payoff of the whole build — and the founder had given an explicit spec for it earlier in the session (no in-page GPS turn-by-turn; show "last seen Xm ago" once the rider's position is more than 90s stale).

**What shipped:** `track.html` — a signed-in customer tracking page using Leaflet + OpenStreetMap tiles (free, keyless, consistent with the earlier decision to keep any Google Maps key server-only). Shows a friendly 5-stage status (collapsing the internal 16-state enum), the destination pin, and the assigned rider's last known position — greyed out with a "last seen Xm ago" label once older than 90s, never shown as falsely live. A "📍 Track delivery" link was added to each trackable order in `profile.html`. New `get_delivery_tracking()` RPC — a narrow `SECURITY DEFINER` function rather than a new broad RLS policy on `drivers`, so a tracking customer only ever sees a lat/lon + timestamp, never the driver's own identity/status fields. Also closed a small pre-existing gap: `deliveries.tracking_enabled` had existed since Stage 5 but nothing ever set it — the payment trigger now sets it `true` on every new delivery.

**Verified in the database:** RPC ownership check (returns nothing for a non-owning caller), correct destination/driver coordinate decoding, correct null-driver-position before assignment, and the >90s staleness condition exercised against a deliberately stale test fixture. All test data cleaned up. Security advisor sweep clean relative to this stage.

**Known limitation, tracked not hidden:** no local Netlify dev environment was available to live-browser-test `track.html` this session — verified via syntax check and real database-level RPC testing only, consistent with every other stage's frontend work this session. Founder should click through it once a real delivery exists.

**Full write-up:** `docs/systems/delivery-network-spec.md` §N.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Delivery network Stage 13 (PIN delivery confirmation) built — closes the pipeline end-to-end

**What happened:** Eighth implementation stage, built entirely by me (payment-adjacent: fires the Stage 10 payout trigger, so no subagent). Prioritized over Stages 11/12 because Stage 10 deliberately dead-ended at `ARRIVING`/`PIN_REQUIRED` with no way to actually complete a delivery — this was the one hard blocker left in the whole pipeline.

**What shipped:** `deliveries.pin_attempt_count`/`pin_locked_at` columns, and `confirm-delivery-pin.js` — the only function in the codebase permitted to set a delivery to `DELIVERED`, enforcing design principle #10 ("no PIN, no completed delivery") literally. Verifies caller identity via `route_stops → routes → drivers` (never trusts client-supplied ids). A wrong PIN never changes status; 5 wrong attempts locks the delivery (423, admin-unlock-only) — going beyond the plan's own text, which only asked for logging. On a correct PIN: transitions to `DELIVERED`, completes the drop stop, and completes the route (firing the Stage 10 payout trigger) if that was the last stop — checked generically ("are all stops done"), not hardcoded to one stop. `logistics.html`'s driver UI got a real PIN entry form replacing the Stage 10 "coming soon" placeholder.

**Verified in the database:** full lifecycle — correct PIN on first try enters `PIN_REQUIRED`; 4 wrong attempts confirmed to leave status unchanged; 5th wrong attempt confirmed to lock; after simulated admin unlock, correct PIN confirmed to reach `DELIVERED`, complete the stop and route, and auto-compute the exact correct payout via the existing trigger. Security advisor sweep clean relative to this stage — all findings present predate Stage 13.

**Known gap, tracked not hidden:** no admin UI yet to unlock a PIN-locked delivery (Stage 16) — today that means a direct DB update; acceptable for a 2-rider pilot.

**Full write-up:** `docs/systems/delivery-network-spec.md` §M.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Delivery network Stages 9+10 (routes, pickup checklist) built — two more gaps caught

**What happened:** Seventh implementation stage, built in the corrected dependency order (routes before route_stop_items, already flagged in the execution plan). Backend built directly (extends the payment-adjacent accept flow); the route/pickup UI delegated to one subagent against a precise contract, then reviewed in full.

**What shipped:** `routes`/`route_stops`/`route_stop_items`/`driver_payouts` tables, an automatic payout-on-route-completion trigger (correctly locked down from the start this time), `advance-route.js` (start route → pickup checklist with correct partial-pickup handling → start delivery leg → arrive) which deliberately stops before `DELIVERED` since PIN confirmation doesn't exist yet, and the corresponding `logistics.html` UI extending Stage 8's Delivery panel.

**Two more real gaps caught during my own review (this is now a clear pattern across Stages 5-10, not a one-off):** driver read access to `deliveries`/`order_items` was entirely missing (worked by accident only because the two test drivers are also admins — would have silently broken for any real future non-admin driver); and `route_stops.location` came back as raw unusable EWKB hex over the API, confirmed live, with no "Navigate to customer" link possible at all as a result. Both fixed — new RLS policies mirroring the existing pattern, and a new `SECURITY INVOKER` coordinate-decoding function that both stops' navigation links now use.

**Verified end-to-end in the database:** the full start→partial-pickup→full-pickup→start-delivery→arrive sequence with two real order items, confirming partial pickup correctly doesn't collapse the route; automatic payout computation verified against the exact expected amount; explicit confirmation nothing in this stage can reach `DELIVERED`.

**Full write-up:** `docs/systems/delivery-network-spec.md` §L.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Delivery network Stage 8 (rider dispatch) built — two real security gaps caught and fixed

**What happened:** Sixth implementation stage, built via two genuinely parallel subagents (backend dispatch functions; the `logistics.html` rider UI) working against contracts with zero file overlap — the first stage since address infrastructure safe to split this way. Both reviewed in full afterward.

**What shipped:** `drivers`/`driver_offers` tables, a nearest-eligible-driver RPC, new `dispatch.js`/`driver-heartbeat.js`/`respond-to-driver-offer.js`/`dispatch-delivery.js` functions, `advance-delivery-on-fulfillment.js` extended to trigger dispatch inline (no cron needed for this pilot's scale), and a new "Delivery" panel in `logistics.html` (online toggle, heartbeat, offer accept/decline).

**Two real security gaps caught during my own post-build verification (not self-reported by either agent):** the new dispatch RPC was directly callable by `anon`/`authenticated` despite an attempted `REVOKE FROM PUBLIC` — Supabase grants new functions to those roles separately from `PUBLIC`, a gotcha already documented in this project's memory from an earlier session. Then found **my own** Stage 5/6 trigger functions had the identical gap — repeated a mistake I'd previously documented. Both fixed via a full `get_advisors` sweep; trigger firing re-verified unaffected.

**One real data gap discovered by testing:** the dispatch chain couldn't be exercised at all until testing surfaced that Isqalo's `sellers.pickup_geo` is still `NULL` — the Stage 2 pickup-address UI exists but nobody's used it yet. Set a clearly-flagged placeholder to unblock testing; still needs founder confirmation (also affects Stage 3 pricing, not just dispatch).

**Verified end-to-end in the database, not per-file:** the full `READY_FOR_DISPATCH → offered → accepted → ASSIGNED` chain, the nearest-driver RPC, the concurrent-offer protection, and the complete event timeline. All test data cleaned up.

**Full write-up:** `docs/systems/delivery-network-spec.md` §K.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Delivery network Stage 7 (seller fulfillment hook) built — with a real design correction

**What happened:** Fifth implementation stage. The original execution plan called for a new "Mark ready" button and a check against `order_items.fulfillment_status`. Investigating before building surfaced that column is genuinely dead (no constraint, every row still `'pending'`, nothing ever writes to it) — and that `seller-dashboard.html` already has a real, working, multi-seller-aware fulfillment mechanism that solves exactly the problem Stage 7 needed to solve. Built a small hook into that existing mechanism instead of a duplicate one.

**What shipped:** new `netlify/functions/advance-delivery-on-fulfillment.js` — advances a linked delivery from `PENDING` to `READY_FOR_DISPATCH` once the existing seller-fulfillment code derives that every seller on an order is done, via Stage 6's `transitionDelivery()`. Wired into `seller-dashboard.html`'s existing `updateOrderFulfillment()`, fire-and-forget, never able to break the working flow it hooks into.

**Verified end-to-end in the database** — the first test in this build exercising Stages 5, 6, and 7 together (order → paid → delivery created → advanced to ready), not just in isolation.

**Full write-up:** `docs/systems/delivery-network-spec.md` §J.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Delivery network Stage 6 (delivery status state machine) built

**What happened:** Fourth implementation stage. Built entirely directly (no subagent — the enum, the auto-logging triggers, and the JS transition map are too tightly coupled to split across agents safely).

**What shipped:** `deliveries.status` is now a real Postgres enum (16 states, plan §112) — invalid values rejected by the type system itself. New `delivery_events` table, auto-populated by two DB triggers (on creation, and on any actual status change) so the audit trail can never be silently skipped by a future code path that forgets to log it. New shared `netlify/functions/lib/delivery-state.js` — every future stage must call its `transitionDelivery()` instead of writing raw status updates; it validates the transition against an explicit allowed-transitions map, guards against two callers racing to change the same delivery, and optionally logs a specific named event with actor attribution.

**Verified two ways, not just reviewed:** directly in the database (creation/status-change logging, idempotent no-op on a same-value re-set, invalid enum value correctly rejected), and via an 11-assertion logic test of the helper itself (valid/invalid transitions, concurrency conflict, named-event logging, actor validation) — all passed.

**Full write-up:** `docs/systems/delivery-network-spec.md` §I.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Delivery network Stage 5 (checkout integration / payment→delivery trigger) built

**What happened:** Third implementation stage — the one the plan itself flagged as highest-risk relative to the "never touch PayFast files" rules. Built entirely directly, no subagent, given that risk profile.

**Real bug caught during design (not shipped, then fixed):** verifying the trigger's assumptions surfaced that `orders.order_status` is also set to `'paid'` by a completely separate flow — `complete-seller-enrollment.js` (seller-enrollment fee payments share the `orders` table). A naive trigger would have created phantom delivery rows for those. Fixed by gating the trigger on `delivery_quote_id IS NOT NULL`, which also directly encodes the plan's own "delivery must be evaluated before payment" principle.

**What shipped:** `orders` gained `delivery_quote_id`/`priority_fee`; new `deliveries` table; a Postgres trigger (the founder-confirmed approach) creates the delivery job the instant an order is marked paid, PIN generated correctly for guests and signed-in customers alike. **Verified with a real transactional test in the database**, not just review: a synthetic seller-enrollment order correctly got no delivery row, a synthetic quoted product order correctly got one, and a simulated ITN retry correctly didn't duplicate it. `checkout.html` now writes the quote id onto the order only when the server actually confirmed it was applied — verified directly by simulating both the confirmed and rejected server responses.

**Not touched:** `payfast-itn.js`, `generate-payfast-signature.js`, `charge-payfast-token.js` (confirmed via `git status`). `complete-order-payment.js` read for reference only.

**Full write-up:** `docs/systems/delivery-network-spec.md` §H.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Delivery network Stage 3 (real road-distance pricing) built, not yet live

**What happened:** Second implementation stage. Built directly (migrations, `validate-cart.js`, `checkout.html`) plus one parallel subagent for the new pricing-engine function, independently verified (full line-by-line review including its custom EWKB coordinate parser) before acceptance.

**What shipped:** `delivery_pricing_config` (seeded with the founder-confirmed R36 road-distance tariff table) and `delivery_quotes` tables. New `netlify/functions/get-delivery-quote.js` — checks service-zone eligibility before calling the paid Google Routes API, refuses multi-seller carts cleanly (tracked, unreachable today), ports the existing fee-calculation logic (per-seller surcharge, free-delivery threshold, bulk stepping, custom overrides, fee cap) and swaps only the base fee from class-based to distance-tier-based. `validate-cart.js` now accepts an optional locked `quoteId` and uses it as the authoritative fee when valid, falling back to its existing unchanged behavior otherwise. `checkout.html` opportunistically requests a quote once a real address is picked, entirely non-blocking.

**Not live yet, by design:** the new pricing engine needs `GOOGLE_ROUTES_SERVER_KEY` (not yet provided) and returns a clear, specific error until it's added — no silent straight-line-distance fallback, per the plan's explicit rule against that. Verified live that today's checkout is completely unaffected either way (identical totals rendered with the new code in place).

**Full write-up:** `docs/systems/delivery-network-spec.md` §G.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Delivery network Stage 2 (address infrastructure) built

**What happened:** First actual implementation stage of the delivery network (see the two entries below for the planning that led here). Built directly (schema migrations, `checkout.html`) plus three subagents working in parallel on genuinely disjoint files, each independently verified (syntax-checked, RLS assumptions confirmed against live `pg_policies`, confirmed no PayFast files touched) before being accepted.

**What shipped:** `profiles`/`sellers`/`orders` gained geo/PIN/instruction columns (PIN backfilled for all 31 existing profiles); new `service_zones` table + two PostGIS RPC helpers. `checkout.html` and `profile.html` now capture real coordinates from the site's existing free OpenStreetMap Photon autocomplete (extended, not duplicated with a new provider) and invalidate them correctly if the address is hand-edited afterward — verified live end-to-end. `seller-dashboard.html` gained a pickup-address confirmation UI; `admin.html` gained a Service Areas editor (center+radius circle zones); new `netlify/functions/check-service-zone.js` does the eligibility check.

**One tracked gap (not blocking):** no formatted-address text column on `sellers` yet, only coordinates — deferred until Stage 16/8 actually need to display it, rather than adding a column speculatively now.

**Full write-up:** `docs/systems/delivery-network-spec.md` §F.
**Commit:** *(pending — see this entry's own commit)*

---

## 2026-09-17 — Delivery network: planning complete (audit + spec + execution plan), no implementation yet

**What happened:** Founder pasted a full 196-section delivery/logistics network design doc (address validation, service zones, road-distance pricing, multi-store bundling, rider dispatch/batching, route/stop state machines, customer tracking + PIN confirmation, notifications, admin ops, animation system, 20 final design principles). Asked for: an audit against the real schema, a concrete execution plan produced by Fable (`model: fable` via the Agent tool) fed with that audit, reconciliation against the full original plan to catch anything Fable's plan missed, and a persistent spec document to keep returning to across sessions.

**What was done:**
- Enabled PostGIS on the live Supabase project (`create extension postgis`).
- Full schema/codebase audit — key finding: a rich fulfillment state machine (`order_item_statuses`) already exists for *service* pickup/return (July 2026 build), plus a `rep_availability`/`logistics.html` rep app, plus a live, working delivery-fee tariff in `checkout.html`/`validate-cart.js` — none of which the original plan (written without schema access) could have known about.
- Wrote `docs/systems/delivery-network-spec.md`: full original plan preserved verbatim, founder's explicit modifications recorded (fixed R15 priority fee, use the live tariff not the plan's illustrative one, defer the bundle *engine* but design schema for it, no in-page GPS nav — just 90s position-staleness degradation on the customer map), a running "action needed from founder" list, and Fable's full execution plan (concrete migrations, files, parallelizable work units, and flagged concerns per stage).
- Reconciled Fable's plan against the full 196 sections and caught two real gaps Fable's plan didn't cover anywhere: compliments/complaints (§96–98) had no table/file/stage at all, and `driver_payouts` was referenced but never actually created in any migration. Both patched into the plan (new Stage 13b; `driver_payouts` added to Stage 10). Also added priority-aware dispatch ordering (§22) which Fable's simplified nearest-driver algorithm had dropped.

**Follow-up same day — all three judgment-call decisions resolved:** founder reviewed and decided all three: (1) Postgres trigger for "payment confirmed → delivery job created" confirmed as sufficient, with a narrow conditional pre-authorization to touch PayFast-adjacent files only if the trigger genuinely proves insufficient during build; (2) use the plan's own illustrative §12 R36 road-distance tariff table as the real live pricing, not a price-neutral layer on the old class-based tariff; (3) rejected exposing any Google Maps key in the browser — a second, narrow Fable consult confirmed a better approach was already half-built: `checkout.html` already has a free, keyless OpenStreetMap Photon-based address autocomplete live in production, which gets extended to `seller-dashboard.html`/`profile.html` instead of adding a Google browser key; Google's role shrinks to one server-only key (Routes API pricing, optionally Address Validation) restricted by API scope with a billing alert, never reachable from PayFast-adjacent functions. Fable flagged one real follow-up (not blocking): the public Photon instance has no SLA and should be self-hosted once usage across three pages is live, with a graceful manual-entry fallback on failure in the meantime.

**Not done yet:** no delivery-system code or tables have been written beyond enabling PostGIS. Stage 2 (address infrastructure) is next.

**Full write-up:** `docs/systems/delivery-network-spec.md` — this is the living reference; keep returning to it rather than re-deriving the plan.
**Commit:** `f84ae58` (spec + execution plan), plus a follow-up commit for the sign-off resolutions.

---

## 2026-09-16 — Fix signed-in Buy Now: unawaited cart sync overwrote it after load

**Reported as:** Logged-in buyer using Buy Now on a shop page saw the correct shop/price banner, but the order summary showed "1 item" with no item rendered, R0 total, and delivery stuck at R12 (the "small" class fallback). Paying said "cart is empty."

**Root cause:** `checkAuth()` (checkout.html) calls `updateAuthUI(user)`, which fires `syncCartOnLogin(user)` **without awaiting it**, right after `loadCart()` has already correctly rendered the buy-now item. `syncCartOnLogin()` has no concept of a buy-now cart — it only looks at `ss_cart` (empty during Buy Now) and the buyer's `carts` table row (possibly stale from earlier sessions) — and unconditionally overwrites `state.cart` with whatever it finds a moment later, after the correct render already happened. Its own item-mapping was also a fourth copy of the same incomplete-field bug (no `delivery_class`/`seller_id`/etc.), which is why delivery fell back to R12.

**Fix (`checkout.html` only):**
- Added `state.isBuyNow`, set true inside `loadCart()`'s buy-now branch.
- `syncCartOnLogin(user)` is now only called when `!state.isBuyNow` — a buy-now cart must stay fully isolated from the buyer's real cart.
- `syncCartOnLogin()`'s merge now re-fetches fresh product data via `refreshCartItemsFromProducts()` instead of trusting the stale/incomplete server-cart shape directly (fixes the same bug for the *normal* signed-in flow too).

**Full write-up:** `docs/systems/checkout-cart-loading.md`
**Commit:** `cb56c55`

---

## 2026-09-16 — Fix shop.html cart items dropping delivery/pricing data; add custom delivery price

**Reported as:** Buy Now on a shop page (Isqalo Shisanyama, R99 plate) sent the buyer to checkout with the wrong delivery fee (R12 "small" instead of the product's real R22 "medium").

**Root cause:** `shop.html` has its own separate, minimal cart-item builder (not shared with the main site's `script.js` — there's no shared JS module between pages) that only ever carried `id/title/price/qty/size/img/stock/maxQuantity`. It never included `delivery_class`, `seller_id`, `listing_type`, `free_delivery`, `units_per_trip` — for either "Add to Cart" *or* "Buy Now", and for both the product-modal button and the card's quick "+ Add" button (which used an even more minimal snapshot than the modal). checkout.html's own DB re-fetch usually backfilled `delivery_class`/`seller_id`, which is why it *usually* looked fine — but on any fetch failure it silently fell back to the untouched (missing) client data, producing the wrong fee or, worst case, letting a $0-priced item through.

**Fix:**
- `shop.html`: unified both entry points onto one `buildCartItem()` that carries the full field set; the card quick-add now resolves the full product record from `allProducts` (same as the modal already did) instead of a stripped-down snapshot; added a price-unavailable guard on both buttons. Also removed an unrelated pre-existing bug: a broken `updateCartCount()` call in a second, separate `<script>` block that threw `ReferenceError` on every page load (the function is scoped to the first block's IIFE and was never global; the badge is already correctly initialized from within that first block).
- `checkout.html`: both cart-loading paths (`refreshCartItemsFromProducts` for guest/buy-now, `loadAndValidateCartItems` for signed-in server cart) now backfill `listing_type`/`free_delivery`/`units_per_trip`/custom `delivery_price` too, and a failed product re-fetch now throws (surfaced as an explicit empty-cart error) instead of silently trusting incomplete client data.
- `netlify/functions/validate-cart.js`: server-authoritative rejection (400) if a physical product's resolved price is ≤0; mirrors the custom delivery price override logic exactly.
- `admin.html`: added "Custom Delivery Price (R)" to product create/edit, stored at `products.metadata.delivery_price` (no new column) — overrides the Small/Medium/Large class price for that product.

**Full write-up:** `docs/systems/checkout-cart-loading.md`
**Commit:** `d45f913`
