import 'package:flutter/material.dart';

class AppLocalizations {
  AppLocalizations(this.locale);
  final Locale locale;

  static const supportedLocales = [Locale('fr'), Locale('ar')];

  static const Map<String, Map<String, String>> _localizedValues = {
    'fr': {
      'tables': 'Tables',
      'menu': 'Menu',
      'orders': 'Commandes',
      'bill': 'Caisse',
      'free': 'Libre',
      'occupied': 'Occupée',
      'pending': 'En attente',
      'total': 'Total',
      'pay': 'Payer',
      'add': 'Ajouter',
      'print': 'Imprimer',
      'language': 'Langue',
      'table': 'Table',
      'ready': 'Prêt',
      'served': 'Servi',
      'inProgress': 'En cours',
      'cash': 'Espèces',
      'card': 'Carte',
      'transfer': 'Virement',
      'emptyOrder': 'Aucun article dans la commande',
      'sendKitchen': 'Envoyer en cuisine',
      'paymentMethod': 'Méthode de paiement',
      'tvaRate': 'Taux TVA',
      'kitchenSent': 'Commande envoyée en cuisine',
      'selectTableFirst': 'Sélectionnez une table d abord',
      'tableOccupiedNoOrder': 'Table occupée sans commande active',
    },
    'ar': {
      'tables': 'الطاولات',
      'menu': 'القائمة',
      'orders': 'الطلبات',
      'bill': 'الفاتورة',
      'free': 'حرة',
      'occupied': 'مشغولة',
      'pending': 'في الانتظار',
      'total': 'المجموع',
      'pay': 'دفع',
      'add': 'إضافة',
      'print': 'طباعة',
      'language': 'اللغة',
      'table': 'طاولة',
      'ready': 'جاهز',
      'served': 'تم التقديم',
      'inProgress': 'قيد التحضير',
      'cash': 'نقدا',
      'card': 'بطاقة',
      'transfer': 'تحويل',
      'emptyOrder': 'لا توجد عناصر في الطلب',
      'sendKitchen': 'إرسال إلى المطبخ',
      'paymentMethod': 'طريقة الدفع',
      'tvaRate': 'نسبة الضريبة',
      'kitchenSent': 'تم إرسال الطلب إلى المطبخ',
      'selectTableFirst': 'اختر طاولة أولا',
      'tableOccupiedNoOrder': 'الطاولة مشغولة بدون طلب نشط',
    },
  };

  static AppLocalizations of(BuildContext context) {
    final value = Localizations.of<AppLocalizations>(context, AppLocalizations);
    return value!;
  }

  String t(String key) {
    return _localizedValues[locale.languageCode]?[key] ??
        _localizedValues['fr']![key] ??
        key;
  }
}

class AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) {
    return AppLocalizations.supportedLocales
        .map((item) => item.languageCode)
        .contains(locale.languageCode);
  }

  @override
  Future<AppLocalizations> load(Locale locale) async {
    return AppLocalizations(locale);
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) =>
      false;
}
