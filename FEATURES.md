# FinTrack — Features, Details & Flows

**App:** FinTrack · Personal finance, clearly tracked  
**Version:** 1.0.0  
**Platforms:** Android (`com.expresstracker.com`) · iOS (`com.fintrack.fintrack`)  
**Model:** Offline-first ledger on device, with optional SaaS license + cloud pull sync

---

## 1. What FinTrack is

FinTrack is a multi-wallet personal finance app built for people who split money across banks, cash, cards, remittances, and debt. Amounts are stored as integer minor units. All money-moving actions go through a balanced ledger (double-entry style) so net worth and cash flow stay consistent.

Defaults assume a Gulf ↔ India lifestyle:

- Primary currency: **AED**
- Secondary currency: **INR**
- Timezone: **Asia/Dubai**
- Family remittance and salary-day workflows are first-class

Manual tracking only — no bank login, OTP, full PAN, or CVV collection.

---

## 2. Navigation overview

### Bottom shell (phone)

| Tab | Route | Role |
| --- | --- | --- |
| Home | `/home` | Balances, cash flow, shortcuts |
| Search | `/expenses` | Transaction list / search |
| Wallets | `/accounts` | Banks, cash, cards |
| Profile | `/more` | Modules, settings, cloud |

Center **Add** button opens **Add transaction** (`/transactions/add`) — not a tab.

On wide screens (≥900px), a navigation rail replaces the floating pill.

### How to reach major modules

From **Profile** (or Home shortcuts): Income, Budgets, Savings, Debt hub, Reports, Planner, Salary, Loans, Credit cards, Borrowed/lent, Remittances, Bills, Calendar, Backup, Cloud, Settings, Security.

---

## 3. Feature catalog

### 3.1 Onboarding & security

| Feature | Details |
| --- | --- |
| Splash | Routes to onboarding, lock, or home |
| Onboarding (5 steps) | Profile → currencies & salary → starting balances → monthly targets → PIN / biometrics |
| App lock | 4-digit PIN; optional Face ID / fingerprint |
| Auto-lock | Default 5 minutes |
| Hide balances | Global toggle; amounts show as `••••••` across Home, Wallets, Search, Profile, etc. |

### 3.2 Home (dashboard)

- Total balance / net worth style overview
- Cash-flow and category spend glimpses
- Quick links: Income, Wallets, Expenses, Budgets, Savings, Debt, Reports, More
- Empty-state prompts to add first wallet or expense
- Privacy hide-balances control

### 3.3 Transactions

- Searchable expense / income list
- Add expense or income: wallet, category, amount, date/time, merchant, notes, tags, payment method, mandatory flag, optional receipt photo
- Delete transaction
- Inline “add wallet” if none exist when paying

### 3.4 Wallets (accounts)

Account types: savings, current, salary, fixed deposit, cash, digital wallet, credit card, investment, other.

- Per-wallet **country** and **currency**
- Nickname, last four, opening balance, color
- Include / exclude from net worth
- **Transfer** between wallets (same- or cross-currency + fee)
- Archive wallet
- Wallets tab can show a due-payment badge for upcoming / overdue recurring bills

### 3.5 Income & salary

- Standing income sources (salary, business, freelance, …)
- Salary schedules: employer, net amount, salary day, receiving account
- Confirm “received” to post income (expected salary alone does not change balances)

### 3.6 Budgets

- Period budgets with spent / remaining / daily allowance
- Visual alerts around **75% · 90% · 100%** utilization
- Categories can be marked mandatory (essentials) vs discretionary

### 3.7 Savings goals

- Goals tracked separately from bank balances (avoids double-counting)
- Contribute from a wallet (ledger transfer into linked savings)
- Progress and by-account breakdown

### 3.8 Debt hub

Unified view of liabilities:

| Module | What it does |
| --- | --- |
| Loans | EMI loans, installment schedule, pay EMI (principal / interest split) |
| Credit cards | Outstanding, limit, utilization; repay from a funding wallet |
| Borrowed & lent | Informal personal debts and repayments |
| Debt planner | Avalanche vs snowball payoff plans; target EMI calculator |

Credit-card **wallets** are created under Accounts (type = credit card); Credit Cards module manages repayment UX.

### 3.9 Remittances

