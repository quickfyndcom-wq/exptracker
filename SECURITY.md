# Security

## Implemented

- App PIN (hashed with salt in Flutter Secure Storage)
- Optional biometric unlock (Face ID / fingerprint)
- Auto-lock on app background
- Balance privacy toggle (masks amounts in UI)
- Notification amount redaction by default
- No bank passwords, OTPs, full PAN, or CVV collected
- Offline-first local database
- Audit log for sensitive ledger operations
- Optional AI insights disabled by default (no external financial data without consent)

## Backups

Local JSON backups include a checksum entry in `backup_metadata`. Treat backup files as sensitive.

## Cloud sync

Supabase is optional. The app runs fully without it. If enabled:

- Use user-scoped auth
- Enforce row-level security
- Encrypt payloads before upload when possible

See `supabase/config.example.json`.

## Logging

Do not log balances, PINs, or personally identifying financial detail in debug output.
