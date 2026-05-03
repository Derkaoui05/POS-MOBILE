# 🍽️ Build a Restaurant POS Android App with Flutter

## Project Overview
Build a complete, fully functional **Restaurant Point of Sale (POS) Android application** using Flutter. The app must work **100% offline**, support **French and Arabic (RTL)** languages, and be ready to generate a release APK.

---

## Tech Stack
- **Framework:** Flutter (latest stable)
- **Language:** Dart
- **State Management:** Riverpod
- **Local Database:** Drift (SQLite)
- **PDF & Receipt:** `pdf` + `printing` packages
- **Localization:** `flutter_localizations` + `intl` (FR + AR with RTL support)
- **Thermal Printer:** `esc_pos_utils` + `flutter_bluetooth_serial`
- **Icons:** `lucide_icons` or Material Icons

---

## App Structure

```
lib/
├── main.dart
├── app.dart                  # MaterialApp, theme, localization
├── core/
│   ├── theme/                # Light theme, colors, typography
│   ├── localization/         # FR + AR strings
│   └── database/             # Drift DB setup
├── features/
│   ├── tables/               # Table management
│   ├── menu/                 # Menu & categories
│   ├── orders/               # Order management
│   └── bill/                 # Bill / receipt
└── shared/
    └── widgets/              # Reusable UI components
```

---

## Features to Build

### 1. 🪑 Table Management (`/tables`)
- Grid view of restaurant tables (e.g., 12 tables)
- Each table shows: number, status (libre / occupée / en attente)
- Color coded: green = libre, red = occupée, orange = en attente
- Tap a table → go to its active order screen

### 2. 🍔 Menu & Categories (`/menu`)
- Categories bar (horizontal scroll): Entrées, Plats, Boissons, Desserts
- Product cards with: name, price (MAD), image placeholder
- Admin screen to add/edit/delete products and categories
- All stored locally in SQLite

### 3. 📋 Order Management (`/orders`)
- Linked to a specific table
- Add/remove items from order
- Quantity selector per item
- Live total calculation
- Order status: en cours / prêt / servi
- Send order to kitchen (print or display)

### 3.1 🧩 Item Customization (Modifiers)
- When adding an item to an order, a **bottom sheet modal** opens with customization options
- Two types of modifiers:
  - **Exclusions** (remove ingredients): "Sans oignon", "Sans sauce", "Sans tomate", "Sans fromage"
  - **Extras** (add ingredients, optionally with extra price): "Extra fromage (+5 MAD)", "Extra sauce (+3 MAD)"
- Each modifier can be: selected (checked) or not
- Special notes field: free text input for custom requests (e.g. "bien cuit", "pas trop épicé")
- Modifiers are saved per order item
- On the order summary, each item shows its modifiers below in small text
- On the printed receipt, modifiers appear under each item:
  ```
  1x Sandwich Poulet         35.00 MAD
     ✗ Sans oignon
     ✗ Sans sauce
     + Extra fromage          5.00 MAD
  ```

### 4. 🧾 Bill & Receipt (`/bill`)
- Itemized bill with quantities and prices
- Subtotal, TVA (10% or 20%), Total TTC
- Payment methods: Espèces / Carte / Virement
- Generate PDF receipt
- Print via Bluetooth thermal printer (ESC/POS)
- Reset table after payment

---

## UI/UX Requirements
- **Dark theme** with a warm restaurant feel (dark background, amber/orange accents)
- Bottom navigation bar: Tables | Menu | Commandes | Caisse
- Responsive for **tablets and phones**
- RTL layout when Arabic is selected, LTR for French
- Language toggle button in the app bar (FR 🇫🇷 / AR 🇲🇦)
- Smooth animations on navigation

---

## Localization Strings (must include)
| Key | French | Arabic |
|-----|--------|--------|
| tables | Tables | الطاولات |
| menu | Menu | القائمة |
| orders | Commandes | الطلبات |
| bill | Caisse | الفاتورة |
| free | Libre | حرة |
| occupied | Occupée | مشغولة |
| total | Total | المجموع |
| pay | Payer | دفع |
| add | Ajouter | إضافة |
| print | Imprimer | طباعة |

---

## Database Schema (Drift)

```dart
// Tables
class RestaurantTables: id, number, status, createdAt

// Categories
class Categories: id, name_fr, name_ar, icon

// Products
class Products: id, name_fr, name_ar, price, categoryId, isAvailable

// Orders
class Orders: id, tableId, status, createdAt, totalAmount

// Modifiers (per product)
class Modifiers: id, productId, name_fr, name_ar, type (exclusion | extra), extraPrice

// OrderItems
class OrderItems: id, orderId, productId, quantity, unitPrice, specialNote

// OrderItemModifiers (selected modifiers per order item)
class OrderItemModifiers: id, orderItemId, modifierId
```

---

## Additional Requirements
- App must run **fully offline** with no internet dependency
- `flutter build apk --release` must work without errors
- Include a `README.md` with setup instructions
- Add sample seed data (4 categories, 12 products, 12 tables, modifiers for each product)
- Handle edge cases: empty orders, table already occupied, zero items

---

## Deliverables
1. Complete Flutter project with all features implemented
2. Working navigation between all screens
3. Drift database with migrations
4. FR + AR localization files
5. PDF receipt generation working
6. `README.md` with: setup, build APK command, folder structure