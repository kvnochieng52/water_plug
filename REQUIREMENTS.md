# WaterPlug — Water Supply Marketplace

A two-sided mobile marketplace that connects water consumers to the nearest
registered water supplier/filler. The platform earns a commission on every
completed sale and a one-time registration fee from suppliers.

---

## 1. Vision & Scope

### 1.1 Problem
Finding a reliable, nearby water supplier (bowser, tank filler, borehole
operator) is ad-hoc. Consumers rely on word of mouth, and suppliers have no
central channel to reach new customers.

### 1.2 Solution
A mobile app + backend where:
- Suppliers register (one-time fee), publish their service areas, capacities
  and pricing, and receive requests.
- Consumers register for free, pick their area, request water, and are
  matched to the nearest available supplier.
- The platform takes a commission per completed sale.

### 1.3 In scope (MVP)
- Supplier & consumer registration (phone/OTP auth).
- Supplier onboarding payment (KES 200, one-time, via M-Pesa STK push).
- Supplier profile: areas served, vehicle/tank capacities, price per capacity.
- Consumer water request flow (pick area + capacity + delivery address).
- Nearest-supplier matching (by area + geolocation distance).
- In-app order lifecycle: `pending → accepted → en_route → delivered → paid`.
- Payment on delivery recorded by supplier; platform commission auto-applied.
- Rating & review after delivery.
- Admin web panel (Laravel Nova / Filament) for approvals, disputes, payouts.

### 1.4 Out of scope (post-MVP)
- Subscription / scheduled recurring deliveries.
- In-app wallet, supplier payouts via bank.
- Multi-language beyond English + Swahili.
- Real-time driver tracking map (will be a “stub” for MVP — ETA text only).
- Delivery route optimisation.

---

## 2. Personas

| Persona | Needs | Key actions |
|---|---|---|
| **Consumer** (household / business) | Fast, reliable delivery, fair price | Register, request water, pay, rate |
| **Supplier / Filler** (bowser operator, tank truck owner) | New customers, more trips | Register, pay 200, set areas + capacities, accept/decline requests, mark delivered |
| **Platform Admin** | Keep marketplace healthy | Approve suppliers, resolve disputes, view revenue, manage areas |

---

## 3. Functional Requirements

### 3.1 Authentication
- Phone-number-based signup with OTP (6-digit, 5 min TTL).
- One account per phone number; role is chosen at signup (`consumer` | `supplier`).
- JWT (Laravel Sanctum personal access tokens) for mobile API auth.

### 3.2 Supplier onboarding
- Fields: full name, business name (optional), phone, ID / business reg no,
  list of operating areas (multi-select from admin-managed areas),
  list of capacities offered with price per litre or per tank
  (e.g. 5 000 L @ KES 3 500, 10 000 L @ KES 6 500).
- Upload: profile photo, vehicle photo (optional).
- Registration fee: **KES 200 one-time**, paid via M-Pesa STK push.
- Account is `pending_approval` until admin approves.
- Supplier can toggle `available` / `unavailable` from the app.

### 3.3 Consumer flow
1. Register (name, phone, default delivery address, GPS pin).
2. Tap **Request Water** → select area → select capacity → confirm address.
3. App shows up to 5 nearest available suppliers for that capacity in that
   area, sorted by distance + rating.
4. Consumer picks one (or taps **Auto-match nearest**).
5. Supplier receives push notification → accepts or declines (60 s TTL).
6. On accept: order moves to `accepted`, ETA shown.
7. Supplier marks `en_route`, then `delivered`.
8. Consumer confirms delivery → marks `paid` (cash / M-Pesa to supplier).
9. Consumer rates supplier 1–5 ⭐ and leaves optional comment.

### 3.4 Matching rules
- Filter by: `area_id` in supplier's `areas`, `capacity` in supplier's
  `capacities`, `supplier.available = true`, `supplier.status = approved`.
- Sort by: `distance_km` ascending, then `rating_avg` descending.
- If no supplier matches within the area, widen to adjacent areas
  (admin-defined adjacency) before returning empty.

### 3.5 Commissions & fees
- Registration fee: **KES 200**, non-refundable, one-time per supplier.
- Platform commission: **configurable percentage** (default **5 %**) of the
  order total. Recorded against each order on `paid`.
- Commission does **not** block the transaction — it is tracked and settled
  separately with the supplier (post-MVP: auto-deduct from wallet).

### 3.6 Ratings & reviews
- Consumers rate suppliers only after an order is `paid`.
- Supplier's `rating_avg` and `rating_count` denormalised for fast matching.
- One review per order.

### 3.7 Admin panel
- CRUD: areas, capacity presets, users, suppliers.
- Approve / reject supplier applications.
- View orders, filter by status/date/area/supplier.
- View revenue: registration fees + commissions.
- Resolve disputes (manual order status override + note).

