# WaterPlug

Two-sided water-delivery marketplace. See [REQUIREMENTS.md](REQUIREMENTS.md) for
the full product spec.

## Layout

```
water_app/
├── REQUIREMENTS.md        ← product spec (start here)
├── backend/               ← Laravel 11 API
└── mobile/                ← Flutter app (consumer + supplier in one build)
```

## Backend — Laravel

```bash
cd backend
php artisan migrate:fresh --seed
php artisan serve                  # http://127.0.0.1:8000
```

Uses SQLite by default (`database/database.sqlite`). API routes live under
`/api/*`; see [backend/routes/api.php](backend/routes/api.php). Sanctum
tokens are issued on OTP verify. In `local` env the OTP code is returned in
the response as `debug_code` so you can test without a real SMS provider.

Example end-to-end (consumer):

```bash
curl -X POST localhost:8000/api/auth/request-otp \
  -H 'Content-Type: application/json' \
  -d '{"phone":"+254700111222","role":"consumer"}'

curl -X POST localhost:8000/api/auth/verify-otp \
  -H 'Content-Type: application/json' \
  -d '{"phone":"+254700111222","code":"<debug_code>","name":"Alice"}'
```

## Mobile — Flutter

```bash
cd mobile
flutter pub get
# Android emulator talks to host via 10.0.2.2:
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
# iOS simulator / physical device on the same wifi:
# flutter run --dart-define=API_BASE_URL=http://<your-lan-ip>:8000/api
```

Role is picked at sign-in; the router sends the user to `/consumer` or
`/supplier` after OTP verify.

## Roadmap

See the milestones table in [REQUIREMENTS.md § 8](REQUIREMENTS.md). The
current state is **M1 complete** (scaffolding + core API + role-based shell
screens).
