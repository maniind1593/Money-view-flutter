import 'dart:async';
import 'dart:convert';
import 'dart:math' show log, pi, pow;

import 'package:flutter/material.dart';
import 'app_security.dart';
import 'app_update.dart';
import 'reminder_service.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';
import 'package:csv/csv.dart';
import 'gold_price_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

const categories = <String, (String, IconData)>{
  'Food': ('🍛', Icons.restaurant),
  'Tea': ('☕', Icons.coffee),
  'Travel': ('🚌', Icons.directions_bus),
  'Fuel': ('⛽', Icons.local_gas_station),
  'Groceries': ('🛒', Icons.shopping_cart),
  'Bills': ('💡', Icons.receipt_long),
  'Shopping': ('🛍️', Icons.shopping_bag),
  'Health': ('💊', Icons.medical_services),
  'Salary': ('💰', Icons.payments),
  'Other': ('🧾', Icons.category),
};

const navy = Color(0xff061329);
const panelNavy = Color(0xff102344);
const accentBlue = Color(0xff0fa968);
const accentGreen = Color(0xff12cf79);
const expenseOrange = Color(0xffff9e0b);
const lightSurface = Color(0xfff7f9fd);
const lightCard = Color(0xffffffff);
const uiThemes = <String, (String, Color)>{
  'blue': ('Ocean Blue', accentBlue),
  'teal': ('Calm Teal', Color(0xff00a899)),
  'violet': ('Royal Violet', Color(0xff9a70ff)),
};

String dayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

String monthKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}';

String money(num amount) =>
    '₹${amount.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',')}';

String _clockTime(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

String greetingForNow([DateTime? value]) {
  final hour = (value ?? DateTime.now()).hour;
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  if (hour < 21) return 'Good evening';
  return 'Good night';
}

class LedgerEntry {
  LedgerEntry({
    required this.id,
    required this.date,
    required this.amount,
    required this.category,
    required this.note,
    required this.income,
    required this.currency,
    required this.originalAmount,
  });

  final String id;
  final String date;
  final double amount;
  final String category;
  final String note;
  final bool income;
  final String currency;
  final double originalAmount;

  Map<String, Object?> toJson() => {
        'id': id,
        'date': date,
        'amount': amount,
        'category': category,
        'note': note,
        'income': income,
        'currency': currency,
        'originalAmount': originalAmount,
      };

  factory LedgerEntry.fromJson(Map<String, dynamic> json) => LedgerEntry(
        id: json['id'] as String,
        date: json['date'] as String,
        amount: (json['amount'] as num).toDouble(),
        category: json['category'] as String? ?? 'Other',
        note: json['note'] as String? ?? '',
        income: json['income'] as bool? ?? false,
        currency: json['currency'] as String? ?? 'INR',
        originalAmount: (json['originalAmount'] as num?)?.toDouble() ?? 0,
      );
}

class SavingGoal {
  SavingGoal({
    required this.id,
    required this.name,
    required this.target,
    required this.saved,
  });

  final String id;
  final String name;
  final double target;
  final double saved;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'target': target,
        'saved': saved,
      };

  factory SavingGoal.fromJson(Map<String, dynamic> json) => SavingGoal(
        id: json['id'] as String,
        name: json['name'] as String,
        target: (json['target'] as num).toDouble(),
        saved: (json['saved'] as num?)?.toDouble() ?? 0,
      );
}

class RecurringBill {
  RecurringBill({
    required this.id,
    required this.name,
    required this.amount,
    required this.day,
    this.hour = 9,
    this.minute = 0,
    this.startDate = '',
  });

  final String id;
  final String name;
  final double amount;
  final int day;
  final int hour;
  final int minute;
  final String startDate;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'amount': amount,
        'day': day,
        'hour': hour,
        'minute': minute,
        'startDate': startDate,
      };

  factory RecurringBill.fromJson(Map<String, dynamic> json) => RecurringBill(
        id: json['id'] as String,
        name: json['name'] as String,
        amount: (json['amount'] as num).toDouble(),
        day: (json['day'] as num).toInt(),
        hour: (json['hour'] as num?)?.toInt() ?? 9,
        minute: (json['minute'] as num?)?.toInt() ?? 0,
        startDate: json['startDate'] as String? ?? dayKey(DateTime.now()),
      );
}

class Remittance {
  Remittance({
    required this.id,
    required this.date,
    required this.sar,
    required this.rate,
    required this.fee,
    required this.note,
  });

  final String id;
  final String date;
  final double sar;
  final double rate;
  final double fee;
  final String note;

  double get received => sar * rate;

  Map<String, Object?> toJson() => {
        'id': id,
        'date': date,
        'sar': sar,
        'rate': rate,
        'fee': fee,
        'note': note,
      };

  factory Remittance.fromJson(Map<String, dynamic> json) => Remittance(
        id: json['id'] as String,
        date: json['date'] as String,
        sar: (json['sar'] as num).toDouble(),
        rate: (json['rate'] as num).toDouble(),
        fee: (json['fee'] as num?)?.toDouble() ?? 0,
        note: json['note'] as String? ?? '',
      );
}


class DebtRecord {
  DebtRecord({
    required this.id,
    required this.person,
    required this.amount,
    required this.owedToMe,
    required this.dueDate,
    required this.settled,
    required this.note,
  });

  final String id;
  final String person;
  final double amount;
  final bool owedToMe;
  final String dueDate;
  final bool settled;
  final String note;

  Map<String, Object?> toJson() => {
        'id': id,
        'person': person,
        'amount': amount,
        'owedToMe': owedToMe,
        'dueDate': dueDate,
        'settled': settled,
        'note': note,
      };

  factory DebtRecord.fromJson(Map<String, dynamic> json) => DebtRecord(
        id: json['id'] as String,
        person: json['person'] as String? ?? 'Contact',
        amount: (json['amount'] as num).toDouble(),
        owedToMe: json['owedToMe'] as bool? ?? false,
        dueDate: json['dueDate'] as String? ?? dayKey(DateTime.now()),
        settled: json['settled'] as bool? ?? false,
        note: json['note'] as String? ?? '',
      );
}

class MoneyStore extends ChangeNotifier {
  MoneyStore(this._prefs) {
    final raw = _prefs.getString('money_view_data');
    if (raw != null) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        entries = _decodeList(data['entries'], LedgerEntry.fromJson);
        goals = _decodeList(data['goals'], SavingGoal.fromJson);
        bills = _decodeList(data['bills'], RecurringBill.fromJson);
        remittances = _decodeList(data['remittances'], Remittance.fromJson);
        debts = _decodeList(data['debts'], DebtRecord.fromJson);
        budget = (data['budget'] as num?)?.toDouble() ?? 0;
        categoryBudgets = (data['categoryBudgets'] as Map?)?.map((key, value) =>
                MapEntry(key.toString(), (value as num).toDouble())) ??
            {};
        rate = (data['rate'] as num?)?.toDouble() ?? 24.69;
        darkMode = data['darkMode'] as bool? ?? false;
        final savedFontScale = data['fontScale'];
        if (savedFontScale is num) {
          fontScale = savedFontScale.toDouble().clamp(.85, 1.3).toDouble();
        }
        final savedUiTheme = data['uiTheme'];
        if (savedUiTheme is String && uiThemes.containsKey(savedUiTheme)) {
          uiTheme = savedUiTheme;
        }
        userName = data['userName'] as String? ?? '';
        nickname = data['nickname'] as String? ?? '';
      } on FormatException {
        // Keep the app usable if a manually edited or old data file is malformed.
      } on TypeError {
        // Invalid individual fields are ignored by starting with empty defaults.
      }
    }
  }

  static List<T> _decodeList<T>(
    dynamic value,
    T Function(Map<String, dynamic>) decode,
  ) {
    if (value is! List) return [];
    return value
        .whereType<Map<String, dynamic>>()
        .map(decode)
        .toList(growable: true);
  }

  final SharedPreferences _prefs;
  List<LedgerEntry> entries = [];
  List<SavingGoal> goals = [];
  List<RecurringBill> bills = [];
  List<Remittance> remittances = [];
  List<DebtRecord> debts = [];
  double budget = 0;
  Map<String, double> categoryBudgets = {};
  double rate = 24.69;
  bool darkMode = false;
  double fontScale = 1;
  String uiTheme = 'blue';
  String userName = '';
  String nickname = '';

  Color get themeColor => uiThemes[uiTheme]!.$2;

  Future<void> _save() async {
    await _prefs.setString(
      'money_view_data',
      jsonEncode({
        'entries': entries.map((item) => item.toJson()).toList(),
        'goals': goals.map((item) => item.toJson()).toList(),
        'bills': bills.map((item) => item.toJson()).toList(),
        'remittances': remittances.map((item) => item.toJson()).toList(),
        'debts': debts.map((item) => item.toJson()).toList(),
        'budget': budget,
        'categoryBudgets': categoryBudgets,
        'rate': rate,
        'darkMode': darkMode,
        'fontScale': fontScale,
        'uiTheme': uiTheme,
        'userName': userName,
        'nickname': nickname,
      }),
    );
    notifyListeners();
  }

  String exportBackup() => jsonEncode({
        'version': 1,
        'entries': entries.map((item) => item.toJson()).toList(),
        'goals': goals.map((item) => item.toJson()).toList(),
        'bills': bills.map((item) => item.toJson()).toList(),
        'remittances': remittances.map((item) => item.toJson()).toList(),
        'debts': debts.map((item) => item.toJson()).toList(),
        'budget': budget,
        'categoryBudgets': categoryBudgets,
        'rate': rate,
        'darkMode': darkMode,
        'fontScale': fontScale,
        'uiTheme': uiTheme,
        'userName': userName,
        'nickname': nickname,
      });

  Future<void> importBackup(String text) async {
    final decoded = jsonDecode(text.replaceFirst('\uFEFF', ''));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup must be a JSON object.');
    }

    final rawEntries = decoded['entries'] ?? decoded['e'];
    if (rawEntries is! List) {
      throw const FormatException('Backup does not contain expense entries.');
    }
    final importedEntries = <LedgerEntry>[];
    for (final raw in rawEntries) {
      if (raw is! Map<String, dynamic>) continue;
      final legacy = decoded.containsKey('e');
      final amount = raw[legacy ? 'a' : 'amount'];
      final date = raw[legacy ? 'd' : 'date'];
      if (amount is! num ||
          amount <= 0 ||
          date is! String ||
          !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
        continue;
      }
      final oldCategory = raw[legacy ? 'c' : 'category']?.toString() ?? 'other';
      final category = legacy
          ? const {
                'food': 'Food',
                'tea': 'Tea',
                'move': 'Travel',
                'fuel': 'Fuel',
                'shop': 'Groceries',
                'bill': 'Bills',
                'buy': 'Shopping',
                'care': 'Health',
                'sal': 'Salary',
                'other': 'Other',
              }[oldCategory] ??
              'Other'
          : oldCategory;
      final currency = raw[legacy ? 'u' : 'currency']?.toString() ?? 'INR';
      final original = raw[legacy ? 'o' : 'originalAmount'];
      importedEntries.add(
        LedgerEntry(
          id: (raw['id'] ?? DateTime.now().microsecondsSinceEpoch).toString(),
          date: date,
          amount: amount.toDouble(),
          category: categories.containsKey(category) ? category : 'Other',
          note: (raw[legacy ? 'n' : 'note'] ?? '').toString(),
          income: legacy ? raw['t'] == 'inc' : raw['income'] == true,
          currency: currency == 'SAR' ? 'SAR' : 'INR',
          originalAmount:
              original is num ? original.toDouble() : amount.toDouble(),
        ),
      );
    }

    final rawGoals = decoded['goals'];
    if (rawGoals is List) {
      goals = rawGoals
          .whereType<Map<String, dynamic>>()
          .map((raw) {
            final legacy = decoded.containsKey('e');
            final paid = raw['paid'];
            final saved = paid is Map
                ? paid.values.whereType<num>().fold<double>(
                      0,
                      (total, amount) => total + amount.toDouble(),
                    )
                : (raw['saved'] as num?)?.toDouble() ?? 0;
            return SavingGoal(
              id: (raw['id'] ?? DateTime.now().microsecondsSinceEpoch)
                  .toString(),
              name: (raw['name'] ?? 'Savings goal').toString(),
              target: ((legacy ? raw['price'] ?? raw['loan'] : raw['target'])
                          as num?)
                      ?.toDouble() ??
                  0,
              saved: saved,
            );
          })
          .where((goal) => goal.target > 0)
          .toList();
    } else {
      goals = [];
    }

    final rawBills = decoded['bills'] ?? decoded['rec'];
    bills = rawBills is List
        ? rawBills
            .whereType<Map<String, dynamic>>()
            .map((raw) {
              final legacy = decoded.containsKey('e');
              final amount = raw[legacy ? 'amt' : 'amount'];
              return RecurringBill(
                id: (raw['id'] ?? DateTime.now().microsecondsSinceEpoch)
                    .toString(),
                name: (raw['name'] ?? 'Recurring bill').toString(),
                amount: amount is num ? amount.toDouble() : 0,
                day: ((raw['day'] as num?)?.toInt() ?? 1).clamp(1, 31).toInt(),
              );
            })
            .where((bill) => bill.amount > 0)
            .toList()
        : [];

    final rawDebts = decoded['debts'];
    debts = rawDebts is List
        ? rawDebts
            .whereType<Map<String, dynamic>>()
            .map(DebtRecord.fromJson)
            .where((item) => item.amount > 0 && item.person.trim().isNotEmpty)
            .toList()
        : [];

    final rawRemittances = decoded['remittances'] ?? decoded['rm'];
    remittances = rawRemittances is List
        ? rawRemittances
            .whereType<Map<String, dynamic>>()
            .map((raw) {
              final legacy = decoded.containsKey('e');
              final sar = raw[legacy ? 'sar' : 'sar'];
              final itemRate = raw['rate'];
              return Remittance(
                id: (raw['id'] ?? DateTime.now().microsecondsSinceEpoch)
                    .toString(),
                date: (raw[legacy ? 'd' : 'date'] ?? dayKey(DateTime.now()))
                    .toString(),
                sar: sar is num ? sar.toDouble() : 0,
                rate: itemRate is num ? itemRate.toDouble() : rate,
                fee: (raw['fee'] as num?)?.toDouble() ?? 0,
                note: (raw[legacy ? 'n' : 'note'] ?? '').toString(),
              );
            })
            .where((item) => item.sar > 0 && item.rate > 0)
            .toList()
        : [];

    entries = importedEntries;
    if (decoded['budget'] is num || decoded['bud'] is num) {
      budget = ((decoded['budget'] ?? decoded['bud']) as num).toDouble();
    }
    final rawCategoryBudgets = decoded['categoryBudgets'] ?? decoded['cb'];
    categoryBudgets = rawCategoryBudgets is Map
        ? rawCategoryBudgets.map((key, value) {
            final category = key.toString();
            final oldCategory = const {
                  'food': 'Food',
                  'tea': 'Tea',
                  'move': 'Travel',
                  'fuel': 'Fuel',
                  'shop': 'Groceries',
                  'bill': 'Bills',
                  'buy': 'Shopping',
                  'care': 'Health',
                  'sal': 'Salary',
                  'other': 'Other',
                }[category] ??
                category;
            return MapEntry(
              oldCategory,
              value is num ? value.toDouble() : 0,
            );
          })
        : {};
    if (decoded['rate'] is num || decoded['fx'] is num) {
      rate = ((decoded['rate'] ?? decoded['fx']) as num).toDouble();
    }
    if (decoded['fontScale'] is num) {
      fontScale =
          (decoded['fontScale'] as num).toDouble().clamp(.85, 1.3).toDouble();
    }
    final importedUiTheme = decoded['uiTheme'];
    if (importedUiTheme is String && uiThemes.containsKey(importedUiTheme)) {
      uiTheme = importedUiTheme;
    }
    if (decoded['darkMode'] is bool) {
      darkMode = decoded['darkMode'] as bool;
    }
    await _save();
  }

  Future<void> saveEntry(LedgerEntry entry) async {
    entries.removeWhere((item) => item.id == entry.id);
    entries.add(entry);
    await _save();
  }

  Future<void> deleteEntry(String id) async {
    entries.removeWhere((item) => item.id == id);
    await _save();
  }

  Future<void> saveBudget(double value) async {
    budget = value;
    await _save();
  }

  Future<void> saveCategoryBudget(String category, double value) async {
    if (value > 0) {
      categoryBudgets[category] = value;
    } else {
      categoryBudgets.remove(category);
    }
    await _save();
  }

  Future<void> saveRate(double value) async {
    rate = value;
    await _save();
  }

  Future<void> toggleTheme() async {
    darkMode = !darkMode;
    await _save();
  }

  Future<void> setDarkMode(bool value) async {
    darkMode = value;
    await _save();
  }

  Future<void> setFontScale(double value) async {
    fontScale = value.clamp(.85, 1.3).toDouble();
    await _save();
  }

  Future<void> setUiTheme(String value) async {
    if (!uiThemes.containsKey(value)) return;
    uiTheme = value;
    await _save();
  }

  Future<void> saveProfile(String name, String displayNickname) async {
    userName = name.trim();
    nickname = displayNickname.trim();
    await _save();
  }

  Future<void> addGoal(String name, double target) async {
    goals.add(
      SavingGoal(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name,
        target: target,
        saved: 0,
      ),
    );
    await _save();
  }

  Future<void> updateGoal(SavingGoal goal, double saved) async {
    goals[goals.indexWhere((item) => item.id == goal.id)] = SavingGoal(
      id: goal.id,
      name: goal.name,
      target: goal.target,
      saved: saved,
    );
    await _save();
  }

  Future<void> deleteGoal(SavingGoal goal) async {
    goals.removeWhere((item) => item.id == goal.id);
    await _save();
  }

  Future<void> addBill(String name, double amount, int day, {int hour = 9, int minute = 0, DateTime? startDate}) async {
    bills.add(
      RecurringBill(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name,
        amount: amount,
        day: day,
        hour: hour,
        minute: minute,
        startDate: dayKey(startDate ?? DateTime.now()),
      ),
    );
    await _save();
  }

  Future<void> deleteBill(RecurringBill bill) async {
    bills.removeWhere((item) => item.id == bill.id);
    await _save();
  }

  Future<void> addDebt(DebtRecord item) async {
    debts.insert(0, item);
    await _save();
  }

  Future<void> updateDebt(DebtRecord item) async {
    final index = debts.indexWhere((debt) => debt.id == item.id);
    if (index < 0) return;
    debts[index] = item;
    await _save();
  }

  Future<void> deleteDebt(String id) async {
    debts.removeWhere((item) => item.id == id);
    await _save();
  }

  Future<void> addRemittance(Remittance item) async {
    remittances.insert(0, item);
    await _save();
  }

  Map<String, double> monthCategoryTotals(DateTime month) {
    final totals = <String, double>{};
    for (final entry in entries.where(
      (item) => item.date.startsWith(monthKey(month)) && !item.income,
    )) {
      totals.update(
        entry.category,
        (value) => value + entry.amount,
        ifAbsent: () => entry.amount,
      );
    }
    return totals;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final security = AppSecurity();
  await security.initialize();
  runApp(MoneyViewApp(store: MoneyStore(prefs), security: security));
}

