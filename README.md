# Money-view Flutter

Native Flutter rebuild of the Pocket Money expense tracker. The app keeps its
ledger on the device and does not require an account.

## Features

- Track daily INR or SAR income and expenses, with categories, notes, editing,
  and deletion.
- Review monthly income, expenses, balance, category totals, and a budget.
- View a dashboard, monthly/yearly/custom reports, and category budget limits.
- Create savings goals and track contributions.
- Track debts you owe and money owed to you, including due dates, settlement status, and notes.
- Track recurring bills and their due day.
- Convert SAR to INR, check live rates, save remittance history, and set a manual rate.
- Open Settings from Home to manage backups, bill due dates, font size, and UI
  themes.
- Find calculators and Currency Exchange in More.
- Choose an accent color and adjust text size for readability.
- Export a JSON backup or restore a backup from this app or the previous web app.

The app-lock feature supports a 4–8 digit PIN (stored as a PBKDF2-SHA256 verifier with a random salt) and optional device biometrics. The PIN verifier and biometric preference use Android secure storage. This first security stage does not yet encrypt the finance ledger stored in SharedPreferences; do not treat it as full at-rest data encryption.

The live SAR/INR check uses public exchange-rate services and keeps the last
saved rate if both services are unavailable. Bill reminders show recurring
due dates in the app; push notifications, voice input, and the detailed SIP/loan planner are not part of this initial Flutter port.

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
using shared preferences. Use **Home → Settings → Backup & Restore** to copy a
backup before moving or reinstalling the app.

## Restore from the web app

In the existing Pocket Money app, use **Settings → Share backup**, then copy
the backup text. In this Flutter app, open **Backup and restore**, paste the
backup JSON, and tap **Restore**. Expense and income entries, budget, exchange
rate, goals, recurring bills, and remittance records are imported.


## Automatic Android updates

The Android app checks the latest public GitHub Release when it starts or returns
to the foreground. It also schedules a network-connected background check about
every 12 hours (Android may defer background work to save battery). When a newer
release with an APK is found, the app posts a notification and shows the update
inside **More → Settings → App updates**. The user can download the APK there;
Android's package installer asks for final installation confirmation. Android
may also ask the user to allow this app to install unknown apps.

To publish an update, increment the `version` in `pubspec.yaml` (for example,
`1.0.2+3`) and push a matching version tag (for example, `v1.0.2`). The
`Publish Android Release` workflow builds and attaches the APK to the GitHub
Release page. The repository must have these Actions secrets configured for
stable signing: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
`ANDROID_KEY_ALIAS`, and `ANDROID_KEY_PASSWORD`. Keep the same signing
keystore for every future release; changing it prevents in-place app updates.
