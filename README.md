# Restaurant POS (Flutter)

Offline-first Restaurant POS Android app with FR/AR localization, RTL support, Drift (SQLite), Riverpod state, and PDF receipt generation.

## Features implemented

- Bottom navigation: `Tables | Menu | Commandes | Caisse`
- Table management with status colors: `free`, `occupied`, `pending`
- Local SQLite schema through Drift with seed data:
  - 12 tables
  - 4 categories
  - 12 products
  - product modifiers (exclusions + extras)
- Menu with category filter and add-to-order flow
- Modifier bottom sheet with note field
- Order tracking per table with live totals and status updates
- Billing view with subtotal/TVA/total and payment/reset flow
- PDF receipt generation using `pdf` + `printing`
- FR/AR toggle in app bar with RTL rendering for Arabic

## Folder structure

```text
lib/
├── main.dart
├── app.dart
└── core/
    ├── database/
    │   ├── app_database.dart
    │   └── app_database.g.dart
    ├── localization/
    │   └── app_localizations.dart
    └── theme/
        └── app_theme.dart
```

## Setup

1. Install Flutter stable and Android SDK.
2. From project root:

```bash
flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs
flutter run
```

## Build release APK

```bash
flutter build apk --release
```

## Notes

- App is offline and does not require internet at runtime.
- Bluetooth thermal printing is planned next. The current build focuses on stable APK generation plus PDF receipts.