- Recipients (default receive currency **INR**)
- Record transfer: send amount, receive amount, FX rate, fee, sending account
- Framed for family support / UAE → India style flows

### 3.10 Bills & recurring

- Recurring payment rules
- Generated occurrences
- Confirm / pay when due
- Feeds calendar and wallets due badge

### 3.11 Planner

Monthly cash allocation:

- Expected income
- Fixed commitments
- Variable budget
- Savings allocation
- Unallocated remainder / daily allowance
- Edit allocations; over-allocation warning

### 3.12 Calendar

Day picker with dues for that date: bills, expected salary, loan EMIs.

### 3.13 Reports & export

- Income, expenses, net, cash flow
- ~6-month cash-flow bars; wealth mix and category charts
- Export month as **PDF · Excel · CSV**

### 3.14 Backup

- Create local JSON backup and share
- Restore from `.json` (restart recommended after restore)
- Optional Supabase sync is described in UI but not required / not configured by default

### 3.15 Cloud (SaaS)

| Step | Action |
| --- | --- |
| 1 | Enter & validate **license key** |
| 2 | **Client login** (email / password) → JWT stored securely |
| 3 | **Pull sync** wallets + new transactions into local DB |
| 4 | Disconnect clears session |

Sync is **pull-only** today (cloud → device). Local loans, budgets, remits, etc. remain on-device.

Firebase Analytics (Android) logs app open, login, and sync events when Firebase initializes.

### 3.16 Settings

- Theme: system / light / dark
- Hide balances
- Entry to Cloud, Security (PIN / biometrics)
- AI insights noted as disabled by default (needs explicit consent if enabled later)

---

## 4. Core user flows

### 4.1 First launch

```
Splash
  → Onboarding incomplete? → 5-step onboarding → Home
  → PIN set & locked? → Lock (PIN / biometrics) → Home
  → else → Home
```

**Onboarding steps**

1. About you (name / profile)
2. Currencies & salary (AED / INR defaults)
3. Starting balances (seed cash / bank)
4. Monthly targets (family support, savings)
5. Protect data (optional PIN + biometrics)

### 4.2 Add an expense

```
Home Add / Shell + / Search
  → Add transaction
  → Toggle Expense
  → Choose pay-from wallet (or create wallet)
  → Category (+ optional mandatory)
  → Amount, date, merchant, notes, receipt
  → Save → Ledger posts expense (reduces asset / may increase card liability)
```

### 4.3 Add income / confirm salary

```
Income or Salary
  → Create income source or salary schedule
  → On payday: Confirm received
  → Ledger posts income to receiving account
```

### 4.4 Multi-wallet transfer

```
Wallets → Transfer
  → From / To wallets
  → Amount (destination amount + rate if currencies differ)
  → Optional fee
  → Save → Balanced transfer entries
```

### 4.5 Pay a loan EMI

```
Debt hub → Loans → Loan
  → Unpaid installment
  → Pay from wallet
  → Ledger splits principal (↓ liability) and interest (expense)
```

### 4.6 Remit to family

```
Remittances → Add recipient
  → Record transfer (send currency, receive INR, rate, fee)
  → Debits sending wallet; records remittance expense (+ fee)
```

### 4.7 Budget check

```
Budgets → Create / open budget
  → Spent vs limit from posted expenses
  → Alerts as utilization crosses 75 / 90 / 100%
```

### 4.8 Cloud connect & sync

```
Profile / Settings → Cloud
  → Validate license (device id bound)
  → Sign in with client credentials
  → Pull wallets & transactions
  → Local Drift updated (skip existing transaction ids)
```

### 4.9 Backup / restore

```
Backup → Create backup → share JSON
Backup → Restore from file → restart app
```

### 4.10 Lock / unlock

```
App background / auto-lock timer
  → Lock screen
  → Biometrics (if enabled) or 4-digit PIN
  → Home
```

---

## 5. Money & ledger rules (summary)

| Event | Effect |
| --- | --- |
| Income | Asset ↑ |
| Expense | Asset ↓ (or credit-card liability ↑) |
| Transfer | Asset ↔ asset (optional fee) |
| Loan disbursement | Asset ↑ + liability ↑ |
| Loan payment | Liability ↓ (principal) + expense (interest) |
| Credit card repayment | Liability ↓ funded from wallet |
| Remittance | Expense (+ fee) from sending wallet |
| Savings contribution | Transfer into savings-linked tracking |
| Expected salary (not confirmed) | No balance change |

