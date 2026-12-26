import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

String dayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

String monthKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}';

String money(num amount) =>
    '₹${amount.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',')}';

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
  });

  final String id;
  final String name;
  final double amount;
  final int day;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'amount': amount,
        'day': day,
      };

  factory RecurringBill.fromJson(Map<String, dynamic> json) => RecurringBill(
        id: json['id'] as String,
        name: json['name'] as String,
        amount: (json['amount'] as num).toDouble(),
        day: (json['day'] as num).toInt(),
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
        budget = (data['budget'] as num?)?.toDouble() ?? 0;
        rate = (data['rate'] as num?)?.toDouble() ?? 24.69;
        darkMode = data['darkMode'] as bool? ?? false;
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
  double budget = 0;
  double rate = 24.69;
  bool darkMode = false;

  Future<void> _save() async {
    await _prefs.setString(
      'money_view_data',
      jsonEncode({
        'entries': entries.map((item) => item.toJson()).toList(),
        'goals': goals.map((item) => item.toJson()).toList(),
        'bills': bills.map((item) => item.toJson()).toList(),
        'remittances': remittances.map((item) => item.toJson()).toList(),
        'budget': budget,
        'rate': rate,
        'darkMode': darkMode,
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
        'budget': budget,
        'rate': rate,
        'darkMode': darkMode,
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
    if (decoded['rate'] is num || decoded['fx'] is num) {
      rate = ((decoded['rate'] ?? decoded['fx']) as num).toDouble();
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

  Future<void> saveRate(double value) async {
    rate = value;
    await _save();
  }

  Future<void> toggleTheme() async {
    darkMode = !darkMode;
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

  Future<void> addBill(String name, double amount, int day) async {
    bills.add(
      RecurringBill(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name,
        amount: amount,
        day: day,
      ),
    );
    await _save();
  }

  Future<void> deleteBill(RecurringBill bill) async {
    bills.removeWhere((item) => item.id == bill.id);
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
  runApp(MoneyViewApp(store: MoneyStore(prefs)));
}

class MoneyViewApp extends StatelessWidget {
  const MoneyViewApp({super.key, required this.store});
  final MoneyStore store;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: store,
        builder: (context, _) => MaterialApp(
          title: 'Pocket Money',
          debugShowCheckedModeBanner: false,
          themeMode: store.darkMode ? ThemeMode.dark : ThemeMode.light,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xffd99a1e),
              surface: const Color(0xfff2f5f3),
            ),
            scaffoldBackgroundColor: const Color(0xfff2f5f3),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xffeab308),
              brightness: Brightness.dark,
              surface: const Color(0xff1e293b),
            ),
            useMaterial3: true,
          ),
          home: HomePage(store: store),
        ),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.store});
  final MoneyStore store;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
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
    selectedDay = DateTime.now();
    selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
    budgetController.text =
        widget.store.budget == 0 ? '' : widget.store.budget.toStringAsFixed(0);
    exchangeRateController.text = widget.store.rate.toStringAsFixed(2);
  }

  @override
  void dispose() {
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
    final pages = [_todayPage(), _monthPage(), _planPage(), _exchangePage()];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pocket Money'),
        actions: [
          IconButton(
            tooltip: 'Backup and restore',
            onPressed: _backupDialog,
            icon: const Icon(Icons.backup_outlined),
          ),
          IconButton(
            tooltip: 'Toggle theme',
            onPressed: widget.store.toggleTheme,
            icon: Icon(
              widget.store.darkMode
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
          ),
        ],
      ),
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (index) => setState(() => tab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            label: 'Today',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            label: 'Month',
          ),
          NavigationDestination(icon: Icon(Icons.flag_outlined), label: 'Plan'),
          NavigationDestination(
            icon: Icon(Icons.currency_exchange),
            label: 'SAR / INR',
          ),
        ],
      ),
    );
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
          title: 'Monthly budget',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: budgetController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: false,
                ),
                decoration: const InputDecoration(
                  labelText: 'Budget (₹)',
                  prefixIcon: Icon(Icons.savings_outlined),
                ),
                onSubmitted: (value) => _updateBudget(value),
              ),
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
          title: 'Spending by category',
          child: categoryEntries.isEmpty
              ? const Text('Add expenses to see category totals.')
              : Column(
                  children: [
                    for (final item in categoryEntries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(child: Text(item.key)),
                            SizedBox(
                              width: 110,
                              child: LinearProgressIndicator(
                                value: expenses > 0
                                    ? (item.value / expenses)
                                        .clamp(0, 1)
                                        .toDouble()
                                    : 0,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(money(item.value)),
                          ],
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
                                onPressed: () => widget.store.deleteBill(bill),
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

  Widget _exchangePage() {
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
                    onEditingComplete: () {
                      if (enteredRate > 0 && enteredRate < 10000) {
                        widget.store.saveRate(enteredRate);
                      }
                    },
                  ),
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
      await widget.store.saveEntry(result);
      setState(() => selectedDay = date);
    }
    amountController.dispose();
    noteController.dispose();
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
    final day = TextEditingController(text: '18');
    final result = await showDialog<(String, double, int)>(
      context: context,
      builder: (context) => AlertDialog(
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
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Amount (₹)'),
            ),
            TextField(
              controller: day,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Due day (1-31)'),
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
              final parsedAmount = double.tryParse(amount.text);
              final parsedDay = int.tryParse(day.text);
              if (name.text.trim().isNotEmpty &&
                  parsedAmount != null &&
                  parsedAmount > 0 &&
                  parsedDay != null &&
                  parsedDay >= 1 &&
                  parsedDay <= 31) {
                Navigator.pop(context, (
                  name.text.trim(),
                  parsedAmount,
                  parsedDay,
                ));
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (result != null) {
      await widget.store.addBill(result.$1, result.$2, result.$3);
    }
    name.dispose();
    amount.dispose();
    day.dispose();
  }

  void _updateBudget(String value) {
    final parsed = double.tryParse(value) ?? 0;
    if (parsed >= 0) widget.store.saveBudget(parsed);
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

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

Widget _hero(BuildContext context, {required Widget child}) => Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      decoration: BoxDecoration(
        color: const Color(0xff12263a),
        borderRadius: BorderRadius.circular(18),
        border: const Border(
          bottom: BorderSide(color: Color(0xffd99a1e), width: 4),
        ),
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