### 3.8 Notifications
- Push (FCM) + SMS fallback (Africa's Talking) for:
  - New request → supplier.
  - Order accepted / en route / delivered → consumer.
  - Supplier approved / rejected.
  - OTP codes (SMS only).

---

## 4. Non-Functional Requirements

- **Availability**: 99 % monthly uptime for API.
- **Performance**: Request→supplier list < 2 s at p95.
- **Scale target (year 1)**: 10 000 consumers, 500 suppliers, 1 000 orders/day.
- **Security**: HTTPS only, hashed OTPs, rate-limit auth endpoints,
  Sanctum tokens, no PII in logs.
- **Localisation**: EN + SW strings in Flutter from day one.
- **Offline tolerance (consumer app)**: cached last order + supplier list;
  request creation requires network.
- **Observability**: Laravel Telescope in staging, structured logs in prod.

---

## 5. Data Model (high level)

```
users             (id, name, phone, role, password?, otp_verified_at, …)
suppliers         (id, user_id, business_name, id_number, status,
                   available, rating_avg, rating_count,
                   registration_paid_at, registration_payment_ref)
areas             (id, name, region, polygon?, parent_id?)
supplier_area    (supplier_id, area_id)                 -- pivot
capacities        (id, litres, label)                   -- admin presets: 5000, 10000, …
supplier_capacity (id, supplier_id, capacity_id, price_kes)
consumers         (id, user_id, default_address, default_lat, default_lng)
orders            (id, consumer_id, supplier_id, area_id,
                   capacity_id, price_kes, commission_kes,
                   delivery_address, delivery_lat, delivery_lng,
                   status, accepted_at, delivered_at, paid_at, notes)
reviews           (id, order_id, consumer_id, supplier_id, stars, comment)
payments          (id, payable_type, payable_id, kind, amount_kes,
                   provider, provider_ref, status)      -- polymorphic
                   -- kind ∈ {registration, order_commission}
devices           (id, user_id, fcm_token, platform)
settings          (key, value)                          -- commission_pct, etc.
```

---

## 6. Tech Stack

### Backend
- **Laravel 11** (PHP 8.2+)
- **MySQL 8** (dev: SQLite ok)
- **Sanctum** for API auth
- **Spatie Laravel-Permission** for roles (`consumer`, `supplier`, `admin`)
- **Filament v3** for the admin panel
- **Africa's Talking** SDK (SMS + OTP)
- **M-Pesa Daraja** (STK push) for registration fee & optional order pay
- **Firebase Admin SDK** for FCM push

### Mobile
- **Flutter 3.x** (Dart 3)
- **Riverpod** for state management
- **Dio** + **retrofit** for API client
- **go_router** for routing
- **geolocator** + **geocoding** for GPS
- **firebase_messaging** for push
- **flutter_localizations** + **intl** for EN/SW

### Infra (later)
- API on a VPS (nginx + php-fpm + supervisor for queues).
- Redis for queues + OTP cache.
- Daily DB backup to S3-compatible storage.

---

## 7. API Surface (MVP)

```
POST   /api/auth/request-otp             { phone, role }
POST   /api/auth/verify-otp              { phone, code } → token
POST   /api/auth/logout

GET    /api/me
PATCH  /api/me

# Consumer
GET    /api/areas
POST   /api/orders                       { area_id, capacity_id, address, lat, lng, supplier_id? }
GET    /api/orders                       (mine)
GET    /api/orders/{id}
POST   /api/orders/{id}/confirm-paid
POST   /api/orders/{id}/review           { stars, comment }
GET    /api/suppliers/nearby             ?area_id&capacity_id&lat&lng

# Supplier
POST   /api/supplier/onboarding          (profile + areas + capacities)
POST   /api/supplier/pay-registration    → M-Pesa STK push
GET    /api/supplier/orders              (incoming + mine)
POST   /api/supplier/orders/{id}/accept
POST   /api/supplier/orders/{id}/decline
POST   /api/supplier/orders/{id}/en-route
POST   /api/supplier/orders/{id}/delivered
PATCH  /api/supplier/availability        { available: bool }

# Webhooks
POST   /api/webhooks/mpesa/stk-callback
POST   /api/webhooks/africastalking/sms
```

---

## 8. Milestones

| # | Milestone | Deliverable |
|---|---|---|
| M1 | Scaffolding | Laravel + Flutter projects boot, auth skeleton, shared models |
| M2 | Supplier onboarding | Full supplier signup incl. M-Pesa reg fee + admin approve |
| M3 | Consumer request flow | Request → match → accept → deliver → pay happy path |
| M4 | Ratings + notifications | Reviews, FCM push, SMS fallback |
| M5 | Admin panel + reporting | Filament dashboard with revenue + disputes |
| M6 | Hardening | Localisation, offline cache, load test to 1 000 orders/day |

---

## 9. Open Questions (track + resolve before coding each milestone)

- Which counties / cities for pilot? (affects initial `areas` seed)
- Pricing model: per-tank flat or per-litre? MVP assumes per-capacity flat.
- Commission collection: track-only in MVP, or auto-settle via wallet?
- Do suppliers need multi-vehicle support in MVP? (assumed: no — one profile = one truck)
- KYC: do we need ID upload + verification for suppliers in MVP?