All mutations go through `LedgerService` with operation IDs for safe / auditable posts.

---

## 6. Data domains (local)

SQLite via Drift (`fintrack.db`), schema v3. Main domains:

| Domain | Examples |
| --- | --- |
| Profile | User profile, app settings |
| Wallets | Accounts, balance adjustments |
| Categories | Expense / income, mandatory flag |
| Income | Sources, salary schedules, income records |
| Ledger | Transactions, ledger lines, attachments, templates |
| Loans | Loans, installments, payments |
| Cards | Credit cards, statements |
| Personal debt | Debts, repayments |
| Debt plans | Avalanche / snowball JSON |
| Remittances | Recipients, transfers |
| Recurring | Rules, occurrences |
| Planning | Budgets, savings goals/contributions, planner allocations |
| Ops | FX rates, notifications, audit logs, backup metadata |

Seeded FX includes offline AED ↔ INR (~22.70) and other common pairs as configured.

---

## 7. SaaS companion (web)

Separate Next.js app under `saas/`:

| Surface | Audience | Capabilities |
| --- | --- | --- |
| `/admin` | Super-admin | Orgs, plans (incl. trial), licenses, invites, suspend |
| `/app` | Client org users | **Finance parity with mobile:** overview, wallets, history, income, salary, budgets, savings, planner, debt hub, loans, credit cards, borrowed/lent, remittances, bills, calendar, reports |
| `/api/app/*` | Mobile | License validate, login, me, summary, wallets, txns, categories, plus income/budgets/savings/loans/cards/debts/remits/bills/debt-summary |

**Split of responsibility**

| Capability | Mobile | Client web | Admin |
| --- | --- | --- | --- |
| Finance modules (wallets, txns, income, budgets, savings, planner, debt, remits, bills, calendar, reports) | Yes | Yes | No |
| PIN / biometrics / local JSON backup | Yes | No | No |
| Full double-entry ledger engine | Yes | Simplified balance updates | No |
| License activation | Yes | — | Issues keys |
| Org cloud data | Pull into device | Create / manage | Org ops |
| Plans / subscriptions | — | Consumes | Owns |

---

## 8. Tech snapshot

| Layer | Choice |
| --- | --- |
| UI | Flutter, Riverpod, GoRouter, custom Fin widgets, FL Chart |
| Storage | Drift / SQLite; secure storage for PIN / cloud token / license |
| Auth local | PIN + `local_auth` |
| Network | `http` → SaaS APIs; cleartext allowed for LAN dev |
| Analytics | Firebase Core + Analytics (Android `google-services.json`) |
| Export | PDF, Excel, CSV, share sheet |
| Architecture | Feature folders + core services; ledger as single mutation path |

API base URL: dart-define `FINTRACK_API_BASE` (defaults to local SaaS host for development).

---

## 9. Module → route cheat sheet

| Module | Route |
| --- | --- |
| Splash / Onboarding / Lock | `/` · `/onboarding` · `/lock` |
| Home / Search / Wallets / Profile | `/home` · `/expenses` · `/accounts` · `/more` |
| Add transaction / Transfer | `/transactions/add` · `/accounts/transfer` |
| Income / Salary | `/income` · `/salary` |
| Budgets / Savings / Planner | `/budgets` · `/savings` · `/planner` |
| Debt hub / Planner / Loans / Cards / Debts | `/debt-hub` · `/debt-hub/planner` · `/loans` · `/credit-cards` · `/debts` |
| Remittances / Bills / Calendar / Reports | `/remittances` · `/bills` · `/calendar` · `/reports` |
| Settings / Security / Backup / Cloud | `/settings` · `/settings/security` · `/backup` · `/cloud` |

---

## 10. Related docs

- `README.md` — setup & overview  
- `ARCHITECTURE.md` — technical architecture  
- `SECURITY.md` — security notes  
- `TESTING.md` — test guidance  
- `DEVELOPMENT_PLAN.md` — roadmap / plan  
- `saas/README.md` — SaaS backend & dashboards  