class MoneyViewApp extends StatelessWidget {
  const MoneyViewApp({super.key, required this.store, required this.security});
  final MoneyStore store;
  final AppSecurity security;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: store,
        builder: (context, _) => MaterialApp(
          title: 'Pocket Money',
          debugShowCheckedModeBanner: false,
          themeMode: store.darkMode ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(store.fontScale)),
            child: child ?? const SizedBox.shrink(),
          ),
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: store.themeColor,
              brightness: Brightness.light,
              surface: lightSurface,
            ).copyWith(
              primary: store.themeColor,
              secondary: accentGreen,
              surface: lightSurface,
            ),
            scaffoldBackgroundColor: lightSurface,
            textTheme: ThemeData.light().textTheme.apply(
              bodyColor: const Color(0xff17243b),
              displayColor: const Color(0xff101b30),
            ),
            primaryTextTheme: ThemeData.light().primaryTextTheme.apply(
              bodyColor: const Color(0xff17243b),
              displayColor: const Color(0xff101b30),
            ),
            iconTheme: const IconThemeData(color: Color(0xff33445f)),
            dialogTheme: const DialogTheme(
              backgroundColor: Colors.white,
              titleTextStyle: TextStyle(
                color: Color(0xff101b30),
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
              contentTextStyle: TextStyle(color: Color(0xff263650)),
            ),
            popupMenuTheme: const PopupMenuThemeData(
              color: Colors.white,
              textStyle: TextStyle(color: Color(0xff17243b)),
            ),
            dropdownMenuTheme: const DropdownMenuThemeData(
              textStyle: TextStyle(color: Color(0xff17243b)),
            ),
            appBarTheme: const AppBarTheme(
              backgroundColor: navy,
              foregroundColor: Colors.white,
              centerTitle: false,
              elevation: 0,
              scrolledUnderElevation: 0,
              titleTextStyle: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            cardTheme: CardTheme(
              color: lightCard,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Color(0xffe7ebf3)),
              ),
            ),
            navigationBarTheme: NavigationBarThemeData(
              height: 76,
              elevation: 8,
              backgroundColor: Colors.white,
              indicatorColor: const Color(0xffdceaff),
              surfaceTintColor: Colors.transparent,
              labelTextStyle: WidgetStateProperty.resolveWith(
                (states) => TextStyle(
                  color: states.contains(WidgetState.selected)
                      ? store.themeColor
                      : const Color(0xff7c879f),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              iconTheme: WidgetStateProperty.resolveWith(
                (states) => IconThemeData(
                  color: states.contains(WidgetState.selected)
                      ? store.themeColor
                      : const Color(0xff7c879f),
                ),
              ),
            ),
            dividerTheme: const DividerThemeData(
              color: Color(0xffedf0f6),
              thickness: 1,
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: Colors.white,
              labelStyle: const TextStyle(color: Color(0xff465875)),
              hintStyle: const TextStyle(color: Color(0xff687994)),
              prefixIconColor: const Color(0xff465875),
              suffixIconColor: const Color(0xff465875),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xffe2e7f0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xffe2e7f0)),
              ),
            ),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: store.themeColor,
              brightness: Brightness.dark,
              surface: panelNavy,
            ).copyWith(primary: store.themeColor, secondary: accentGreen),
            scaffoldBackgroundColor: navy,
            textTheme: ThemeData.dark().textTheme.apply(
              bodyColor: const Color(0xfff4f7ff),
              displayColor: Colors.white,
            ),
            primaryTextTheme: ThemeData.dark().primaryTextTheme.apply(
              bodyColor: Colors.white,
              displayColor: Colors.white,
            ),
            iconTheme: const IconThemeData(color: Color(0xffd7e3f7)),
            dialogTheme: const DialogTheme(
              backgroundColor: panelNavy,
              titleTextStyle: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
              contentTextStyle: TextStyle(color: Color(0xffe2eaf7)),
            ),
            popupMenuTheme: const PopupMenuThemeData(
              color: panelNavy,
              textStyle: TextStyle(color: Color(0xfff4f7ff)),
            ),
            dropdownMenuTheme: const DropdownMenuThemeData(
              textStyle: TextStyle(color: Color(0xfff4f7ff)),
            ),
            appBarTheme: const AppBarTheme(
              backgroundColor: navy,
              foregroundColor: Colors.white,
              elevation: 0,
              scrolledUnderElevation: 0,
              titleTextStyle: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            cardTheme: CardTheme(
              color: panelNavy,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Color(0xff1b355e)),
              ),
            ),
            navigationBarTheme: NavigationBarThemeData(
              height: 72,
              elevation: 0,
              backgroundColor: const Color(0xff08172d),
              indicatorColor: store.themeColor.withOpacity(.22),
              surfaceTintColor: Colors.transparent,
              labelTextStyle: WidgetStateProperty.resolveWith(
                (states) => TextStyle(
                  color: states.contains(WidgetState.selected)
                      ? store.themeColor
                      : Colors.white60,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              iconTheme: WidgetStateProperty.resolveWith(
                (states) => IconThemeData(
                  color: states.contains(WidgetState.selected)
                      ? store.themeColor
                      : Colors.white60,
                ),
              ),
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: const Color(0xff0b1b34),
              labelStyle: const TextStyle(color: Color(0xffd1def1)),
              hintStyle: const TextStyle(color: Color(0xffa9bad3)),
              prefixIconColor: const Color(0xffd1def1),
              suffixIconColor: const Color(0xffd1def1),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xff365071)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: store.themeColor, width: 1.6),
              ),
            ),
            useMaterial3: true,
          ),
          home: ProfileSetupGate(store: store, child: AppLockGate(security: security, store: store, child: HomePage(store: store, security: security))),
        ),
      );
}

class ProfileSetupGate extends StatefulWidget {
  const ProfileSetupGate({super.key, required this.store, required this.child});
  final MoneyStore store;
  final Widget child;

  @override
  State<ProfileSetupGate> createState() => _ProfileSetupGateState();
}

