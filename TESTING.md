# Testing

## Commands

```bash
flutter test
flutter test test/unit
flutter analyze
```

## Covered areas

Unit tests under `test/unit/` cover:

- Money arithmetic and FX conversion
- EMI / amortization (reducing, flat, zero-interest)
- Month-end / leap-year due dates
- Income & expense posting
- Transfers (non-expense)
- Duplicate operation prevention
- Insufficient balance
- Loan disbursement and EMI payment
- Recurring occurrence idempotency
- Remittance FX snapshot + fee
- Budget utilization
- Savings contributions (transfer, not double expense)
- Net worth / liquid balance

## Manual checklist

1. Complete onboarding with AED/INR defaults
2. Add expense with receipt attachment
3. Confirm salary only after receive
4. Pay loan EMI and verify balances
5. Record family remittance with manual rate
6. Export PDF/CSV report
7. Lock with PIN and unlock with biometric
8. Backup and restore JSON
