import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'core/database/app_database.dart';
import 'core/localization/app_localizations.dart';
import 'core/theme/app_theme.dart';

final appDbProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final localeProvider = StateProvider<Locale>((ref) => const Locale('fr'));
final currentTabProvider = StateProvider<int>((ref) => 0);
final selectedTableProvider = StateProvider<int?>((ref) => null);
final selectedCategoryProvider = StateProvider<int?>((ref) => null);
final paymentMethodProvider = StateProvider<String>((ref) => 'cash');
final tvaRateProvider = StateProvider<double>((ref) => 0.1);
final startupProvider = FutureProvider<void>((ref) async {
  await ref.read(appDbProvider).seedIfNeeded();
});

class OrderLineData {
  OrderLineData({
    required this.item,
    required this.product,
    required this.modifiers,
  });

  final OrderItem item;
  final Product? product;
  final List<Modifier> modifiers;

  double get extrasTotal => modifiers.fold<double>(0, (sum, m) => sum + m.extraPrice);
  double get lineTotal => ((item.unitPrice + extrasTotal) * item.quantity);
}

Future<List<OrderLineData>> loadOrderLines(AppDatabase db, int orderId) async {
  final items = await (db.select(db.orderItems)..where((i) => i.orderId.equals(orderId))).get();
  if (items.isEmpty) return [];

  final productIds = items.map((e) => e.productId).toSet().toList();
  final products = await (db.select(db.products)..where((p) => p.id.isIn(productIds))).get();
  final productById = {for (final p in products) p.id: p};

  final itemIds = items.map((e) => e.id).toList();
  final itemModifiers = await (db.select(db.orderItemModifiers)..where((m) => m.orderItemId.isIn(itemIds))).get();
  final modifierIds = itemModifiers.map((e) => e.modifierId).toSet().toList();
  final modifiers = modifierIds.isEmpty
      ? <Modifier>[]
      : await (db.select(db.modifiers)..where((m) => m.id.isIn(modifierIds))).get();
  final modifierById = {for (final m in modifiers) m.id: m};

  final modifiersByItemId = <int, List<Modifier>>{};
  for (final link in itemModifiers) {
    final modifier = modifierById[link.modifierId];
    if (modifier == null) continue;
    modifiersByItemId.putIfAbsent(link.orderItemId, () => []).add(modifier);
  }

  return items
      .map(
        (item) => OrderLineData(
          item: item,
          product: productById[item.productId],
          modifiers: modifiersByItemId[item.id] ?? const [],
        ),
      )
      .toList();
}

class PosApp extends ConsumerStatefulWidget {
  const PosApp({super.key});

  @override
  ConsumerState<PosApp> createState() => _PosAppState();
}

class _PosAppState extends ConsumerState<PosApp> {
  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final startup = ref.watch(startupProvider);
    return MaterialApp(
      title: 'Restaurant POS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: startup.when(
        data: (_) => const RootScaffold(),
        loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (error, stack) => Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Database init error: $error'),
            ),
          ),
        ),
      ),
    );
  }
}

