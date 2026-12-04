# FinTrack Architecture

## Style

Clean Architecture with a **feature-first** layout under `lib/features/*`.

Each feature typically contains:

- `data/` — repositories and Drift access
- `domain/` — reserved for entities/use-cases as features grow
- `presentation/` — Riverpod providers, screens, widgets

Cross-cutting concerns live in `lib/core/` (database, ledger, theme, security, services).

## Layering

```
UI (presentation) → Repositories → LedgerService / Drift → SQLite
```

Financial mutations go through `LedgerService` so multi-entry updates are atomic and auditable.

## Accounting rules (summary)

| Event | Effect |
| --- | --- |
| Income | Increase asset |
| Expense | Decrease asset (or increase credit-card liability) |
| Transfer | Asset ↔ asset (not an expense) |
| Loan disbursement | Asset ↑ + liability ↑ |
| Loan payment | Asset ↓; liability ↓ by principal; interest is expense |
| Card purchase | Liability ↑ + expense |
| Card repayment | Asset ↓ + liability ↓ (not a duplicate expense) |
| Remittance / family support | Expense (+ fee) |
| Savings contribution | Transfer into linked savings account |

Pending/expected salary does **not** change balances until confirmed.

## Money

Amounts are stored as **integer minor units** (`Money`). Ledger math never uses `double`.

## Navigation

`GoRouter` + `StatefulShellRoute` bottom tabs: Home, Transactions, Accounts, Planner, More.

## State

Riverpod providers in `lib/app/providers.dart` and feature screens.
