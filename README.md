# Money-view Flutter

Native Flutter rebuild of the Pocket Money expense tracker. The app keeps its
ledger on the device and does not require an account.

## Features

- Track daily INR or SAR income and expenses, with categories, notes, editing,
  and deletion.
- Review monthly income, expenses, balance, category totals, and a budget.
- Create savings goals and track contributions.
- Track recurring bills and their due day.
- Convert SAR to INR, save remittance history, and set the exchange rate.
- Switch between light and dark themes.
- Export a JSON backup or restore a backup from this app or the previous web app.

Exchange rates are entered manually; the previous web app's live-rate fetch,
voice input, biometric/PIN lock, scheduled notifications, and detailed SIP/loan
planner are not part of this initial Flutter port.

## Run on Android

Install Flutter 3.19 or later, then generate the Android runner once and launch:

```sh
flutter create --platforms=android --project-name=money_view_flutter .
flutter pub get
flutter run
```

Create a release APK with `flutter build apk --release`. Your local app data is
stored using Android's shared preferences. Use **Backup and restore** in the
app bar to copy a backup before moving or reinstalling the app.

## Restore from the web app

In the existing Pocket Money app, use **Settings → Share backup**, then copy
the backup text. In this Flutter app, open **Backup and restore**, paste the
backup JSON, and tap **Restore**. Expense and income entries, budget, exchange
rate, goals, recurring bills, and remittance records are imported.
