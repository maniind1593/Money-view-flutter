# Pocket Tracker

Native Flutter rebuild of the Pocket Money expense tracker. Finance records are
stored locally on the device; no account is required.

## Features

- Track daily INR or SAR income and expenses, with categories, notes, editing,
  and deletion.
- Review monthly income, expenses, balance, category totals, and a budget.
- View dashboard, monthly/yearly/custom reports, and category budget limits.
- Create savings goals and track contributions.
- Track debts you owe and money owed to you, including due dates, settlement
  status, and notes.
- Schedule recurring bill reminders with a selected first due date and time.
  The app refreshes the next 12 monthly local notifications when bills change.
- Convert SAR to INR, check live rates, save remittance history, and set a
  manual rate.
- View indicative 24K and 22K gold prices per gram for Saudi Arabia (SAR) and
  India (INR). These are estimates, not jeweller quotes.
- Use JSON, CSV, or TXT backup files, or copy/paste a JSON backup. Restore
  replaces the current data after confirmation.
- Adjust text size, accent theme, and light/dark appearance.
- Protect app access with a 4–8 digit PIN and optional device biometrics.
- Check for Android releases and download an update from Settings.

## Data security

The PIN is stored as a PBKDF2-SHA256 verifier with a random salt. The PIN
verifier and biometric preference use Android secure storage. **The finance
ledger itself is still stored in SharedPreferences and is not encrypted at
rest.** The app lock limits access through the app UI; it does not provide
database encryption or protect exported backup files. Treat backups as
sensitive financial documents and store them securely.

## Backup and restore

Open **More → Settings → Backup & Restore**. Export JSON, CSV, or TXT, or copy
the JSON backup to the clipboard. Restore supports this app's backup formats
and the previous web app's JSON backup. Restore replaces current app data, so
keep a separate copy before restoring.

CSV backups contain record-type rows with each record represented as JSON in
the payload column. TXT backups are human-readable, indented JSON text.

## Android build and release

Install Flutter 3.19 or later, then run:

```sh
flutter pub get
flutter test
flutter build apk --release
```

The repository's GitHub Actions workflows build and verify Android releases.
Stable in-place updates require the same signing keystore for every release.
The repository uses these Actions secrets:

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

Never share these secret values. Back up the signing keystore securely; losing
it prevents future APKs from updating an existing installation.
