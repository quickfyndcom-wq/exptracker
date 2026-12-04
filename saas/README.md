# FinTrack SaaS (Next.js)

Backend API + super-admin dashboard for selling FinTrack access to client organizations.

## What this is

- **Super-admin dashboard** — manage clients, plans, subscriptions, and license keys
- **Admin APIs** — authenticated CRUD for organizations / plans / licenses
- **App API** — mobile app validates a license key before granting access

## Quick start

```bash
cd saas
npm install
npm run db:setup
npm run dev
```

Open [http://localhost:3000](http://localhost:3000)

**Admin login** — `/login` (created by seed; change password in production)

- Default seed: `admin@fintrack.app` / set via `SEED_ADMIN_PASSWORD` (fallback `admin123`)

**Client access** — start a real trial on `/landing`, or create an org in Admin → Clients. No demo accounts.

## App license check

Mobile clients call:

```http
POST /api/app/validate-license
Content-Type: application/json

{
  "licenseKey": "FT-XXXXXXXX-XXXXXXXX",
  "deviceId": "optional-device-id",
  "deviceLabel": "Owner phone"
}
```

Returns plan features and org status when the key is valid and the subscription is active.

## Admin routes

| Path | Purpose |
| --- | --- |
| `/login` | Super-admin sign in |
| `/admin` | Overview / MRR |
| `/admin/clients` | Create & list subscribed clients |
| `/admin/clients/[id]` | Invite dashboard users, licenses, status |
| `/admin/plans` | Subscription packages |
| `/admin/licenses` | Issue & list app license keys |

## Client dashboard

Each subscribed org gets a **separate** expense dashboard:

| Path | Purpose |
| --- | --- |
| `/app/login` | Client user sign in |
| `/app` | Org overview (net worth, income, expenses) |
| `/app/wallets` | Banks / cash wallets |
| `/app/transactions` | Expense & income tracking |
| `/app/billing` | Razorpay checkout (monthly / yearly / 2-year) |

## Razorpay payments

Plan upgrades use [Razorpay Standard Checkout](https://razorpay.com/docs/payments/payment-gateway/web-integration/standard/integration-steps/) with server-created Orders.

1. Add Live or Test keys from [Account & Settings → API Keys](https://razorpay.com/docs/payments/dashboard/account-settings/api-keys/)
2. Set `NEXT_PUBLIC_RAZORPAY_KEY_ID` / `RAZORPAY_KEY_ID` and `RAZORPAY_KEY_SECRET` in `.env` / `.env.local`
3. (Optional) Add a webhook to `/api/billing/webhook` for `payment.captured` and set `RAZORPAY_WEBHOOK_SECRET`
4. Open `/app/billing` while signed in as a client and click **Pay with Razorpay**

India test accounts often require **INR**. If checkout rejects AED, set:

```
RAZORPAY_CURRENCY=INR
RAZORPAY_AED_TO_INR=22.5
```

Swap to **Live** keys before production — Test keys never capture real money.

## Environment

Uses **Supabase Postgres** via Prisma. Copy `.env.example` → `.env` and fill:

```
DATABASE_URL="postgresql://postgres.[REF]:[PASSWORD]@aws-1-[REGION].pooler.supabase.com:6543/postgres?pgbouncer=true"
DIRECT_URL="postgresql://postgres.[REF]:[PASSWORD]@aws-1-[REGION].pooler.supabase.com:5432/postgres"
NEXT_PUBLIC_SUPABASE_URL=https://[REF].supabase.co
NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
AUTH_SECRET="long-random-secret"
```

Percent-encode special characters in the DB password (e.g. `@` → `%40`).

## Flow for your clients

1. Create a **plan** (Trial / Starter / Business / custom)
2. Add a **client organization** as **Trial version** (7–60 days) or paid
3. **Invite a dashboard user** and/or **issue a license key**
4. Client opens `/app/login` or uses the mobile license key
5. Suspend the org anytime from the dashboard to revoke access

## Firebase (web)

Configured via `NEXT_PUBLIC_FIREBASE_*` env vars. Analytics boots automatically in the browser.