class RootScaffold extends ConsumerWidget {
  const RootScaffold({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tab = ref.watch(currentTabProvider);
    final locale = ref.watch(localeProvider);
    final pages = const [
      TablesScreen(),
      MenuScreen(),
      OrdersScreen(),
      BillScreen(),
    ];

    return Scaffold(
        appBar: AppBar(
          title: Text('Restaurant POS'),
          actions: [
            TextButton.icon(
              onPressed: () {
                ref.read(localeProvider.notifier).state =
                    locale.languageCode == 'fr' ? const Locale('ar') : const Locale('fr');
              },
              icon: const Icon(Icons.language, color: Colors.white),
              label: Text(
                locale.languageCode == 'fr' ? 'FR 🇫🇷' : 'AR 🇲🇦',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
        body: AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: pages[tab]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (value) => ref.read(currentTabProvider.notifier).state = value,
          destinations: [
            NavigationDestination(icon: const Icon(Icons.table_restaurant), label: l10n.t('tables')),
            NavigationDestination(icon: const Icon(Icons.restaurant_menu), label: l10n.t('menu')),
            NavigationDestination(icon: const Icon(Icons.receipt_long), label: l10n.t('orders')),
            NavigationDestination(icon: const Icon(Icons.point_of_sale), label: l10n.t('bill')),
          ],
        ),
    );
  }
}

class TablesScreen extends ConsumerWidget {
  const TablesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(appDbProvider);
    final l10n = AppLocalizations.of(context);
    return StreamBuilder<List<RestaurantTable>>(
      stream: db.select(db.restaurantTables).watch(),
      builder: (context, snapshot) {
        final tables = snapshot.data ?? [];
        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            childAspectRatio: 1.3,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: tables.length,
          itemBuilder: (context, index) {
            final table = tables[index];
            final color = switch (table.status) {
              'occupied' => Colors.redAccent,
              'pending' => Colors.orangeAccent,
              _ => Colors.green,
            };
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                if (table.status == 'occupied') {
                  final active = await (db.select(db.orders)
                        ..where((o) => o.tableId.equals(table.id))
                        ..where((o) => o.status.isIn(['in_progress', 'ready'])))
                      .getSingleOrNull();
                  if (active == null && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.t('tableOccupiedNoOrder'))),
                    );
                    return;
                  }
                }
                ref.read(selectedTableProvider.notifier).state = table.id;
                ref.read(currentTabProvider.notifier).state = 2;
              },
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('${l10n.t('table')} ${table.number}', style: const TextStyle(fontSize: 20)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
                        child: Text(
                          table.status == 'occupied'
                              ? l10n.t('occupied')
                              : table.status == 'pending'
                                  ? l10n.t('pending')
                                  : l10n.t('free'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class MenuScreen extends ConsumerWidget {
  const MenuScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(appDbProvider);
    final locale = ref.watch(localeProvider);
    final tableId = ref.watch(selectedTableProvider);
    return FutureBuilder(
      future: db.select(db.categories).get(),
      builder: (context, snapshot) {
        final categories = snapshot.data ?? [];
        final selectedCategory = ref.watch(selectedCategoryProvider) ?? (categories.isNotEmpty ? categories.first.id : null);
        return Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 12, top: 8),
                child: OutlinedButton.icon(
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => const MenuAdminSheet(),
                    );
                  },
                  icon: const Icon(Icons.admin_panel_settings),
                  label: const Text('Admin'),
                ),
              ),
            ),
            SizedBox(
              height: 60,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                scrollDirection: Axis.horizontal,
                itemBuilder: (context, i) {
                  final category = categories[i];
                  return ChoiceChip(
                    label: Text(locale.languageCode == 'ar' ? category.nameAr : category.nameFr),
                    selected: selectedCategory == category.id,
                    onSelected: (_) => ref.read(selectedCategoryProvider.notifier).state = category.id,
                  );
                },
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemCount: categories.length,
              ),
            ),
            Expanded(
              child: FutureBuilder(
                future: (db.select(db.products)..where((t) => t.categoryId.equals(selectedCategory ?? -1))).get(),
                builder: (context, productsSnapshot) {
                  final products = productsSnapshot.data ?? [];
                  return GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 1.6,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: products.length,
                    itemBuilder: (context, index) {
                      final product = products[index];
                      return Card(
                        child: ListTile(
                          title: Text(locale.languageCode == 'ar' ? product.nameAr : product.nameFr),
                          subtitle: Text('${product.price.toStringAsFixed(2)} MAD'),
                          trailing: IconButton(
                            icon: const Icon(Icons.add_circle),
                            onPressed: tableId == null
                                ? null
                                : () => showModalBottomSheet(
                                      context: context,
                                      isScrollControlled: true,
                                      builder: (_) => ModifierSheet(product: product, tableId: tableId),
                                    ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class MenuAdminSheet extends ConsumerWidget {
  const MenuAdminSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(appDbProvider);
    return SafeArea(
      child: SizedBox(
        height: 560,
        child: DefaultTabController(
          length: 2,
          child: Column(
            children: [
              const TabBar(tabs: [Tab(text: 'Categories'), Tab(text: 'Products')]),
              Expanded(
                child: TabBarView(
                  children: [
                    FutureBuilder<List<Category>>(
                      future: db.select(db.categories).get(),
                      builder: (context, snapshot) {
                        final categories = snapshot.data ?? [];
                        return Column(
                          children: [
                            ListTile(
                              trailing: FilledButton(
                                onPressed: () => _showCategoryDialog(context, db),
                                child: const Text('Add'),
                              ),
                            ),
                            Expanded(
                              child: ListView.builder(
                                itemCount: categories.length,
                                itemBuilder: (context, index) {
                                  final c = categories[index];
                                  return ListTile(
                                    title: Text(c.nameFr),
                                    subtitle: Text(c.nameAr),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          onPressed: () => _showCategoryDialog(context, db, existing: c),
                                          icon: const Icon(Icons.edit),
                                        ),
                                        IconButton(
                                          onPressed: () => (db.delete(db.categories)..where((t) => t.id.equals(c.id))).go(),
                                          icon: const Icon(Icons.delete_outline),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    FutureBuilder<List<Product>>(
                      future: db.select(db.products).get(),
                      builder: (context, productsSnapshot) {
                        final products = productsSnapshot.data ?? [];
                        return FutureBuilder<List<Category>>(
                          future: db.select(db.categories).get(),
                          builder: (context, categoriesSnapshot) {
                            final categories = categoriesSnapshot.data ?? [];
                            return Column(
                              children: [
                                ListTile(
                                  trailing: FilledButton(
                                    onPressed: categories.isEmpty
                                        ? null
                                        : () => _showProductDialog(context, db, categories),
                                    child: const Text('Add'),
                                  ),
                                ),
                                Expanded(
                                  child: ListView.builder(
                                    itemCount: products.length,
                                    itemBuilder: (context, index) {
                                      final p = products[index];
                                      return ListTile(
                                        title: Text(p.nameFr),
                                        subtitle: Text('${p.price.toStringAsFixed(2)} MAD'),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              onPressed: () => _showProductDialog(
                                                context,
                                                db,
                                                categories,
                                                existing: p,
                                              ),
                                              icon: const Icon(Icons.edit),
                                            ),
                                            IconButton(
                                              onPressed: () => (db.delete(db.products)..where((t) => t.id.equals(p.id))).go(),
                                              icon: const Icon(Icons.delete_outline),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCategoryDialog(
    BuildContext context,
    AppDatabase db, {
    Category? existing,
  }) async {
    final fr = TextEditingController(text: existing?.nameFr ?? '');
    final ar = TextEditingController(text: existing?.nameAr ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Add category' : 'Edit category'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: fr, decoration: const InputDecoration(labelText: 'Nom FR')),
            TextField(controller: ar, decoration: const InputDecoration(labelText: 'Nom AR')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (saved != true || fr.text.trim().isEmpty || ar.text.trim().isEmpty) return;
    if (existing == null) {
      await db.into(db.categories).insert(
            CategoriesCompanion.insert(nameFr: fr.text.trim(), nameAr: ar.text.trim()),
          );
    } else {
      await (db.update(db.categories)..where((t) => t.id.equals(existing.id))).write(
        CategoriesCompanion(nameFr: Value(fr.text.trim()), nameAr: Value(ar.text.trim())),
      );
    }
  }

  Future<void> _showProductDialog(
    BuildContext context,
    AppDatabase db,
    List<Category> categories, {
    Product? existing,
  }) async {
    final fr = TextEditingController(text: existing?.nameFr ?? '');
    final ar = TextEditingController(text: existing?.nameAr ?? '');
    final price = TextEditingController(text: existing?.price.toString() ?? '');
    int categoryId = existing?.categoryId ?? categories.first.id;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(existing == null ? 'Add product' : 'Edit product'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: fr, decoration: const InputDecoration(labelText: 'Nom FR')),
              TextField(controller: ar, decoration: const InputDecoration(labelText: 'Nom AR')),
              TextField(
                controller: price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Price'),
              ),
              const SizedBox(height: 8),
              DropdownButton<int>(
                value: categoryId,
                items: categories
                    .map((c) => DropdownMenuItem<int>(value: c.id, child: Text(c.nameFr)))
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => categoryId = value);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    final parsedPrice = double.tryParse(price.text.trim());
    if (saved != true || fr.text.trim().isEmpty || ar.text.trim().isEmpty || parsedPrice == null) return;
    if (existing == null) {
      await db.into(db.products).insert(
            ProductsCompanion.insert(
              nameFr: fr.text.trim(),
              nameAr: ar.text.trim(),
              price: parsedPrice,
              categoryId: categoryId,
            ),
          );
    } else {
      await (db.update(db.products)..where((t) => t.id.equals(existing.id))).write(
        ProductsCompanion(
          nameFr: Value(fr.text.trim()),
          nameAr: Value(ar.text.trim()),
          price: Value(parsedPrice),
          categoryId: Value(categoryId),
        ),
      );
    }
  }
}

class ModifierSheet extends ConsumerStatefulWidget {
  const ModifierSheet({super.key, required this.product, required this.tableId});
  final Product product;
  final int tableId;

  @override
  ConsumerState<ModifierSheet> createState() => _ModifierSheetState();
}

class _ModifierSheetState extends ConsumerState<ModifierSheet> {
  final selectedModifierIds = <int>{};
  final noteController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDbProvider);
    final locale = ref.watch(localeProvider);
    final l10n = AppLocalizations.of(context);

    return FutureBuilder(
      future: (db.select(db.modifiers)..where((m) => m.productId.equals(widget.product.id))).get(),
      builder: (context, snapshot) {
        final modifiers = snapshot.data ?? [];
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: SafeArea(
            child: SizedBox(
              height: 480,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Text(locale.languageCode == 'ar' ? widget.product.nameAr : widget.product.nameFr),
                  Expanded(
                    child: ListView(
                      children: modifiers
                          .map(
                            (m) => CheckboxListTile(
                              value: selectedModifierIds.contains(m.id),
                              onChanged: (_) {
                                setState(() {
                                  selectedModifierIds.contains(m.id)
                                      ? selectedModifierIds.remove(m.id)
                                      : selectedModifierIds.add(m.id);
                                });
                              },
                              title: Text(locale.languageCode == 'ar' ? m.nameAr : m.nameFr),
                              subtitle: m.extraPrice > 0 ? Text('+ ${m.extraPrice.toStringAsFixed(2)} MAD') : null,
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(controller: noteController, decoration: const InputDecoration(labelText: 'Note')),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: () async {
                      final order = await _ensureOrder(db, widget.tableId);
                      final orderItemId = await db.into(db.orderItems).insert(
                            OrderItemsCompanion.insert(
                              orderId: order.id,
                              productId: widget.product.id,
                              quantity: const Value(1),
                              unitPrice: widget.product.price,
                              specialNote: Value(noteController.text.trim().isEmpty ? null : noteController.text.trim()),
                            ),
                          );
                      for (final id in selectedModifierIds) {
                        await db.into(db.orderItemModifiers).insert(
                              OrderItemModifiersCompanion.insert(orderItemId: orderItemId, modifierId: id),
                            );
                      }
                      await db.update(db.restaurantTables).replace(
                            RestaurantTablesCompanion(id: Value(widget.tableId), status: const Value('occupied')),
                          );
                      if (!context.mounted) return;
                      Navigator.pop(context);
                    },
                    child: Text(l10n.t('add')),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<Order> _ensureOrder(AppDatabase db, int tableId) async {
    final existing = await (db.select(db.orders)
          ..where((o) => o.tableId.equals(tableId))
          ..where((o) => o.status.isIn(['in_progress', 'ready'])))
        .getSingleOrNull();
    if (existing != null) return existing;
    final id = await db.into(db.orders).insert(OrdersCompanion.insert(tableId: tableId));
    return (db.select(db.orders)..where((o) => o.id.equals(id))).getSingle();
  }
}

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(appDbProvider);
    final selectedTable = ref.watch(selectedTableProvider);
    final l10n = AppLocalizations.of(context);
    if (selectedTable == null) return Center(child: Text(l10n.t('tables')));

    return FutureBuilder<Order?>(
      future: (db.select(db.orders)..where((o) => o.tableId.equals(selectedTable))).getSingleOrNull(),
      builder: (context, orderSnapshot) {
        final order = orderSnapshot.data;
        if (order == null) return Center(child: Text(l10n.t('emptyOrder')));
        return FutureBuilder<List<OrderLineData>>(
          future: loadOrderLines(db, order.id),
          builder: (context, linesSnapshot) {
            final lines = linesSnapshot.data ?? [];
            final total = lines.fold<double>(0, (sum, line) => sum + line.lineTotal);
            return Column(
              children: [
                DropdownButton<String>(
                  value: order.status,
                  items: const [
                    DropdownMenuItem(value: 'in_progress', child: Text('En cours')),
                    DropdownMenuItem(value: 'ready', child: Text('Prêt')),
                    DropdownMenuItem(value: 'served', child: Text('Servi')),
                  ],
                  onChanged: (value) async {
                    if (value == null) return;
                    await (db.update(db.orders)..where((o) => o.id.equals(order.id))).write(OrdersCompanion(status: Value(value)));
                    if (value == 'served') {
                      await (db.update(db.restaurantTables)..where((t) => t.id.equals(selectedTable))).write(
                        const RestaurantTablesCompanion(status: Value('occupied')),
                      );
                    }
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: FilledButton.tonalIcon(
                    onPressed: lines.isEmpty
                        ? null
                        : () async {
                            await (db.update(db.orders)..where((o) => o.id.equals(order.id))).write(
                              const OrdersCompanion(status: Value('ready')),
                            );
                            await (db.update(db.restaurantTables)..where((t) => t.id.equals(selectedTable))).write(
                              const RestaurantTablesCompanion(status: Value('pending')),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l10n.t('kitchenSent'))),
                              );
                            }
                          },
                    icon: const Icon(Icons.print),
                    label: Text(l10n.t('sendKitchen')),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: lines.length,
                    itemBuilder: (context, index) {
                      final line = lines[index];
                      final mods = line.modifiers
                          .map(
                            (m) => m.type == 'extra'
                                ? '+ ${m.nameFr} (${m.extraPrice.toStringAsFixed(2)} MAD)'
                                : '✗ ${m.nameFr}',
                          )
                          .join('\n');
                      return ListTile(
                        title: Text(
                          '${line.product?.nameFr ?? 'Produit'} x${line.item.quantity} - ${line.lineTotal.toStringAsFixed(2)} MAD',
                        ),
                        subtitle: Text(
                          [
                            if (mods.isNotEmpty) mods,
                            if (line.item.specialNote != null && line.item.specialNote!.isNotEmpty) line.item.specialNote!,
                          ].join('\n'),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: () async {
                                if (line.item.quantity <= 1) {
                                  await (db.delete(db.orderItems)..where((i) => i.id.equals(line.item.id))).go();
                                } else {
                                  await (db.update(db.orderItems)..where((i) => i.id.equals(line.item.id))).write(
                                    OrderItemsCompanion(quantity: Value(line.item.quantity - 1)),
                                  );
                                }
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.add_circle_outline),
                              onPressed: () async {
                                await (db.update(db.orderItems)..where((i) => i.id.equals(line.item.id))).write(
                                  OrderItemsCompanion(quantity: Value(line.item.quantity + 1)),
                                );
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => (db.delete(db.orderItems)..where((i) => i.id.equals(line.item.id))).go(),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [Text(l10n.t('total')), Text('${total.toStringAsFixed(2)} MAD')],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class BillScreen extends ConsumerWidget {
  const BillScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(appDbProvider);
    final tableId = ref.watch(selectedTableProvider);
    final l10n = AppLocalizations.of(context);
    final paymentMethod = ref.watch(paymentMethodProvider);
    final tvaRate = ref.watch(tvaRateProvider);
    if (tableId == null) return Center(child: Text(l10n.t('tables')));

    return FutureBuilder<Order?>(
      future: (db.select(db.orders)..where((o) => o.tableId.equals(tableId))).getSingleOrNull(),
      builder: (context, orderSnapshot) {
        final order = orderSnapshot.data;
        if (order == null) return Center(child: Text(l10n.t('emptyOrder')));
        return FutureBuilder<List<OrderLineData>>(
          future: loadOrderLines(db, order.id),
          builder: (context, linesSnapshot) {
            final lines = linesSnapshot.data ?? [];
            final subtotal = lines.fold<double>(0, (s, i) => s + i.lineTotal);
            final tva = subtotal * tvaRate;
            final total = subtotal + tva;
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: ListView.builder(
                      itemCount: lines.length,
                      itemBuilder: (context, index) {
                        final line = lines[index];
                        final mods = line.modifiers
                            .map(
                              (m) => m.type == 'extra'
                                  ? '+ ${m.nameFr} (${m.extraPrice.toStringAsFixed(2)} MAD)'
                                  : '✗ ${m.nameFr}',
                            )
                            .join('\n');
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(line.product?.nameFr ?? 'Produit'),
                          subtitle: mods.isEmpty ? null : Text(mods),
                          trailing: Text(
                            '${line.item.quantity} x ${(line.item.unitPrice + line.extrasTotal).toStringAsFixed(2)} MAD',
                          ),
                        );
                      },
                    ),
                  ),
                  Text('Sous-total: ${subtotal.toStringAsFixed(2)} MAD'),
                  Text('${l10n.t('tvaRate')}: ${(tvaRate * 100).round()}%'),
                  Text('TVA: ${tva.toStringAsFixed(2)} MAD'),
                  Text('Total TTC: ${total.toStringAsFixed(2)} MAD', style: const TextStyle(fontSize: 18)),
                  const SizedBox(height: 16),
                  Text(l10n.t('paymentMethod')),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(l10n.t('cash')),
                        selected: paymentMethod == 'cash',
                        onSelected: (_) => ref.read(paymentMethodProvider.notifier).state = 'cash',
                      ),
                      ChoiceChip(
                        label: Text(l10n.t('card')),
                        selected: paymentMethod == 'card',
                        onSelected: (_) => ref.read(paymentMethodProvider.notifier).state = 'card',
                      ),
                      ChoiceChip(
                        label: Text(l10n.t('transfer')),
                        selected: paymentMethod == 'transfer',
                        onSelected: (_) => ref.read(paymentMethodProvider.notifier).state = 'transfer',
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('TVA 10%'),
                        selected: tvaRate == 0.1,
                        onSelected: (_) => ref.read(tvaRateProvider.notifier).state = 0.1,
                      ),
                      ChoiceChip(
                        label: const Text('TVA 20%'),
                        selected: tvaRate == 0.2,
                        onSelected: (_) => ref.read(tvaRateProvider.notifier).state = 0.2,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: lines.isEmpty
                        ? null
                        : () => _printSimpleReceipt(lines, total, tvaRate),
                    child: Text(l10n.t('print')),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: () async {
                      if (lines.isEmpty) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.t('emptyOrder'))),
                          );
                        }
                        return;
                      }
                      await (db.delete(db.orderItems)..where((i) => i.orderId.equals(order.id))).go();
                      await (db.delete(db.orders)..where((o) => o.id.equals(order.id))).go();
                      await (db.update(db.restaurantTables)..where((t) => t.id.equals(tableId))).write(
                        const RestaurantTablesCompanion(status: Value('free')),
                      );
                    },
                    child: Text(l10n.t('pay')),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _printSimpleReceipt(
    List<OrderLineData> lines,
    double total,
    double tvaRate,
  ) async {
    final doc = pw.Document();
    final subtotal = lines.fold<double>(0, (s, i) => s + i.lineTotal);
    final tva = subtotal * tvaRate;
    doc.addPage(
      pw.Page(
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('Restaurant POS'),
            ...lines.expand((line) {
              final rows = <pw.Widget>[
                pw.Text(
                  '${line.item.quantity}x ${line.product?.nameFr ?? 'Produit'}  ${line.lineTotal.toStringAsFixed(2)} MAD',
                ),
              ];
              for (final modifier in line.modifiers) {
                rows.add(
                  pw.Text(
                    modifier.type == 'extra'
                        ? '   + ${modifier.nameFr} ${modifier.extraPrice.toStringAsFixed(2)} MAD'
                        : '   ✗ ${modifier.nameFr}',
                  ),
                );
              }
              return rows;
            }),
            pw.SizedBox(height: 8),
            pw.Text('TVA (${(tvaRate * 100).round()}%): ${tva.toStringAsFixed(2)} MAD'),
            pw.Text('Total: ${NumberFormat('0.00').format(total)} MAD'),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (format) => doc.save());
  }
}
