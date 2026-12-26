# Money-view Flutter

Native Flutter rebuild of the Pocket Money expense tracker. The app keeps its
ledger on the device and does not require an account.

## Features

- Track daily INR or SAR income and expenses, with categories, notes, editing,
  and deletion.
- Review monthly income, expenses, balance, category totals, and a budget.
- View a dashboard, monthly/yearly/custom reports, and category budget limits.
- Create savings goals and track contributions.
- Track recurring bills and their due day.
- Convert SAR to INR, check live rates, save remittance history, and set a manual rate.
- Use SIP, EMI, interest, and savings calculators from the More menu.
- Switch between light and dark themes.
- Export a JSON backup or restore a backup from this app or the previous web app.

The live SAR/INR check uses public exchange-rate services and keeps the last
saved rate if both services are unavailable. Voice input, biometric/PIN lock,
scheduled notifications, and the detailed SIP/loan planner are not part of
this initial Flutter port.

## Run on Android

Install Flutter 3.19 or later, then generate the Android and web runners once:

```sh
flutter create --platforms=android,web --project-name=money_view_flutter .
flutter pub get
flutter run -d chrome
```

Run on Android with `flutter run`, or create release builds with
`flutter build apk --release` and `flutter build web --release`. CI uploads the
Android APK and web preview as workflow artifacts. App data is stored locally
using shared preferences. Use **More → Backup & Restore** to copy a backup
before moving or reinstalling the app.

## Restore from the web app

In the existing Pocket Money app, use **Settings → Share backup**, then copy
the backup text. In this Flutter app, open **Backup and restore**, paste the
backup JSON, and tap **Restore**. Expense and income entries, budget, exchange
rate, goals, recurring bills, and remittance records are imported.