class _ProfileSetupGateState extends State<ProfileSetupGate> {
  final _nameController = TextEditingController();
  final _nicknameController = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _nicknameController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final name = _nameController.text.trim();
    final nickname = _nicknameController.text.trim();
    if (name.isEmpty || nickname.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your name and a nickname to continue.')),
      );
      return;
    }
    setState(() => _saving = true);
    await widget.store.saveProfile(name, nickname);
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.store.nickname.trim().isNotEmpty) {
      return widget.child;
    }
    return Scaffold(
      backgroundColor: navy,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(26),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.account_balance_wallet_rounded,
                      color: accentBlue, size: 58),
                  const SizedBox(height: 20),
                  Text(greetingForNow(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: accentBlue, fontSize: 18,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  const Text('Welcome to Pocket Money',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 25,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  const Text('Let’s set up your profile before you get started.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 28),
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Your name',
                      hintText: 'Enter your full name',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _nicknameController,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 20,
                    decoration: const InputDecoration(
                      labelText: 'Choose a nickname',
                      hintText: 'How should the app greet you?',
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: _saving ? null : _saveProfile,
                    child: Text(_saving ? 'Saving…' : 'Save and continue'),
                  ),
                  const SizedBox(height: 12),
                  const Text('Your profile stays on this device.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white54, fontSize: 12)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.store, required this.security});
  final MoneyStore store;
  final AppSecurity security;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  int tab = 0;
  String? moreItem;
  int reportRange = 0;
  DateTimeRange? customReportRange;
  bool rateCheckInProgress = false;
  bool _rateAutoChecked = false;
  String? liveRateMessage;
  final AppUpdateService _updates = AppUpdateService();
  final ReminderNotificationService _reminders = ReminderNotificationService();
  bool _reminderPermissionGranted = true;
  Timer? _updateCheckTimer;
  late DateTime selectedDay;
  late DateTime selectedMonth;
  final budgetController = TextEditingController();
  final exchangeAmountController = TextEditingController();
  final exchangeRateController = TextEditingController();
  final remittanceSarController = TextEditingController();
  final remittanceFeeController = TextEditingController(text: '0');
  final remittanceNoteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeUpdates();
    _initializeReminders();
    _updateCheckTimer = Timer.periodic(const Duration(hours: 12), (_) {
      _updates.checkForUpdates();
    });
    selectedDay = DateTime.now();
    selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
    budgetController.text =
        widget.store.budget == 0 ? '' : widget.store.budget.toStringAsFixed(0);
    exchangeRateController.text = widget.store.rate.toStringAsFixed(2);
  }

  Future<void> _initializeReminders() async {
    try {
      _reminderPermissionGranted = await _reminders.initialize();
      await _syncBillReminders();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _reminderPermissionGranted = false);
    }
  }

  Future<void> _syncBillReminders() async {
    await _reminders.syncBills([
      for (final bill in widget.store.bills)
        {
          'id': bill.id,
          'name': bill.name,
          'amount': bill.amount,
          'day': bill.day,
          'hour': bill.hour,
          'minute': bill.minute,
          'startDate': bill.startDate.isEmpty ? dayKey(DateTime.now()) : bill.startDate,
        },
    ]);
  }

  Future<void> _deleteBillReminder(RecurringBill bill) async {
    await widget.store.deleteBill(bill);
    await _syncBillReminders();
    if (mounted) _message('Bill reminder deleted.');
  }

  Future<void> _initializeUpdates() async {
    try {
      await _updates.initialize();
      await _updates.checkForUpdates();
    } catch (_) {
      // Update checks must never prevent normal offline app use.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _updates.checkForUpdates();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _updateCheckTimer?.cancel();
    _updates.dispose();
    budgetController.dispose();
    exchangeAmountController.dispose();
    exchangeRateController.dispose();
    remittanceSarController.dispose();
    remittanceFeeController.dispose();
    remittanceNoteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = tab == 0
        ? '${greetingForNow()}, ${widget.store.nickname}'
        : tab == 1
            ? 'Transactions'
            : tab == 2
                ? 'Monthly Budget'
                : tab == 3
                    ? 'Reports & Analytics'
                    : moreItem ?? 'More';
    final pages = [
      _dashboardPage(),
      _todayPage(),
      _monthPage(),
      _reportsPage(),
      _morePage(),
    ];
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xff073b91), Color(0xff0869dc)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        title: Text(title),
        leading: tab == 4 && moreItem != null
            ? IconButton(
                tooltip: 'Back to menu',
                onPressed: () => setState(() => moreItem = null),
                icon: const Icon(Icons.arrow_back),
              )
            : null,
        actions: [
          if (tab == 0 || tab == 1)
            IconButton(
              tooltip: 'Add transaction',
              onPressed: () => _entryDialog(),
              icon: const Icon(Icons.add_circle_outline),
            ),
          if (tab == 0)
            IconButton(
              tooltip: 'Settings',
              onPressed: () => _selectMore('Settings'),
              icon: const Icon(Icons.settings_outlined),
            ),
        ],
      ),
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (index) => setState(() {
          tab = index;
          if (index != 4) moreItem = null;
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Transactions',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            selectedIcon: Icon(Icons.pie_chart),
            label: 'Budget',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Reports',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view),
            label: 'More',
          ),
        ],
      ),
    );
  }

  Widget _dashboardPage() {
    final key = monthKey(DateTime.now());
    final current = widget.store.entries
        .where((entry) => entry.date.startsWith(key))
        .toList()
      ..sort((a, b) => b.id.compareTo(a.id));
    final income = current
        .where((entry) => entry.income)
        .fold<double>(0, (total, entry) => total + entry.amount);
    final expenses = current
        .where((entry) => !entry.income)
        .fold<double>(0, (total, entry) => total + entry.amount);
    final savings =
        widget.store.goals.fold<double>(0, (total, goal) => total + goal.saved);
    final balance = income - expenses + savings;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _balanceCard(balance, income, expenses),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _summaryCard(
                title: 'Income',
                amount: income,
                icon: Icons.arrow_downward_rounded,
                color: accentGreen,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _summaryCard(
                title: 'Expenses',
                amount: expenses,
                icon: Icons.arrow_upward_rounded,
                color: const Color(0xfff25268),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _dashboardActionCard(
          icon: Icons.savings_outlined,
          title: 'Savings',
          amount: money(savings),
          detail: widget.store.goals.isEmpty
              ? 'Add a goal and start growing your savings'
              : '${widget.store.goals.length} active goal${widget.store.goals.length == 1 ? '' : 's'}',
          color: const Color(0xffffb648),
          onTap: () => _selectMore('Goals'),
        ),
        const SizedBox(height: 20),
        _dashboardSectionTitle('Income & expense trend', trailing: 'Last 6 months'),
        const SizedBox(height: 10),
        _trendCard(),
        const SizedBox(height: 18),
        _dashboardSectionTitle('Spending breakdown'),
        const SizedBox(height: 10),
        _expensePieCard(),
        if (widget.store.goals.isNotEmpty) ...[
          const SizedBox(height: 18),
          _dashboardSectionTitle('Your savings goals', trailing: 'View all ›', onTap: () => _selectMore('Goals')),
          const SizedBox(height: 8),
          for (final goal in widget.store.goals) _goalProgressCard(goal),
        ],
        const SizedBox(height: 20),
        _dashboardSectionTitle(
          'Recent Transactions',
          trailing: 'View All ›',
          onTap: () => setState(() => tab = 1),
        ),
        const SizedBox(height: 8),
        if (current.isEmpty)
          _darkMessageCard(
              'No transactions yet. Tap + to add your first entry.')
        else
          for (final entry in current.take(5)) _dashboardTransaction(entry),
      ],
    );
  }

  Widget _balanceCard(double balance, double income, double expenses) =>
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xff1268eb), Color(0xff0a45b7)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: widget.store.themeColor.withOpacity(.22),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total Balance',
                      style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 8),
                  Text(
                    money(balance),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${income - expenses >= 0 ? '+' : ''}${money(income - expenses)} this month',
                    style: const TextStyle(
                      color: Color(0xff76efb5),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.account_balance_wallet,
                size: 62, color: Color(0xffffc34f)),
          ],
        ),
      );

  Widget _summaryCard({
    required String title,
    required double amount,
    required IconData icon,
    required Color color,
  }) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: widget.store.darkMode
              ? const Color(0xff18304f)
              : const Color(0xffedf3ff),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: widget.store.darkMode
                ? const Color(0xff254268)
                : const Color(0xffdde7fa),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withOpacity(.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: widget.store.darkMode
                          ? Colors.white70
                          : const Color(0xff667085),
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      money(amount),
                      style: TextStyle(
                        color: widget.store.darkMode
                            ? Colors.white
                            : const Color(0xff14213d),
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _dashboardActionCard({
    required IconData icon,
    required String title,
    required String amount,
    required String detail,
    required Color color,
    required VoidCallback onTap,
  }) =>
      Material(
        color: widget.store.darkMode
            ? const Color(0xff18304f)
            : const Color(0xffedf3ff),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(icon, color: color, size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: TextStyle(
                            color: widget.store.darkMode
                                ? Colors.white
                                : const Color(0xff14213d),
                            fontWeight: FontWeight.w700,
                          )),
                      Text(amount,
                          style: TextStyle(
                              color: widget.store.darkMode
                                  ? Colors.white
                                  : const Color(0xff14213d),
                              fontWeight: FontWeight.w800,
                              fontSize: 18)),
                      Text(detail,
                          style: TextStyle(
                            color: widget.store.darkMode
                                ? Colors.white70
                                : const Color(0xff667085),
                            fontSize: 12,
                          )),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: widget.store.darkMode
                      ? Colors.white70
                      : const Color(0xff14213d),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _dashboardSectionTitle(
    String title, {
    String? trailing,
    VoidCallback? onTap,
  }) =>
      Row(
        children: [
          Expanded(
            child: Text(title,
                style: TextStyle(
                    color: widget.store.darkMode
                        ? Colors.white
                        : const Color(0xff14213d),
                    fontSize: 17,
                    fontWeight: FontWeight.w700)),
          ),
          if (trailing != null)
            GestureDetector(
              onTap: onTap,
              child: Text(trailing,
                  style: TextStyle(
                    color: widget.store.themeColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  )),
            ),
        ],
      );


  Widget _expensePieCard() {
    final totals = widget.store.monthCategoryTotals(DateTime.now());
    final sorted = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    const colors = <Color>[accentBlue, expenseOrange, accentGreen, Color(0xff9a70ff), Color(0xffef5da8), Color(0xff16a6b8), Color(0xff64748b), Color(0xffd97706), Color(0xff4f46e5), Color(0xff0f9d58)];
    final total = sorted.fold<double>(0, (sum, item) => sum + item.value);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: widget.store.darkMode ? panelNavy : Colors.white, borderRadius: BorderRadius.circular(20), border: widget.store.darkMode ? null : Border.all(color: const Color(0xffe7ebf3))),
      child: total <= 0
        ? Text('Add an expense to see where your money goes.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))
        : Row(children: [
            SizedBox(width: 142, height: 142, child: Stack(alignment: Alignment.center, children: [
              CustomPaint(size: const Size.square(142), painter: _ExpensePiePainter(values: sorted.map((item) => item.value).toList(), colors: colors)),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text('Spent', style: TextStyle(color: widget.store.darkMode ? Colors.white70 : const Color(0xff667085), fontSize: 12)),
                Text(money(total), style: TextStyle(color: widget.store.darkMode ? Colors.white : const Color(0xff17243b), fontWeight: FontWeight.w800, fontSize: 15)),
              ]),
            ])),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < sorted.take(5).length; i++)
                Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [
                  Container(width: 9, height: 9, decoration: BoxDecoration(color: colors[i % colors.length], shape: BoxShape.circle)),
                  const SizedBox(width: 7),
                  Expanded(child: Text(sorted[i].key, overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 12))),
                  Text('${(sorted[i].value / total * 100).round()}%', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11, fontWeight: FontWeight.w600)),
                ])),
            ])),
          ]),
    );
  }

  Widget _goalProgressCard(SavingGoal goal) {
    final progress = goal.target > 0 ? (goal.saved / goal.target).clamp(0, 1).toDouble() : 0.0;
    return Card(margin: const EdgeInsets.only(bottom: 8), child: InkWell(
      borderRadius: BorderRadius.circular(16), onTap: () => _selectMore('Goals'),
      child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
        SizedBox(width: 54, height: 54, child: Stack(fit: StackFit.expand, children: [
          CircularProgressIndicator(value: progress, strokeWidth: 6, backgroundColor: widget.store.darkMode ? const Color(0xff30435f) : const Color(0xffe6edf8), color: widget.store.themeColor),
          Center(child: Text('${(progress * 100).round()}%', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 11, fontWeight: FontWeight.w700))),
        ])),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(goal.name, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text('${money(goal.saved)} saved of ${money(goal.target)}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
        ])),
        Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.onSurfaceVariant),
      ]))),
    );
  }

  Widget _trendCard() {
    final months = List.generate(
      6,
      (index) =>
          DateTime(DateTime.now().year, DateTime.now().month - 5 + index),
    );
    final values = months.map((month) {
      final entries = widget.store.entries.where(
        (entry) => entry.date.startsWith(monthKey(month)),
      );
      final income = entries
          .where((entry) => entry.income)
          .fold<double>(0, (total, entry) => total + entry.amount);
      final expenses = entries
          .where((entry) => !entry.income)
          .fold<double>(0, (total, entry) => total + entry.amount);
      return (month, income, expenses);
    }).toList();
    final maximum = values.fold<double>(
      1,
      (maxValue, item) =>
          [maxValue, item.$2, item.$3].reduce((a, b) => a > b ? a : b),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
      decoration: BoxDecoration(
        color: widget.store.darkMode
            ? panelNavy
            : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: widget.store.darkMode
            ? null
            : Border.all(color: const Color(0xffe7ebf3)),
        boxShadow: widget.store.darkMode
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0f1d2b4f),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Column(
        children: [
          SizedBox(
            height: 116,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final item in values)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _trendBar(
                                  item.$2, maximum, widget.store.themeColor),
                              const SizedBox(width: 3),
                              _trendBar(item.$3, maximum, expenseOrange),
                            ],
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _monthName(item.$1.month).substring(0, 3),
                          style: TextStyle(
                            color: widget.store.darkMode
                                ? Colors.white60
                                : const Color(0xff7c879f),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _LegendDot(color: widget.store.themeColor, label: 'Income'),
              const SizedBox(width: 18),
              const _LegendDot(color: expenseOrange, label: 'Expenses'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _trendBar(double amount, double maximum, Color color) => Container(
        width: 10,
        height:
            amount == 0 ? 2 : (amount / maximum * 78).clamp(4, 78).toDouble(),
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
        ),
      );

  Widget _dashboardTransaction(LedgerEntry entry) {
    final category = categories[entry.category];
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      decoration: BoxDecoration(
        color: widget.store.darkMode ? panelNavy : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: widget.store.darkMode
            ? null
            : Border.all(color: const Color(0xffe7ebf3)),
      ),
      child: ListTile(
        dense: true,
        leading: CircleAvatar(
          backgroundColor: entry.income
              ? accentGreen.withOpacity(.15)
              : expenseOrange.withOpacity(.15),
          child: Text(category?.$1 ?? '🧾'),
        ),
        title: Text(
          entry.category,
          style: TextStyle(
            color: widget.store.darkMode
                ? Colors.white
                : const Color(0xff14213d),
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          entry.note.isEmpty ? 'Today' : entry.note,
          style: TextStyle(
            color: widget.store.darkMode
                ? Colors.white54
                : const Color(0xff7c879f),
          ),
        ),
        trailing: Text(
          '${entry.income ? '+' : '-'}${money(entry.amount)}',
          style: TextStyle(
            color: entry.income ? accentGreen : const Color(0xffff7384),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _darkMessageCard(String message) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: widget.store.darkMode ? panelNavy : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: widget.store.darkMode
              ? null
              : Border.all(color: const Color(0xffe7ebf3)),
        ),
        child: Text(
          message,
          style: TextStyle(
            color: widget.store.darkMode
                ? Colors.white70
                : const Color(0xff667085),
          ),
        ),
      );

  Widget _reportsPage() {
    final now = DateTime.now();
    final isYearly = reportRange == 1;
    final targetYear = selectedMonth.year;
    final rangeEntries = widget.store.entries.where((entry) {
      final date = DateTime.tryParse(entry.date);
      if (date == null) return false;
      if (reportRange == 2 && customReportRange != null) {
        final start = customReportRange!.start;
        final end = customReportRange!.end;
        return !date.isBefore(DateTime(start.year, start.month, start.day)) &&
            !date.isAfter(DateTime(end.year, end.month, end.day));
      }
      return isYearly
          ? date.year == targetYear
          : entry.date.startsWith(monthKey(selectedMonth));
    }).toList();
    final income = rangeEntries
        .where((entry) => entry.income)
        .fold<double>(0, (total, entry) => total + entry.amount);
    final expenses = rangeEntries
        .where((entry) => !entry.income)
        .fold<double>(0, (total, entry) => total + entry.amount);
    final categoriesSpent = <String, double>{};
    for (final entry in rangeEntries.where((item) => !item.income)) {
      categoriesSpent.update(entry.category, (value) => value + entry.amount,
          ifAbsent: () => entry.amount);
    }
    final sortedCategories = categoriesSpent.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text('Understand your cash flow at a glance.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
        const SizedBox(height: 10),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Monthly')),
            ButtonSegment(value: 1, label: Text('Yearly')),
            ButtonSegment(value: 2, label: Text('Custom')),
          ],
          selected: {reportRange},
          onSelectionChanged: (value) {
            setState(() {
              reportRange = value.first;
              if (reportRange == 2) {
                selectedMonth = DateTime(now.year, now.month);
              }
            });
            if (value.first == 2) _chooseReportRange();
          },
        ),
        const SizedBox(height: 12),
        if (reportRange == 2)
          OutlinedButton.icon(
            onPressed: _chooseReportRange,
            icon: const Icon(Icons.date_range),
            label: Text(customReportRange == null
                ? 'Choose date range'
                : '${_shortDate(customReportRange!.start)} – ${_shortDate(customReportRange!.end)}'),
          )
        else
          _monthSelector(
            onPrevious: () => _shiftMonth(-1),
            onNext: () => _shiftMonth(1),
            label: isYearly
                ? '$targetYear'
                : '${_monthName(selectedMonth.month)} ${selectedMonth.year}',
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _reportSummary(
                  'Income', income, accentGreen, Icons.south_west),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _reportSummary(
                  'Expense', expenses, expenseOrange, Icons.north_east),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _sectionCard(
          context,
          title: 'Income vs expenses',
          child: SizedBox(
            height: 170,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _reportBar('Income', income, income, expenses, accentGreen),
                _reportBar(
                    'Expenses', expenses, income, expenses, expenseOrange),
              ],
            ),
          ),
        ),
        _sectionCard(
          context,
          title: 'Top Categories',
          child: sortedCategories.isEmpty
              ? const Text('No expenses to report for this period.')
              : Column(
                  children: [
                    for (final item in sortedCategories)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(
                          children: [
                            Expanded(child: Text(item.key)),
                            SizedBox(
                              width: 100,
                              child: LinearProgressIndicator(
                                value: expenses > 0
                                    ? (item.value / expenses)
                                        .clamp(0, 1)
                                        .toDouble()
                                    : 0,
                                color: widget.store.themeColor,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${(item.value / expenses * 100).round()}%',
                              style: TextStyle(color: widget.store.darkMode ? Colors.white70 : const Color(0xff52627a)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xffc7f5e2),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              const Icon(Icons.trending_up, color: Color(0xff09975e)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Net Savings',
                        style: TextStyle(color: Color(0xff176c50))),
                    Text(money(income - expenses),
                        style: const TextStyle(
                            color: Color(0xff083c2c),
                            fontSize: 22,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reportSummary(
    String label,
    double amount,
    Color color,
    IconData icon,
  ) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: panelNavy,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(color: Colors.white70)),
            Text(money(amount),
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18)),
          ],
        ),
      );

  Widget _reportBar(
    String label,
    double value,
    double income,
    double expenses,
    Color color,
  ) {
    final maximum = [income, expenses, 1.0].reduce((a, b) => a > b ? a : b);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(money(value), style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Container(
          width: 64,
          height: (value / maximum * 110).clamp(4, 110).toDouble(),
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _monthSelector({
    required VoidCallback onPrevious,
    required VoidCallback onNext,
    required String label,
  }) =>
      Container(
        decoration: BoxDecoration(
          color: panelNavy,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
                onPressed: onPrevious, icon: const Icon(Icons.chevron_left)),
            Text(label,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
            IconButton(
                onPressed: onNext, icon: const Icon(Icons.chevron_right)),
          ],
        ),
      );

  Widget _morePage() {
    if (moreItem == 'Goals') {
      return _planPage();
    }
    if (moreItem == 'Debt Tracker') {
      return _debtPage();
    }
    if (moreItem == 'Currency Exchange') {
      return _exchangePage();
    }
    if (moreItem == 'Gold Rates') {
      return const GoldPricePage();
    }
    if (moreItem == 'Calculators') {
      return _calculatorPage();
    }
    if (moreItem == 'Settings') {
      return _settingsPage();
    }
    if (moreItem == 'App Lock') {
      return SecuritySettingsPage(security: widget.security);
    }
    if (moreItem == 'Backup & Restore') {
      return _backupPage();
    }
    if (moreItem == 'Reminder') {
      return _reminderPage();
    }
    if (moreItem == 'Font Size') {
      return _fontSizePage();
    }
    if (moreItem == 'UI Themes') {
      return _uiThemesPage();
    }

    final menu = [
      (
        'Goals',
        'Set savings targets and track contributions',
        Icons.flag_outlined,
        accentGreen,
      ),
      (
        'Calculators',
        'SIP, loan EMI, interest and savings tools',
        Icons.calculate_outlined,
        const Color(0xffa486ff),
      ),
      (
        'Currency Exchange',
        'Convert SAR and INR; save remittance history',
        Icons.currency_exchange,
        widget.store.themeColor,
      ),
      (
        'Gold Rates',
        'Live 24K and 22K gold prices in SAR and INR',
        Icons.monetization_on_outlined,
        const Color(0xffd6a63a),
      ),
      (
        'Debt Tracker',
        'Track money you owe and money owed to you',
        Icons.handshake_outlined,
        expenseOrange,
      ),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('More tools', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('Calculators and currency exchange for everyday planning.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 16),
        for (final item in menu)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              leading: CircleAvatar(
                backgroundColor: item.$4.withOpacity(.16),
                child: Icon(item.$3, color: item.$4),
              ),
              title: Text(item.$1, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w700)),
               subtitle: Text(item.$2, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
               trailing: const Icon(Icons.chevron_right),
               onTap: () => _selectMore(item.$1),
            ),
          ),
      ],
    );
  }

  Widget _calculatorPage() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Plan with clear numbers', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('Choose a calculator to estimate returns, monthly payments, interest or your savings timeline.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 14),
          for (final item in [
            (
              'SIP Calculator',
              Icons.stacked_line_chart,
              const Color(0xff12cf79)
            ),
            (
              'Loan EMI Calculator',
              Icons.account_balance,
              widget.store.themeColor
            ),
            ('Interest Calculator', Icons.percent, const Color(0xffa486ff)),
            ('Savings Calculator', Icons.savings, expenseOrange),
          ])
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: item.$3.withOpacity(.16),
                  child: Icon(item.$2, color: item.$3),
                ),
                title: Text(item.$1, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w700)),
                subtitle: Text(_calculatorDescription(item.$1), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _calculatorDialog(item.$1),
              ),
            ),
        ],
      );

  Widget _updateSettingsCard() => AnimatedBuilder(
        animation: _updates,
        builder: (context, _) {
          final hasUpdate = _updates.updateAvailable;
          final status = _updates.checking
              ? 'Checking for updates…'
              : hasUpdate
                  ? 'Version ${_updates.latestVersion} is available'
                  : _updates.latestVersion == null
                      ? 'Check for the latest version'
                      : 'You are using the latest version';
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      hasUpdate ? Icons.system_update_alt : Icons.system_update,
                      color: hasUpdate ? accentGreen : null,
                    ),
                    title: const Text('App updates'),
                    subtitle: Text('Installed: ${_updates.currentVersion}  •  $status'),
                  ),
                  if (_updates.releaseNotes != null &&
                      _updates.releaseNotes!.isNotEmpty &&
                      hasUpdate)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        _updates.releaseNotes!,
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                  if (_updates.error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        _updates.error!,
                        style: const TextStyle(color: Colors.orangeAccent),
                      ),
                    ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _updates.checking
                            ? null
                            : () => _updates.checkForUpdates(),
                        icon: _updates.checking
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh),
                        label: const Text('Check now'),
                      ),
                      if (hasUpdate && _updates.apkUrl != null)
                        FilledButton.icon(
                          onPressed: _updates.downloading
                              ? null
                              : _updates.downloadAndInstall,
                          icon: _updates.downloading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.download),
                          label: Text(_updates.downloading
                              ? 'Downloading…'
                              : 'Download & Install'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _settingsPage() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Preferences',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.backup_outlined),
              title: const Text('Backup & Restore'),
              subtitle: const Text('Copy data or restore from a backup'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _selectMore('Backup & Restore'),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Profile'),
              subtitle: Text('${widget.store.userName} · ${widget.store.nickname}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _profileDialog,
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('App Lock'),
              subtitle: const Text('Protect access with PIN and biometrics'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _selectMore('App Lock'),
            ),
          ),
          _updateSettingsCard(),
          Card(
            child: ListTile(
              leading: const Icon(Icons.notifications_none),
              title: const Text('Reminder'),
              subtitle: const Text('View and manage recurring bill due dates'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _selectMore('Reminder'),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.text_fields),
              title: const Text('Font Size'),
              subtitle: const Text('Choose a comfortable reading size'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _selectMore('Font Size'),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('UI Themes'),
              subtitle: const Text('Choose an accent color and dark mode'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _selectMore('UI Themes'),
            ),
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.lock_outline),
              title: Text('Private by default'),
              subtitle:
                  Text('Your finance data is stored locally on this device.'),
            ),
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Pocket Money'),
              subtitle: Text('Offline-first personal finance tracker'),
            ),
          ),
        ],
      );

  Future<void> _profileDialog() async {
    final name = TextEditingController(text: widget.store.userName);
    final nickname = TextEditingController(text: widget.store.nickname);
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Your name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nickname,
              textCapitalization: TextCapitalization.words,
              maxLength: 20,
              decoration: const InputDecoration(labelText: 'Nickname'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isNotEmpty &&
                  nickname.text.trim().isNotEmpty) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true) {
      await widget.store.saveProfile(name.text, nickname.text);
      if (mounted) _message('Profile updated.');
    }
    name.dispose();
    nickname.dispose();
  }

  Widget _reminderPage() {
    final bills = [...widget.store.bills]
      ..sort((first, second) => first.day.compareTo(second.day));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Recurring Bill Reminders', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('Monthly bill notifications use the date and time selected for each bill.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        if (!_reminderPermissionGranted)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Allow Pocket Money notifications in Android Settings to receive bill alerts.', style: TextStyle(color: Colors.orange)),
          ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _billDialog,
          icon: const Icon(Icons.add),
          label: const Text('Add bill reminder'),
        ),
        const SizedBox(height: 12),
        if (bills.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.event_available_outlined),
              title: Text('No bill reminders yet'),
              subtitle: Text('Add a bill to keep its monthly due date here.'),
            ),
          )
        else
          for (final bill in bills)
            Card(
              child: ListTile(
                leading: const Icon(Icons.event_repeat),
                title: Text(bill.name),
                subtitle: Text('From ${_shortDate(DateTime.tryParse(bill.startDate) ?? DateTime(DateTime.now().year, DateTime.now().month, bill.day))} · monthly at ${TimeOfDay(hour: bill.hour, minute: bill.minute).format(context)}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(money(bill.amount)),
                    IconButton(
                      tooltip: 'Delete bill reminder',
                      onPressed: () => _deleteBillReminder(bill),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _fontSizePage() {
    final sizeLabel = switch (widget.store.fontScale) {
      < .95 => 'Small',
      < 1.1 => 'Default',
      < 1.25 => 'Large',
      _ => 'Extra large',
    };
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Font Size', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: [
              ListTile(
                title: const Text('Text size'),
                subtitle: Text(sizeLabel),
                trailing: Text('${(widget.store.fontScale * 100).round()}%'),
              ),
              Slider(
                value: widget.store.fontScale,
                min: .85,
                max: 1.3,
                divisions: 3,
                label: sizeLabel,
                onChanged: widget.store.setFontScale,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Preview text',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
      ],
    );
  }

  Widget _uiThemesPage() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('UI Themes', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Card(
            child: SwitchListTile(
              secondary: Icon(
                widget.store.darkMode
                    ? Icons.dark_mode_outlined
                    : Icons.light_mode_outlined,
              ),
              title: const Text('Dark appearance'),
              subtitle: const Text('Use the midnight navy interface'),
              value: widget.store.darkMode,
              onChanged: widget.store.setDarkMode,
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Accent color',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
          for (final entry in uiThemes.entries)
            Card(
              child: RadioListTile<String>(
                value: entry.key,
                groupValue: widget.store.uiTheme,
                onChanged: (value) {
                  if (value != null) widget.store.setUiTheme(value);
                },
                secondary: CircleAvatar(
                  radius: 12,
                  backgroundColor: entry.value.$2,
                ),
                title: Text(entry.value.$1),
              ),
            ),
        ],
      );

  Widget _backupPage() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Your entries stay on this device. Copy a backup before moving to another phone.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _backupDialog,
            icon: const Icon(Icons.backup_outlined),
            label: const Text('Open Backup & Restore'),
          ),
        ],
      );

  void _selectMore(String item) {
    setState(() {
      tab = 4;
      moreItem = item;
    });
  }

  Color _categoryBudgetColor(String category) {
    final limit = widget.store.categoryBudgets[category] ?? 0;
    if (limit <= 0) return widget.store.themeColor;
    final spent =
        widget.store.monthCategoryTotals(selectedMonth)[category] ?? 0;
    final ratio = spent / limit;
    if (ratio > 1) return const Color(0xfff25268);
    if (ratio >= .8) return expenseOrange;
    return accentGreen;
  }

  Future<void> _categoryBudgetDialog(String category, double existing) async {
    final controller = TextEditingController(
      text: existing > 0 ? existing.toStringAsFixed(0) : '',
    );
    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$category budget limit'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Monthly limit (₹)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 0),
            child: const Text('Remove limit'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final amount = double.tryParse(controller.text);
              if (amount != null && amount > 0) {
                Navigator.pop(context, amount);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result != null) {
      await widget.store.saveCategoryBudget(category, result);
    }
    controller.dispose();
  }

  String _calculatorDescription(String name) {
    if (name.startsWith('SIP')) {
      return 'Estimate how monthly investing may grow over time.';
    }
    if (name.startsWith('Loan')) {
      return 'Estimate your monthly EMI from loan amount and interest.';
    }
    if (name.startsWith('Interest')) {
      return 'Calculate simple interest on a principal amount.';
    }
    return 'Estimate how long it may take to reach a savings target.';
  }

  Future<void> _calculatorDialog(String name) async {
    final controllers = List.generate(3, (_) => TextEditingController());
    final isSip = name.startsWith('SIP');
    final isLoan = name.startsWith('Loan');
    final isInterest = name.startsWith('Interest');
    final isSavings = !isSip && !isLoan && !isInterest;
    final labels = isSip
        ? ['Monthly investment (₹)', 'Annual return (%)', 'Months']
        : isLoan
            ? ['Loan amount (₹)', 'Annual interest (%)', 'Months']
            : isInterest
                ? ['Principal (₹)', 'Annual interest (%)', 'Years']
                : [
                    'Savings target (₹)',
                    'Monthly saving (₹)',
                    'Annual return (%)'
                  ];
    String? result;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: Text(name),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_calculatorDescription(name), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                const SizedBox(height: 12),
                for (var index = 0; index < labels.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TextField(
                      controller: controllers[index],
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: labels[index], border: const OutlineInputBorder()),
                    ),
                  ),
                if (result != null)
                  Container(width: double.infinity, margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: accentGreen.withOpacity(.12), borderRadius: BorderRadius.circular(14)),
                    child: Text(result!, style: const TextStyle(color: Color(0xff087b4b), fontSize: 16, fontWeight: FontWeight.w800))),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () {
                final first = double.tryParse(controllers[0].text);
                final second = double.tryParse(controllers[1].text);
                final third = double.tryParse(controllers[2].text);
                if (first == null ||
                    second == null ||
                    third == null ||
                    first <= 0 ||
                    second < (isSavings ? 0.000001 : 0) ||
                    third <= 0) {
                  refresh(() => result = 'Enter positive values to calculate.');
                  return;
                }
                var total = 0.0;
                String label;
                if (isSip) {
                  final months = third.round().clamp(1, 1200);
                  final monthlyRate = second / 1200;
                  total = monthlyRate == 0
                      ? first * months
                      : first *
                          ((pow(1 + monthlyRate, months) - 1) / monthlyRate) *
                          (1 + monthlyRate);
                  label = 'Estimated value: ${money(total)}';
                } else if (isLoan) {
                  final months = third.round().clamp(1, 600);
                  final monthlyRate = second / 1200;
                  total = monthlyRate == 0
                      ? first / months
                      : first *
                          monthlyRate *
                          pow(1 + monthlyRate, months) /
                          (pow(1 + monthlyRate, months) - 1);
                  label = 'Estimated monthly EMI: ${money(total)}';
                } else if (isInterest) {
                  total = first * second * third / 100;
                  label = 'Simple interest: ${money(total)}';
                } else {
                  final monthlyRate = third / 1200;
                  final months = monthlyRate == 0
                      ? (first / second).ceil()
                      : (log(1 + first * monthlyRate / second) /
                              log(1 + monthlyRate))
                          .ceil();
                  label = 'Time to goal: $months months';
                }
                refresh(() => result = label);
              },
              child: const Text('Calculate'),
            ),
          ],
        ),
      ),
    );
    for (final controller in controllers) {
      controller.dispose();
    }
  }

  Widget _todayPage() {
    final key = dayKey(selectedDay);
    final entries = widget.store.entries
        .where((entry) => entry.date == key)
        .toList()
      ..sort((a, b) => b.id.compareTo(a.id));
    final spent = entries
        .where((entry) => !entry.income)
        .fold<double>(0, (sum, entry) => sum + entry.amount);
    final income = entries
        .where((entry) => entry.income)
        .fold<double>(0, (sum, entry) => sum + entry.amount);
    final monthlySpent = widget.store.entries
        .where(
          (entry) =>
              entry.date.startsWith(monthKey(selectedDay)) && !entry.income,
        )
        .fold<double>(0, (sum, entry) => sum + entry.amount);
    return ListView(
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        _hero(
          context,
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () => setState(
                      () => selectedDay = selectedDay.subtract(
                        const Duration(days: 1),
                      ),
                    ),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text(
                    selectedDay.year == DateTime.now().year &&
                            selectedDay.month == DateTime.now().month &&
                            selectedDay.day == DateTime.now().day
                        ? 'Today, ${selectedDay.day} ${_monthName(selectedDay.month)} ${selectedDay.year}'
                        : '${selectedDay.day} ${_monthName(selectedDay.month)} ${selectedDay.year}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  IconButton(
                    onPressed: () => setState(
                      () => selectedDay = selectedDay.add(
                        const Duration(days: 1),
                      ),
                    ),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              Text(
                money(spent),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              Text(
                'SAR ${(spent / widget.store.rate).toStringAsFixed(2)}',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _heroStat('This month', money(monthlySpent)),
                  _heroStat('Income', money(income)),
                  _heroStat('Entries', '${entries.length}'),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: FilledButton.icon(
            onPressed: () => _entryDialog(),
            icon: const Icon(Icons.add),
            label: const Text('Add entry'),
          ),
        ),
        if (entries.isEmpty)
          const _EmptyCard(
            icon: Icons.receipt_long,
            title: 'Nothing recorded for this day',
          ),
        for (final entry in entries)
          _entryTile(entry, onEdit: () => _entryDialog(existing: entry)),
      ],
    );
  }

  Widget _monthPage() {
    final key = monthKey(selectedMonth);
    final entries = widget.store.entries.where(
      (entry) => entry.date.startsWith(key),
    );
    final expenses = entries
        .where((entry) => !entry.income)
        .fold<double>(0, (sum, entry) => sum + entry.amount);
    final income = entries
        .where((entry) => entry.income)
        .fold<double>(0, (sum, entry) => sum + entry.amount);
    final totals = widget.store.monthCategoryTotals(selectedMonth);
    final categoryEntries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ListView(
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        _hero(
          context,
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () => _shiftMonth(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text(
                    '${_monthName(selectedMonth.month)} ${selectedMonth.year}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  IconButton(
                    onPressed: () => _shiftMonth(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              Text(
                money(expenses),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _heroStat('Income', money(income)),
                  _heroStat('Expense', money(expenses)),
                  _heroStat('Balance', money(income - expenses)),
                ],
              ),
            ],
          ),
        ),
        _sectionCard(
          context,
          title: 'Monthly budget limit',
          trailing: IconButton(tooltip: 'Save monthly limit', onPressed: () => _updateBudget(budgetController.text), icon: const Icon(Icons.save_outlined)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: budgetController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: false),
                decoration: const InputDecoration(labelText: 'Monthly spending limit (₹)', helperText: 'Set the maximum amount you plan to spend this month.', prefixIcon: Icon(Icons.savings_outlined)),
                onSubmitted: (value) => _updateBudget(value)),
              const SizedBox(height: 8),
              SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () => _updateBudget(budgetController.text), icon: const Icon(Icons.check_circle_outline), label: const Text('Save budget limit'))),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: widget.store.budget > 0
                    ? (expenses / widget.store.budget).clamp(0, 1).toDouble()
                    : 0,
                color: widget.store.budget > 0 && expenses > widget.store.budget
                    ? Theme.of(context).colorScheme.error
                    : null,
              ),
              const SizedBox(height: 6),
              Text(
                widget.store.budget <= 0
                    ? 'Set a budget to track monthly spending.'
                    : expenses > widget.store.budget
                        ? '${money(expenses - widget.store.budget)} over budget'
                        : '${money(widget.store.budget - expenses)} left',
              ),
            ],
          ),
        ),
        _sectionCard(
          context,
          title: 'Category budget limits',
          child: Column(children: [
            for (final category in categories.keys)
              ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Text(categories[category]!.$1), title: Text(category),
                subtitle: Text((widget.store.categoryBudgets[category] ?? 0) > 0 ? 'Limit: ${money(widget.store.categoryBudgets[category]!)}' : 'No limit set', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                trailing: Icon(Icons.edit_outlined, color: widget.store.themeColor), onTap: () => _categoryBudgetDialog(category, widget.store.categoryBudgets[category] ?? 0)),
          ])),
        _sectionCard(
          context,
          title: 'Spending by category',
          child: categoryEntries.isEmpty
              ? const Text('Add expenses to see category totals.')
              : Column(
                  children: [
                    for (final item in categoryEntries)
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _categoryBudgetDialog(
                          item.key,
                          widget.store.categoryBudgets[item.key] ?? 0,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.key,
                                  style: TextStyle(
                                      color: widget.store.darkMode ? Colors.white : const Color(0xff17243b),
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                              SizedBox(
                                width: 90,
                                child: LinearProgressIndicator(
                                  value: (widget.store
                                                  .categoryBudgets[item.key] ??
                                              0) >
                                          0
                                      ? (item.value /
                                              widget.store
                                                  .categoryBudgets[item.key]!)
                                          .clamp(0, 1)
                                          .toDouble()
                                      : expenses > 0
                                          ? (item.value / expenses)
                                              .clamp(0, 1)
                                              .toDouble()
                                          : 0,
                                  color: _categoryBudgetColor(item.key),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(money(item.value),
                                      style: TextStyle(
                                          color: widget.store.darkMode ? Colors.white : const Color(0xff17243b),
                                          fontWeight: FontWeight.w600)),
                                  if ((widget.store.categoryBudgets[item.key] ??
                                          0) >
                                      0)
                                    Text(
                                      'of ${money(widget.store.categoryBudgets[item.key]!)}',
                                      style: TextStyle(
                                          color: widget.store.darkMode ? Colors.white54 : const Color(0xff687994), fontSize: 10),
                                    ),
                                ],
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.edit_outlined,
                                  size: 15, color: widget.store.darkMode ? Colors.white54 : const Color(0xff687994)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        _sectionCard(
          context,
          title: 'Entries this month',
          child: entries.isEmpty
              ? const Text('No entries this month.')
              : Column(
                  children: [
                    for (final entry
                        in entries.toList()
                          ..sort((a, b) => b.date.compareTo(a.date)))
                      _entryTile(
                        entry,
                        compact: true,
                        onEdit: () => _entryDialog(existing: entry),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _planPage() => ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          _hero(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your goals',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.store.goals.isEmpty
                      ? 'Start a savings goal and track your progress.'
                      : '${widget.store.goals.length} active goal${widget.store.goals.length == 1 ? '' : 's'}',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: FilledButton.icon(
              onPressed: _goalDialog,
              icon: const Icon(Icons.flag_outlined),
              label: const Text('Add a savings goal'),
            ),
          ),
          if (widget.store.goals.isEmpty)
            const _EmptyCard(icon: Icons.flag, title: 'No goals yet'),
          for (final goal in widget.store.goals)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            goal.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete goal',
                          onPressed: () => widget.store.deleteGoal(goal),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                    LinearProgressIndicator(
                      value: goal.target > 0
                          ? (goal.saved / goal.target).clamp(0, 1).toDouble()
                          : 0,
                    ),
                    const SizedBox(height: 8),
                    Text('${money(goal.saved)} of ${money(goal.target)}'),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _contributeDialog(goal),
                        icon: const Icon(Icons.add),
                        label: const Text('Add savings'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          _sectionCard(
            context,
            title: 'Recurring bills',
            trailing: IconButton(
              tooltip: 'Add recurring bill',
              onPressed: _billDialog,
              icon: const Icon(Icons.add),
            ),
            child: widget.store.bills.isEmpty
                ? const Text('Add rent, EMI or other monthly commitments.')
                : Column(
                    children: [
                      for (final bill in widget.store.bills)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.event_repeat),
                          title: Text(bill.name),
                          subtitle: Text('Due on day ${bill.day}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(money(bill.amount)),
                              IconButton(
                                tooltip: 'Delete bill',
                                onPressed: () => _deleteBillReminder(bill),
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      );


  Widget _debtPage() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _hero(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Debt overview',
                    style: TextStyle(color: Colors.white, fontSize: 22,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  'You owe ${money(widget.store.debts.where((item) => !item.owedToMe && !item.settled).fold<double>(0, (sum, item) => sum + item.amount))}  ·  Owed to you ${money(widget.store.debts.where((item) => item.owedToMe && !item.settled).fold<double>(0, (sum, item) => sum + item.amount))}',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _debtDialog,
            icon: const Icon(Icons.add),
            label: const Text('Add debt record'),
          ),
          const SizedBox(height: 8),
          if (widget.store.debts.isEmpty)
            const _EmptyCard(icon: Icons.handshake_outlined,
                title: 'No debt records yet'),
          for (final debt in widget.store.debts)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: (debt.settled ? accentGreen :
                      debt.owedToMe ? accentBlue : expenseOrange).withOpacity(.15),
                  child: Icon(
                    debt.settled ? Icons.check_circle_outline :
                        debt.owedToMe ? Icons.call_received : Icons.call_made,
                    color: debt.settled ? accentGreen :
                        debt.owedToMe ? accentBlue : expenseOrange,
                  ),
                ),
                title: Text('${debt.person} · ${money(debt.amount)}'),
                subtitle: Text(
                  '${debt.owedToMe ? 'Owes you' : 'You owe'} · Due ${debt.dueDate}'
                  '${debt.note.isEmpty ? '' : ' · ${debt.note}'}'
                  '${debt.settled ? ' · Settled' : ''}',
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'settle') {
                      await widget.store.updateDebt(DebtRecord(
                        id: debt.id, person: debt.person, amount: debt.amount,
                        owedToMe: debt.owedToMe, dueDate: debt.dueDate,
                        settled: !debt.settled, note: debt.note,
                      ));
                    } else if (value == 'delete') {
                      await widget.store.deleteDebt(debt.id);
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(value: 'settle',
                        child: Text(debt.settled ? 'Reopen' : 'Mark settled')),
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
                onTap: () => _debtDialog(existing: debt),
              ),
            ),
        ],
      );

  Future<void> _debtDialog({DebtRecord? existing}) async {
    final person = TextEditingController(text: existing?.person ?? '');
    final amount = TextEditingController(
      text: existing == null ? '' : existing.amount.toStringAsFixed(2));
    final dueDate = TextEditingController(
      text: existing?.dueDate ?? dayKey(DateTime.now()));
    final note = TextEditingController(text: existing?.note ?? '');
    var owedToMe = existing?.owedToMe ?? false;
    final result = await showDialog<DebtRecord>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: Text(existing == null ? 'Add debt record' : 'Edit debt record'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: person,
                  decoration: const InputDecoration(labelText: 'Person / lender')),
              TextField(controller: amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Amount (₹)')),
              DropdownButtonFormField<bool>(
                value: owedToMe,
                decoration: const InputDecoration(labelText: 'Debt direction'),
                items: const [
                  DropdownMenuItem(value: false, child: Text('I owe them')),
                  DropdownMenuItem(value: true, child: Text('They owe me')),
                ],
                onChanged: (value) => refresh(() => owedToMe = value ?? false),
              ),
              TextField(controller: dueDate,
                  decoration: const InputDecoration(
                    labelText: 'Due date (YYYY-MM-DD)')),
              TextField(controller: note,
                  decoration: const InputDecoration(labelText: 'Note (optional)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final parsedAmount = double.tryParse(amount.text);
                final parsedDate = DateTime.tryParse(dueDate.text.trim());
                if (person.text.trim().isEmpty || parsedAmount == null ||
                    parsedAmount <= 0 || parsedDate == null ||
                    dayKey(parsedDate) != dueDate.text.trim()) return;
                Navigator.pop(dialogContext, DebtRecord(
                  id: existing?.id ??
                      DateTime.now().microsecondsSinceEpoch.toString(),
                  person: person.text.trim(), amount: parsedAmount,
                  owedToMe: owedToMe, dueDate: dayKey(parsedDate),
                  settled: existing?.settled ?? false, note: note.text.trim(),
                ));
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      if (existing == null) {
        await widget.store.addDebt(result);
      } else {
        await widget.store.updateDebt(result);
      }
      if (mounted) setState(() {});
    }
    person.dispose();
    amount.dispose();
    dueDate.dispose();
    note.dispose();
  }

  Widget _exchangePage() {
    if (!_rateAutoChecked) {
      _rateAutoChecked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _checkLiveRate(); });
    }
    return StatefulBuilder(
      builder: (context, refresh) {
        final amount = double.tryParse(exchangeAmountController.text) ?? 0;
        final enteredRate =
            double.tryParse(exchangeRateController.text) ?? widget.store.rate;
        return ListView(
          padding: const EdgeInsets.only(bottom: 20),
          children: [
            _hero(
              context,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SAR / INR',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '₹${widget.store.rate.toStringAsFixed(2)} per SAR',
                    style: const TextStyle(color: Colors.white, fontSize: 24),
                  ),
                ],
              ),
            ),
            _sectionCard(
              context,
              title: 'Quick converter',
              child: Column(
                children: [
                  TextField(
                    controller: exchangeRateController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'INR per 1 SAR',
                      prefixIcon: Icon(Icons.currency_rupee),
                    ),
                    onChanged: (_) => refresh(() {}),
                    onEditingComplete: () async {
                      if (enteredRate > 0 && enteredRate < 10000) {
                        await widget.store.saveRate(enteredRate);
                        if (!mounted) {
      return;
    }
                        setState(() {
                          liveRateMessage =
                              'Manual rate saved · ₹${enteredRate.toStringAsFixed(2)} per SAR';
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: rateCheckInProgress ? null : _checkLiveRate,
                    icon: rateCheckInProgress
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh),
                    label: Text(rateCheckInProgress
                        ? 'Checking live rate…'
                        : 'Check live rate'),
                  ),
                  if (liveRateMessage != null) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        liveRateMessage!,
                        style: TextStyle(
                          color: rateCheckInProgress
                              ? Colors.white70
                              : liveRateMessage!.startsWith('Live rate')
                                  ? accentGreen
                                  : liveRateMessage!.startsWith('Manual rate')
                                      ? Colors.white70
                                      : const Color(0xffff9a9a),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  TextField(
                    controller: exchangeAmountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'SAR amount'),
                    onChanged: (_) => refresh(() {}),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'INR ${money(amount * enteredRate)}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
            ),
            _sectionCard(
              context,
              title: 'Save remittance',
              child: Column(
                children: [
                  TextField(
                    controller: remittanceSarController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'SAR sent'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: remittanceFeeController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Fee (SAR)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: remittanceNoteController,
                    decoration: const InputDecoration(
                      labelText: 'Note (bank or app)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () async {
                      final sar = double.tryParse(remittanceSarController.text);
                      final fee =
                          double.tryParse(remittanceFeeController.text) ?? 0;
                      final rate = enteredRate;
                      if (sar == null ||
                          sar <= 0 ||
                          fee < 0 ||
                          rate <= 0 ||
                          rate >= 10000) {
                        _message('Enter a valid SAR amount and fee.');
                        return;
                      }
                      final note = remittanceNoteController.text.trim();
                      remittanceSarController.clear();
                      remittanceNoteController.clear();
                      remittanceFeeController.text = '0';
                      await widget.store.saveRate(rate);
                      await widget.store.addRemittance(
                        Remittance(
                          id: DateTime.now().microsecondsSinceEpoch.toString(),
                          date: dayKey(DateTime.now()),
                          sar: sar,
                          rate: rate,
                          fee: fee,
                          note: note,
                        ),
                      );
                    },
                    child: const Text('Save remittance'),
                  ),
                ],
              ),
            ),
            _sectionCard(
              context,
              title: 'Remittance history',
              child: widget.store.remittances.isEmpty
                  ? const Text('Your saved transfers will appear here.')
                  : Column(
                      children: [
                        for (final item in widget.store.remittances)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.send_outlined),
                            title: Text(
                              'SAR ${item.sar.toStringAsFixed(2)} → ${money(item.received)}',
                            ),
                            subtitle: Text(
                              '${item.date} · ₹${item.rate.toStringAsFixed(2)}/SAR${item.note.isEmpty ? '' : ' · ${item.note}'}',
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _entryDialog({LedgerEntry? existing}) async {
    var income = existing?.income ?? false;
    var category = existing?.category ?? (income ? 'Salary' : 'Food');
    var currency = existing?.currency ?? 'INR';
    var date = existing == null ? selectedDay : DateTime.parse(existing.date);
    final amountController = TextEditingController(
      text: existing?.originalAmount.toString() ?? '',
    );
    final noteController = TextEditingController(text: existing?.note ?? '');
    final result = await showDialog<LedgerEntry>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: Text(existing == null ? 'Add entry' : 'Edit entry'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Expense')),
                    ButtonSegment(value: true, label: Text('Income')),
                  ],
                  selected: {income},
                  onSelectionChanged: (selected) => refresh(() {
                    income = selected.first;
                    if (income) category = 'Salary';
                  }),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountController,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Amount'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: currency,
                  decoration: const InputDecoration(labelText: 'Currency'),
                  items: const [
                    DropdownMenuItem(value: 'INR', child: Text('INR ₹')),
                    DropdownMenuItem(value: 'SAR', child: Text('SAR')),
                  ],
                  onChanged: (value) =>
                      refresh(() => currency = value ?? 'INR'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: categories.keys
                      .where(
                        (key) => !income || key == 'Salary' || key == 'Other',
                      )
                      .map(
                        (key) => DropdownMenuItem(value: key, child: Text(key)),
                      )
                      .toList(),
                  onChanged: (value) =>
                      refresh(() => category = value ?? 'Other'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteController,
                  maxLength: 160,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) refresh(() => date = picked);
                  },
                  icon: const Icon(Icons.calendar_today),
                  label: Text(
                    '${date.day} ${_monthName(date.month)} ${date.year}',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final value = double.tryParse(amountController.text);
                if (value == null || value <= 0) return;
                Navigator.pop(
                  dialogContext,
                  LedgerEntry(
                    id: existing?.id ??
                        DateTime.now().microsecondsSinceEpoch.toString(),
                    date: dayKey(date),
                    amount:
                        currency == 'SAR' ? value * widget.store.rate : value,
                    category: category,
                    note: noteController.text.trim(),
                    income: income,
                    currency: currency,
                    originalAmount: value,
                  ),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      if (!mounted) {
        amountController.dispose();
        noteController.dispose();
        return;
      }
      if (!result.income && existing == null) {
        final totalIncome = widget.store.entries
            .where((item) => item.income)
            .fold<double>(0, (sum, item) => sum + item.amount);
        final totalExpenses = widget.store.entries
            .where((item) => !item.income)
            .fold<double>(0, (sum, item) => sum + item.amount);
        final available = totalIncome - totalExpenses;
        if (result.amount > available) {
          final choice = await showDialog<String>(
            context: context,
            builder: (warningContext) => AlertDialog(
              title: const Text('Expense is higher than available income'),
              content: Text(
                totalIncome <= 0
                    ? 'No income entry is recorded yet. Add your income or set a monthly budget limit before tracking this expense.'
                    : 'Your recorded available balance is ${money(available)}. This expense may exceed your available income.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(warningContext, 'cancel'),
                  child: const Text('Cancel entry'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(warningContext, 'budget'),
                  child: const Text('Set budget limit'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(warningContext, 'continue'),
                  child: const Text('Continue anyway'),
                ),
              ],
            ),
          );
          if (choice == 'budget') {
            if (mounted) {
              setState(() => tab = 2);
            }
            amountController.dispose();
            noteController.dispose();
            return;
          }
          if (choice != 'continue') {
            amountController.dispose();
            noteController.dispose();
            return;
          }
        }
      }
      await widget.store.saveEntry(result);
      if (mounted) {
        setState(() => selectedDay = date);
      }
    }
    amountController.dispose();
    noteController.dispose();
  }

  Future<void> _exportBackupFile(String format) async {
    final backup = jsonDecode(widget.store.exportBackup()) as Map<String, dynamic>;
    String content;
    if (format == 'json') {
      content = const JsonEncoder.withIndent('  ').convert(backup);
    } else if (format == 'txt') {
      content = 'Pocket Tracker backup\\nDo not edit the data block below.\\n\\n' + const JsonEncoder.withIndent('  ').convert(backup);
    } else {
      final rows = <List<dynamic>>[['record_type', 'payload_json']];
      for (final key in ['entries', 'goals', 'bills', 'remittances', 'debts']) {
        final values = backup[key];
        if (values is List) {
          for (final value in values) {
            rows.add([key, jsonEncode(value)]);
          }
        }
      }
      final settings = Map<String, dynamic>.from(backup)..removeWhere((key, _) => ['entries', 'goals', 'bills', 'remittances', 'debts'].contains(key));
      rows.add(['settings', jsonEncode(settings)]);
      content = const ListToCsvConverter().convert(rows);
    }
    final bytes = Uint8List.fromList(utf8.encode(content));
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save Pocket Tracker backup',
      fileName: 'pocket_tracker_backup.$format',
      type: FileType.custom,
      allowedExtensions: [format],
      bytes: bytes,
    );
    if (mounted && path != null) _message('Backup exported as .$format.');
  }

  Future<void> _restoreBackupFile() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json', 'csv', 'txt'],
      withData: true,
      allowMultiple: false,
    );
    if (picked == null || picked.files.single.bytes == null || !mounted) return;
    final file = picked.files.single;
    final raw = utf8.decode(file.bytes!, allowMalformed: false);
    String backupText;
    if (file.extension?.toLowerCase() == 'csv') {
      final rows = const CsvToListConverter().convert(raw);
      if (rows.isEmpty || rows.first.length < 2 || rows.first[0] != 'record_type') {
        throw const FormatException('Unsupported CSV backup format.');
      }
      final restored = <String, dynamic>{
        'entries': <dynamic>[], 'goals': <dynamic>[], 'bills': <dynamic>[],
        'remittances': <dynamic>[], 'debts': <dynamic>[],
      };
      for (final row in rows.skip(1)) {
        if (row.length < 2) continue;
        final type = row[0].toString();
        final payload = jsonDecode(row[1].toString());
        if (type == 'settings' && payload is Map<String, dynamic>) {
          restored.addAll(payload);
        } else if (restored[type] is List && payload is Map<String, dynamic>) {
          (restored[type] as List).add(payload);
        }
      }
      backupText = jsonEncode(restored);
    } else {
      backupText = raw.replaceFirst(RegExp(r'^Pocket Tracker backup\s*Do not edit the data block below\s*'), '').trim();
    }
    await widget.store.importBackup(backupText);
    if (mounted) _message('Backup restored from ${file.name}.');
  }

  Future<void> _backupDialog() async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Backup and restore'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Your data stays on this device. Copy a backup to move it to another phone. You can paste a Pocket Money web-app backup here to import its entries.',
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton.icon(onPressed: () => _exportBackupFile('json'), icon: const Icon(Icons.data_object), label: const Text('Export JSON')),
                OutlinedButton.icon(onPressed: () => _exportBackupFile('csv'), icon: const Icon(Icons.table_chart_outlined), label: const Text('Export CSV')),
                OutlinedButton.icon(onPressed: () => _exportBackupFile('txt'), icon: const Icon(Icons.text_snippet_outlined), label: const Text('Export TXT')),
              ]),
              const SizedBox(height: 12),
              OutlinedButton.icon(onPressed: () async {
                try { await _restoreBackupFile(); } on FormatException catch (error) { if (mounted) _message('Invalid backup: ${error.message}'); } catch (error) { if (mounted) _message('Could not restore file: $error'); }
              }, icon: const Icon(Icons.folder_open), label: const Text('Restore from JSON / CSV / TXT')),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: widget.store.exportBackup()),
                  );
                  if (context.mounted) {
                    Navigator.pop(context);
                    _message('Backup copied to clipboard.');
                  }
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copy backup'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Paste backup JSON',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: this.context,
                builder: (confirmationContext) => AlertDialog(
                  title: const Text('Replace app data?'),
                  content: Text(
                    'This will replace ${widget.store.entries.length} entries, goals, bills, and remittances with the backup contents.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () =>
                          Navigator.pop(confirmationContext, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(confirmationContext, true),
                      child: const Text('Replace'),
                    ),
                  ],
                ),
              );
              if (confirmed != true) return;
              try {
                await widget.store.importBackup(controller.text);
                if (context.mounted) {
                  Navigator.pop(context);
                  _message('Backup restored.');
                }
              } on FormatException catch (error) {
                if (context.mounted) {
                  _message('Could not restore backup: ${error.message}');
                }
              } on TypeError {
                if (context.mounted) {
                  _message('Could not restore backup: invalid data format.');
                }
              }
            },
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    controller.dispose();
  }

  Widget _entryTile(
    LedgerEntry entry, {
    required VoidCallback onEdit,
    bool compact = false,
  }) {
    final category = categories[entry.category];
    final title = entry.note.isEmpty
        ? entry.category
        : '${entry.category}: ${entry.note}';
    return Card(
      margin: EdgeInsets.fromLTRB(compact ? 0 : 16, 6, compact ? 0 : 16, 0),
      child: ListTile(
        dense: compact,
        leading: Text(
          category?.$1 ?? '🧾',
          style: const TextStyle(fontSize: 22),
        ),
        title: Text(title),
        subtitle: Text(
          '${entry.date}${entry.currency == 'SAR' ? ' · SAR ${entry.originalAmount.toStringAsFixed(2)}' : ''}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${entry.income ? '+' : '-'}${money(entry.amount)}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: entry.income ? Colors.green : null,
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') onEdit();
                if (value == 'delete') widget.store.deleteEntry(entry.id);
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _goalDialog() async {
    final name = TextEditingController();
    final target = TextEditingController();
    final result = await showDialog<(String, double)>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New savings goal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Goal name'),
            ),
            TextField(
              controller: target,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Target (₹)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final amount = double.tryParse(target.text);
              if (name.text.trim().isNotEmpty && amount != null && amount > 0) {
                Navigator.pop(context, (name.text.trim(), amount));
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (result != null) await widget.store.addGoal(result.$1, result.$2);
    name.dispose();
    target.dispose();
  }

  Future<void> _contributeDialog(SavingGoal goal) async {
    final amount = TextEditingController();
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Add savings to ${goal.name}'),
        content: TextField(
          controller: amount,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Amount (₹)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = double.tryParse(amount.text);
              if (parsed != null && parsed > 0) Navigator.pop(context, parsed);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (value != null) await widget.store.updateGoal(goal, goal.saved + value);
    amount.dispose();
  }

  Future<void> _billDialog() async {
    final name = TextEditingController();
    final amount = TextEditingController();
    var dueDate = DateTime.now().add(const Duration(days: 1));
    var dueTime = const TimeOfDay(hour: 9, minute: 0);
    final result = await showDialog<(String, double, int, int, int)>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add recurring bill'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Bill name'),
            ),
            TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount (₹)'),
            ),
            StatefulBuilder(builder: (context, refresh) => Column(children: [
              ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.calendar_month), title: const Text('First due date'), subtitle: Text(_shortDate(dueDate)), onTap: () async { final picked = await showDatePicker(context: context, initialDate: dueDate, firstDate: DateTime.now(), lastDate: DateTime(2100)); if (picked != null) refresh(() => dueDate = picked); }),
              ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.access_time), title: const Text('Reminder time'), subtitle: Text(dueTime.format(context)), onTap: () async { final picked = await showTimePicker(context: context, initialTime: dueTime); if (picked != null) refresh(() => dueTime = picked); }),
            ])),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final parsedAmount = double.tryParse(amount.text);
              if (name.text.trim().isNotEmpty && parsedAmount != null && parsedAmount > 0) {
                Navigator.pop(dialogContext, (name.text.trim(), parsedAmount, dueDate.day, dueTime.hour, dueTime.minute));
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (!mounted) {
      name.dispose();
      amount.dispose();
      return;
    }
    if (result != null) {
      await widget.store.addBill(result.$1, result.$2, result.$3, hour: result.$4, minute: result.$5, startDate: dueDate);
      await _syncBillReminders();
      if (mounted) {
        _message('Bill reminder saved. Notification scheduled for ${dueTime.format(context)} on the selected monthly due date.');
      }
    }
    name.dispose();
    amount.dispose();
  }

  void _updateBudget(String value) {
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed <= 0) { _message('Enter a monthly budget limit greater than zero.'); return; }
    widget.store.saveBudget(parsed);
    _message('Monthly budget limit saved.');
  }

  Future<void> _checkLiveRate() async {
    if (rateCheckInProgress) return;
    setState(() {
      rateCheckInProgress = true;
      liveRateMessage = 'Checking live SAR/INR rate…';
    });

    try {
      final (rate, source) = await _fetchLiveRate();
      await widget.store.saveRate(rate);
      exchangeRateController.text = rate.toStringAsFixed(2);
      if (!mounted) {
      return;
    }
      setState(() {
        liveRateMessage =
            'Live rate from $source · checked ${_clockTime(DateTime.now())}';
      });
    } on Exception {
      if (!mounted) {
      return;
    }
      setState(() {
        liveRateMessage =
            'Live rate unavailable. Your saved rate (₹${widget.store.rate.toStringAsFixed(2)}) is unchanged; check your connection and try again.';
      });
    } finally {
      if (mounted) setState(() => rateCheckInProgress = false);
    }
  }

  Future<(double, String)> _fetchLiveRate() async {
    try {
      return await _readRate(
        Uri.https('open.er-api.com', '/v6/latest/SAR'),
        source: 'open.er-api.com',
        rateMap: 'rates',
      );
    } on Exception {
      return _readRate(
        Uri.https(
          'cdn.jsdelivr.net',
          '/npm/@fawazahmed0/currency-api@latest/v1/currencies/sar.json',
        ),
        source: 'currency-api',
        rateMap: 'sar',
      );
    }
  }

  Future<(double, String)> _readRate(
    Uri uri, {
    required String source,
    required String rateMap,
  }) async {
    final response = await http.get(uri, headers: const {
      'Accept': 'application/json'
    }).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw const FormatException(
          'The exchange-rate service returned an error.');
    }
    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic>) {
      throw const FormatException('The exchange-rate response was invalid.');
    }
    final rates = data[rateMap];
    if (rates is! Map<String, dynamic>) {
      throw const FormatException('The SAR exchange rate was missing.');
    }
    final inr = rates['INR'] ?? rates['inr'];
    if (inr is! num || !inr.isFinite || inr <= 0 || inr >= 10000) {
      throw const FormatException('The SAR exchange rate was invalid.');
    }
    return (inr.toDouble(), source);
  }

  void _shiftMonth(int amount) {
    setState(() {
      selectedMonth = DateTime(
        selectedMonth.year,
        selectedMonth.month + amount,
        1,
      );
    });
  }

  Future<void> _chooseReportRange() async {
    final now = DateTime.now();
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 10),
      initialDateRange: customReportRange ??
          DateTimeRange(
            start: DateTime(now.year, now.month, 1),
            end: now,
          ),
    );
    if (selected != null) {
      setState(() => customReportRange = selected);
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}


class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.security, required this.store, required this.child});
  final AppSecurity security;
  final MoneyStore store;
  final Widget child;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  final _pinController = TextEditingController();
  bool _unlocked = false;
  bool _checking = false;
  String? _error;
  Timer? _lockoutTimer;
  int _lockoutSeconds = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _unlocked = false;
    _loadLockout();
  }

  Future<void> _loadLockout() async {
    final remaining = await widget.security.pinLockoutRemaining();
    if (mounted && remaining > Duration.zero) {
      _startLockoutCountdown(remaining);
    }
  }

  void _startLockoutCountdown(Duration duration) {
    _lockoutTimer?.cancel();
    setState(() {
      _lockoutSeconds = (duration.inMilliseconds / 1000).ceil();
      _error = 'Too many incorrect attempts. Try again in $_lockoutSeconds seconds.';
    });
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _lockoutSeconds = (_lockoutSeconds - 1).clamp(0, 1920).toInt();
        _error = _lockoutSeconds > 0
            ? 'Too many incorrect attempts. Try again in $_lockoutSeconds seconds.'
            : 'You can try your PIN again.';
      });
      if (_lockoutSeconds == 0) timer.cancel();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused || state == AppLifecycleState.detached) &&
        widget.security.hasPin && _unlocked && mounted) {
      setState(() => _unlocked = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lockoutTimer?.cancel();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _setupPin() async {
    final firstController = TextEditingController();
    final first = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create your app PIN'),
        content: TextField(controller: firstController, autofocus: true, obscureText: true, keyboardType: TextInputType.number, maxLength: 8, decoration: const InputDecoration(labelText: 'Choose a 4–8 digit PIN')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () { if (RegExp(r'^\\d{4,8}
    if (_checking) {
      return;
    }
    final remaining = await widget.security.pinLockoutRemaining();
    if (remaining > Duration.zero) {
      if (mounted) {
        _pinController.clear();
        _startLockoutCountdown(remaining);
      }
      return;
    }
    final enteredPin = _pinController.text;
    if (enteredPin.isEmpty) {
      return;
    }
    setState(() { _checking = true; _error = null; });
    final accepted = await widget.security.verifyPin(enteredPin);
    if (!mounted) {
      return;
    }
    if (accepted) {
      await widget.security.clearPinFailures();
      if (!mounted) {
      return;
    }
      _lockoutTimer?.cancel();
      setState(() {
        _checking = false;
        _unlocked = true;
        _error = null;
        _lockoutSeconds = 0;
        _pinController.clear();
      });
    } else {
      // Always erase a rejected PIN immediately; never leave wrong digits visible.
      _pinController.clear();
      final delay = await widget.security.recordFailedPinAttempt();
      if (!mounted) {
      return;
    }
      setState(() {
        _checking = false;
        _unlocked = false;
      });
      _startLockoutCountdown(delay);
    }
  }

  Future<void> _verifyBiometric() async {
    setState(() { _checking = true; _error = null; });
    final accepted = await widget.security.authenticateBiometric();
    if (accepted) {
      await widget.security.clearPinFailures();
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _checking = false;
      _unlocked = accepted;
      _error = accepted ? null : 'Biometric verification failed.';
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_unlocked) {
      return widget.child;
    }
    return Scaffold(
      backgroundColor: navy,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(radius: 42, backgroundColor: accentBlue.withOpacity(.16), child: const Icon(Icons.account_balance_wallet_rounded, size: 48, color: accentBlue)),
                  const SizedBox(height: 18),
                  Text('${greetingForNow()}, ${widget.store.nickname}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: accentBlue, fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  const Text('Pocket Money is locked',
                    style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('Enter your app PIN to continue.',
                    style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 22),
                  if (widget.security.hasPin)
                    TextField(
                      controller: _pinController,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 8,
                      textAlign: TextAlign.center,
                      onSubmitted: (_) => _verifyPin(),
                      decoration: const InputDecoration(
                        labelText: '4–8 digit PIN', counterText: '',
                        border: OutlineInputBorder(),
                      ),
                    )
                  else
                    const Text('Secure your money records with a PIN before continuing.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _checking || _lockoutSeconds > 0 ? null : (widget.security.hasPin ? _verifyPin : _setupPin),
                      child: Text(_checking ? 'Checking…' : (widget.security.hasPin ? 'Unlock' : 'Create secure PIN')),
                    ),
                  ),
                  if (widget.security.biometricEnabled) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _checking ? null : _verifyBiometric,
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('Use fingerprint / biometrics'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SecuritySettingsPage extends StatefulWidget {
  const SecuritySettingsPage({super.key, required this.security});
  final AppSecurity security;

  @override
  State<SecuritySettingsPage> createState() => _SecuritySettingsPageState();
}

class _SecuritySettingsPageState extends State<SecuritySettingsPage> {
  bool _busy = false;
  String? _message;

  Future<String?> _askPin(String title) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 8,
          decoration: const InputDecoration(labelText: '4–8 digit PIN'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (RegExp(r'^\d{4,8}$').hasMatch(controller.text)) {
                Navigator.pop(ctx, controller.text);
              }
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _setPin() async {
    final first = await _askPin('Create app PIN');
    if (first == null || !mounted) return;
    final second = await _askPin('Confirm app PIN');
    if (second == null || !mounted) return;
    if (first != second) {
      setState(() => _message = 'PINs do not match. Please try again.');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.security.configurePin(first);
      if (mounted) setState(() => _message = 'App PIN saved securely.');
    } catch (error) {
      if (mounted) setState(() => _message = 'Could not save PIN: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePin() async {
    final current = await _askPin('Enter current PIN');
    if (current == null || !mounted) return;
    if (!await widget.security.verifyPin(current)) {
      setState(() => _message = 'Current PIN is incorrect.');
      return;
    }
    await _setPin();
  }

  Future<void> _toggleBiometric(bool enabled) async {
    setState(() => _busy = true);
    try {
      await widget.security.setBiometricEnabled(enabled);
      if (mounted) {
        setState(() => _message =
            enabled ? 'Biometric unlock enabled.' : 'Biometric unlock disabled.');
      }
    } catch (error) {
      if (mounted) {
        setState(() => _message =
            error.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removePin() async {
    final pin = await _askPin('Confirm current PIN');
    if (pin == null || !mounted) return;
    if (!await widget.security.verifyPin(pin)) {
      setState(() => _message = 'Current PIN is incorrect.');
      return;
    }
    await widget.security.disablePin();
    if (mounted) setState(() => _message = 'App lock disabled.');
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text('App Security', style: TextStyle(
        color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      const Text('PIN verifier and security preferences are stored using Android secure storage.',
        style: TextStyle(color: Colors.white70)),
      const SizedBox(height: 12),
      Card(child: ListTile(
        leading: const Icon(Icons.password),
        title: Text(widget.security.hasPin ? 'Change app PIN' : 'Set app PIN'),
        subtitle: Text(widget.security.hasPin ? 'PIN protection is enabled' : 'Create a 4–8 digit PIN'),
        trailing: const Icon(Icons.chevron_right),
        onTap: _busy ? null : (widget.security.hasPin ? _changePin : _setPin),
      )),
      if (widget.security.hasPin)
        Card(child: ListTile(
          leading: const Icon(Icons.delete_outline),
          title: const Text('Disable app lock'),
          subtitle: const Text('Remove PIN and biometric lock'),
          onTap: _busy ? null : _removePin,
        )),
      if (widget.security.hasPin)
        Card(child: FutureBuilder<bool>(
          future: widget.security.canUseBiometrics(),
          builder: (context, snapshot) => SwitchListTile(
            secondary: const Icon(Icons.fingerprint),
            title: const Text('Biometric unlock'),
            subtitle: Text(snapshot.data == true
              ? 'Use supported fingerprint or face authentication'
              : 'No supported biometric enrolled on this device'),
            value: widget.security.biometricEnabled,
            onChanged: _busy || snapshot.data != true ? null : _toggleBiometric,
          ),
        )),
      if (_busy) const Padding(
        padding: EdgeInsets.all(12),
        child: Center(child: CircularProgressIndicator()),
      ),
      if (_message != null)
        Card(child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(_message!, style: const TextStyle(color: Colors.white)),
        )),
      const SizedBox(height: 12),
      const Text('Important: this update protects app access. Existing finance records are still stored in SharedPreferences and are not yet encrypted at rest. Encrypted data storage and password-protected backup are a separate security stage.',
        style: TextStyle(color: Colors.orangeAccent, fontSize: 12)),
    ],
  );
}

Widget _hero(BuildContext context, {required Widget child}) => Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xff073b91), Color(0xff0869dc)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(color: Color(0x220b4da8), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: child,
    );

Widget _heroStat(String label, String value) => Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 5),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.10),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Column(
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );

Widget _sectionCard(
  BuildContext context, {
  required String title,
  required Widget child,
  Widget? trailing,
}) =>
    Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (trailing != null) trailing,
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(icon,
                  size: 32, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 8),
              Text(title),
            ],
          ),
        ),
      );
}


class _ExpensePiePainter extends CustomPainter {
  const _ExpensePiePainter({required this.values, required this.colors});
  final List<double> values;
  final List<Color> colors;
  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0, (sum, value) => sum + value);
    if (total <= 0) return;
    final rect = Offset.zero & size;
    var start = -pi / 2;
    for (var index = 0; index < values.length; index++) {
      final sweep = values[index] / total * 2 * pi;
      final paint = Paint()..style = PaintingStyle.stroke..strokeWidth = 19..strokeCap = StrokeCap.butt..color = colors[index % colors.length];
      canvas.drawArc(rect.deflate(10), start, sweep, false, paint);
      start += sweep;
    }
  }
  @override
  bool shouldRepaint(covariant _ExpensePiePainter oldDelegate) => oldDelegate.values != values || oldDelegate.colors != colors;
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white70
                    : const Color(0xff667085),
                fontSize: 12,
              )),
        ],
      );
}

String _shortDate(DateTime date) =>
    '${date.day} ${_monthName(date.month).substring(0, 3)} ${date.year}';

String _monthName(int month) => const [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ][month - 1];
).hasMatch(firstController.text)) Navigator.pop(ctx, firstController.text); }, child: const Text('Continue')),
        ],
      ),
    );
    firstController.dispose();
    if (first == null || !mounted) return;
    final confirmController = TextEditingController();
    final confirm = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm your PIN'),
        content: TextField(controller: confirmController, autofocus: true, obscureText: true, keyboardType: TextInputType.number, maxLength: 8, decoration: const InputDecoration(labelText: 'Enter the same PIN again')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, confirmController.text), child: const Text('Save PIN')),
        ],
      ),
    );
    confirmController.dispose();
    if (!mounted || confirm == null) return;
    if (first != confirm) {
      setState(() => _error = 'PINs do not match. Please try again.');
      return;
    }
    await widget.security.configurePin(first);
    if (mounted) setState(() => _error = 'PIN saved. Enter it to unlock.');
  }

  Future<void> _verifyPin() async {
    if (_checking) {
      return;
    }
    final remaining = await widget.security.pinLockoutRemaining();
    if (remaining > Duration.zero) {
      if (mounted) {
        _pinController.clear();
        _startLockoutCountdown(remaining);
      }
      return;
    }
    final enteredPin = _pinController.text;
    if (enteredPin.isEmpty) {
      return;
    }
    setState(() { _checking = true; _error = null; });
    final accepted = await widget.security.verifyPin(enteredPin);
    if (!mounted) {
      return;
    }
    if (accepted) {
      await widget.security.clearPinFailures();
      if (!mounted) {
      return;
    }
      _lockoutTimer?.cancel();
      setState(() {
        _checking = false;
        _unlocked = true;
        _error = null;
        _lockoutSeconds = 0;
        _pinController.clear();
      });
    } else {
      // Always erase a rejected PIN immediately; never leave wrong digits visible.
      _pinController.clear();
      final delay = await widget.security.recordFailedPinAttempt();
      if (!mounted) {
      return;
    }
      setState(() {
        _checking = false;
        _unlocked = false;
      });
      _startLockoutCountdown(delay);
    }
  }

  Future<void> _verifyBiometric() async {
    setState(() { _checking = true; _error = null; });
    final accepted = await widget.security.authenticateBiometric();
    if (accepted) {
      await widget.security.clearPinFailures();
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _checking = false;
      _unlocked = accepted;
      _error = accepted ? null : 'Biometric verification failed.';
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_unlocked) {
      return widget.child;
    }
    return Scaffold(
      backgroundColor: navy,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(radius: 42, backgroundColor: accentBlue.withOpacity(.16), child: const Icon(Icons.account_balance_wallet_rounded, size: 48, color: accentBlue)),
                  const SizedBox(height: 18),
                  Text('${greetingForNow()}, ${widget.store.nickname}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: accentBlue, fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  const Text('Pocket Money is locked',
                    style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('Enter your app PIN to continue.',
                    style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 22),
                  TextField(
                    controller: _pinController,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 8,
                    textAlign: TextAlign.center,
                    onSubmitted: (_) => _verifyPin(),
                    decoration: const InputDecoration(
                      labelText: '4–8 digit PIN', counterText: '',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _checking || _lockoutSeconds > 0 ? null : _verifyPin,
                      child: Text(_checking ? 'Checking…' : 'Unlock'),
                    ),
                  ),
                  if (widget.security.biometricEnabled) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _checking ? null : _verifyBiometric,
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('Use fingerprint / biometrics'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SecuritySettingsPage extends StatefulWidget {
  const SecuritySettingsPage({super.key, required this.security});
  final AppSecurity security;

  @override
  State<SecuritySettingsPage> createState() => _SecuritySettingsPageState();
}

class _SecuritySettingsPageState extends State<SecuritySettingsPage> {
  bool _busy = false;
  String? _message;

  Future<String?> _askPin(String title) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 8,
          decoration: const InputDecoration(labelText: '4–8 digit PIN'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (RegExp(r'^\d{4,8}$').hasMatch(controller.text)) {
                Navigator.pop(ctx, controller.text);
              }
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _setPin() async {
    final first = await _askPin('Create app PIN');
    if (first == null || !mounted) return;
    final second = await _askPin('Confirm app PIN');
    if (second == null || !mounted) return;
    if (first != second) {
      setState(() => _message = 'PINs do not match. Please try again.');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.security.configurePin(first);
      if (mounted) setState(() => _message = 'App PIN saved securely.');
    } catch (error) {
      if (mounted) setState(() => _message = 'Could not save PIN: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePin() async {
    final current = await _askPin('Enter current PIN');
    if (current == null || !mounted) return;
    if (!await widget.security.verifyPin(current)) {
      setState(() => _message = 'Current PIN is incorrect.');
      return;
    }
    await _setPin();
  }

  Future<void> _toggleBiometric(bool enabled) async {
    setState(() => _busy = true);
    try {
      await widget.security.setBiometricEnabled(enabled);
      if (mounted) {
        setState(() => _message =
            enabled ? 'Biometric unlock enabled.' : 'Biometric unlock disabled.');
      }
    } catch (error) {
      if (mounted) {
        setState(() => _message =
            error.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removePin() async {
    final pin = await _askPin('Confirm current PIN');
    if (pin == null || !mounted) return;
    if (!await widget.security.verifyPin(pin)) {
      setState(() => _message = 'Current PIN is incorrect.');
      return;
    }
    await widget.security.disablePin();
    if (mounted) setState(() => _message = 'App lock disabled.');
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text('App Security', style: TextStyle(
        color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      const Text('PIN verifier and security preferences are stored using Android secure storage.',
        style: TextStyle(color: Colors.white70)),
      const SizedBox(height: 12),
      Card(child: ListTile(
        leading: const Icon(Icons.password),
        title: Text(widget.security.hasPin ? 'Change app PIN' : 'Set app PIN'),
        subtitle: Text(widget.security.hasPin ? 'PIN protection is enabled' : 'Create a 4–8 digit PIN'),
        trailing: const Icon(Icons.chevron_right),
        onTap: _busy ? null : (widget.security.hasPin ? _changePin : _setPin),
      )),
      if (widget.security.hasPin)
        Card(child: ListTile(
          leading: const Icon(Icons.delete_outline),
          title: const Text('Disable app lock'),
          subtitle: const Text('Remove PIN and biometric lock'),
          onTap: _busy ? null : _removePin,
        )),
      if (widget.security.hasPin)
        Card(child: FutureBuilder<bool>(
          future: widget.security.canUseBiometrics(),
          builder: (context, snapshot) => SwitchListTile(
            secondary: const Icon(Icons.fingerprint),
            title: const Text('Biometric unlock'),
            subtitle: Text(snapshot.data == true
              ? 'Use supported fingerprint or face authentication'
              : 'No supported biometric enrolled on this device'),
            value: widget.security.biometricEnabled,
            onChanged: _busy || snapshot.data != true ? null : _toggleBiometric,
          ),
        )),
      if (_busy) const Padding(
        padding: EdgeInsets.all(12),
        child: Center(child: CircularProgressIndicator()),
      ),
      if (_message != null)
        Card(child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(_message!, style: const TextStyle(color: Colors.white)),
        )),
      const SizedBox(height: 12),
      const Text('Important: this update protects app access. Existing finance records are still stored in SharedPreferences and are not yet encrypted at rest. Encrypted data storage and password-protected backup are a separate security stage.',
        style: TextStyle(color: Colors.orangeAccent, fontSize: 12)),
    ],
  );
}

Widget _hero(BuildContext context, {required Widget child}) => Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xff073b91), Color(0xff0869dc)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(color: Color(0x220b4da8), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: child,
    );

Widget _heroStat(String label, String value) => Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 5),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.10),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Column(
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );

Widget _sectionCard(
  BuildContext context, {
  required String title,
  required Widget child,
  Widget? trailing,
}) =>
    Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (trailing != null) trailing,
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(icon,
                  size: 32, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 8),
              Text(title),
            ],
          ),
        ),
      );
}


class _ExpensePiePainter extends CustomPainter {
  const _ExpensePiePainter({required this.values, required this.colors});
  final List<double> values;
  final List<Color> colors;
  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0, (sum, value) => sum + value);
    if (total <= 0) return;
    final rect = Offset.zero & size;
    var start = -pi / 2;
    for (var index = 0; index < values.length; index++) {
      final sweep = values[index] / total * 2 * pi;
      final paint = Paint()..style = PaintingStyle.stroke..strokeWidth = 19..strokeCap = StrokeCap.butt..color = colors[index % colors.length];
      canvas.drawArc(rect.deflate(10), start, sweep, false, paint);
      start += sweep;
    }
  }
  @override
  bool shouldRepaint(covariant _ExpensePiePainter oldDelegate) => oldDelegate.values != values || oldDelegate.colors != colors;
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white70
                    : const Color(0xff667085),
                fontSize: 12,
              )),
        ],
      );
}

String _shortDate(DateTime date) =>
    '${date.day} ${_monthName(date.month).substring(0, 3)} ${date.year}';

String _monthName(int month) => const [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ][month - 1];
