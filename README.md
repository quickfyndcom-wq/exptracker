# exptracker (FinTrack)

FinTrack personal finance — Flutter mobile app + Next.js SaaS (landing, billing, admin).

## Default web page

The SaaS home route (`/`) is the **marketing landing page**.

- Landing: `/` or `/landing`
- Client dashboard: `/app`
- Checkout: `/checkout`
- Admin: `/login` → `/admin`

## SaaS (web)

```bash
cd saas
npm install
cp .env.example .env   # fill DATABASE_URL, AUTH_SECRET, Razorpay keys
npm run db:setup
npm run dev
```

Open [http://localhost:3000](http://localhost:3000) for the landing page.

## Flutter app

```bash
flutter pub get
dart run build_runner build
flutter run
```

## Docs

- [ARCHITECTURE.md](ARCHITECTURE.md)
- [saas/README.md](saas/README.md)
- [FEATURES.md](FEATURES.md)
