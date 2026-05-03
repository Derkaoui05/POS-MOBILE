import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_sqflite/drift_sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

class RestaurantTables extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get number => integer()();
  TextColumn get status => text().withDefault(const Constant('free'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nameFr => text()();
  TextColumn get nameAr => text()();
  TextColumn get icon => text().nullable()();
}

class Products extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nameFr => text()();
  TextColumn get nameAr => text()();
  RealColumn get price => real()();
  IntColumn get categoryId => integer().references(Categories, #id)();
  BoolColumn get isAvailable => boolean().withDefault(const Constant(true))();
}

class Orders extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get tableId => integer().references(RestaurantTables, #id)();
  TextColumn get status => text().withDefault(const Constant('in_progress'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  RealColumn get totalAmount => real().withDefault(const Constant(0))();
}

class Modifiers extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get productId => integer().references(Products, #id)();
  TextColumn get nameFr => text()();
  TextColumn get nameAr => text()();
  TextColumn get type => text()();
  RealColumn get extraPrice => real().withDefault(const Constant(0))();
}

class OrderItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get orderId => integer().references(Orders, #id)();
  IntColumn get productId => integer().references(Products, #id)();
  IntColumn get quantity => integer().withDefault(const Constant(1))();
  RealColumn get unitPrice => real()();
  TextColumn get specialNote => text().nullable()();
}

class OrderItemModifiers extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get orderItemId => integer().references(OrderItems, #id)();
  IntColumn get modifierId => integer().references(Modifiers, #id)();
}

@DriftDatabase(
  tables: [
    RestaurantTables,
    Categories,
    Products,
    Orders,
    Modifiers,
    OrderItems,
    OrderItemModifiers,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
      );

  Future<void> seedIfNeeded() async {
    await transaction(() async {
      final tableCount = await (select(restaurantTables)..limit(1)).get();
      final categoryCount = await (select(categories)..limit(1)).get();
      if (tableCount.isNotEmpty && categoryCount.isNotEmpty) return;

      if (tableCount.isEmpty) {
        await batch((batch) {
          batch.insertAll(
            restaurantTables,
            List.generate(
              12,
              (i) => RestaurantTablesCompanion.insert(number: i + 1),
            ),
          );
        });
      }

      if (categoryCount.isEmpty) {
        await batch((batch) {
          batch.insertAll(categories, [
            CategoriesCompanion.insert(nameFr: 'Entrées', nameAr: 'المقبلات'),
            CategoriesCompanion.insert(
              nameFr: 'Plats',
              nameAr: 'الأطباق الرئيسية',
            ),
            CategoriesCompanion.insert(nameFr: 'Boissons', nameAr: 'المشروبات'),
            CategoriesCompanion.insert(nameFr: 'Desserts', nameAr: 'الحلويات'),
          ]);
        });
      }

      final allCategories = await select(categories).get();
      final productExists = await (select(products)..limit(1)).get();
      if (productExists.isNotEmpty || allCategories.length < 4) return;

      final categoryIds = allCategories.map((c) => c.id).toList();
      final productSeed = [
        ('Salade Marocaine', 'سلطة مغربية', 22.0, categoryIds[0]),
        ('Soupe Harira', 'حريرة', 18.0, categoryIds[0]),
        ('Tajine Poulet', 'طاجين دجاج', 55.0, categoryIds[1]),
        ('Couscous', 'كسكس', 48.0, categoryIds[1]),
        ('Sandwich Poulet', 'ساندويتش دجاج', 35.0, categoryIds[1]),
        ('Burger Maison', 'برغر منزلي', 42.0, categoryIds[1]),
        ('Thé à la menthe', 'شاي بالنعناع', 10.0, categoryIds[2]),
        ('Jus d orange', 'عصير البرتقال', 14.0, categoryIds[2]),
        ('Soda', 'مشروب غازي', 12.0, categoryIds[2]),
        ('Eau minérale', 'ماء معدني', 8.0, categoryIds[2]),
        ('Crème caramel', 'كريم كراميل', 20.0, categoryIds[3]),
        ('Msemen au miel', 'مسمن بالعسل', 24.0, categoryIds[3]),
      ];

      for (final item in productSeed) {
        final id = await into(products).insert(
          ProductsCompanion.insert(
            nameFr: item.$1,
            nameAr: item.$2,
            price: item.$3,
            categoryId: item.$4,
          ),
        );
        await into(modifiers).insert(
          ModifiersCompanion.insert(
            productId: id,
            nameFr: 'Sans oignon',
            nameAr: 'بدون بصل',
            type: 'exclusion',
          ),
        );
        await into(modifiers).insert(
          ModifiersCompanion.insert(
            productId: id,
            nameFr: 'Sans sauce',
            nameAr: 'بدون صوص',
            type: 'exclusion',
          ),
        );
        await into(modifiers).insert(
          ModifiersCompanion.insert(
            productId: id,
            nameFr: 'Extra fromage',
            nameAr: 'إضافة جبن',
            type: 'extra',
            extraPrice: const Value(5.0),
          ),
        );
      }
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final dbPath = p.join(dbFolder.path, 'pos.sqlite');
    if (Platform.isAndroid || Platform.isIOS) {
      return SqfliteQueryExecutor(path: dbPath, logStatements: false);
    }
    final file = File(dbPath);
    return NativeDatabase.createInBackground(file);
  });
}
