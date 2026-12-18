import 'package:flutter/material.dart';
import 'database/platform_database.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'database/database_helper.dart';
import 'models/category.dart' as model;
import 'models/transaction_item.dart';
import 'screens/transaction_form_screen.dart';
import 'screens/statistics_screen.dart';
import 'screens/planning_screen.dart';
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData;
import 'services/budget_preference_service.dart';
import 'services/currency_helper.dart';
import 'services/theme_preference_service.dart';
import 'services/receipt_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  configureDatabase();

  await ReceiptService.recoverLostPhoto();

  await initializeDateFormatting('id_ID');

  bool dark = false;

  try {
    dark = await ThemePreferenceService.isDarkMode();
  } catch (e) {
    debugPrint('Preferensi tema gagal dimuat: $e');
  }

  runApp(
    DompetKuApp(
      initialDarkMode: dark,
    ),
  );
}

class DompetKuApp extends StatefulWidget {
  final bool initialDarkMode;
  const DompetKuApp({super.key, required this.initialDarkMode});
  @override
  State<DompetKuApp> createState() => _DompetKuAppState();
}

class _DompetKuAppState extends State<DompetKuApp> {
  final messengerKey = GlobalKey<ScaffoldMessengerState>();
  late bool _dark = widget.initialDarkMode;

  Future<void> _setDark(bool value) async {
    try {
      final saved = await ThemePreferenceService.setDarkMode(value);
      if (!saved) throw StateError('Preferensi tidak tersimpan');
      if (mounted) setState(() => _dark = value);
    } catch (e) {
      messengerKey.currentState?.showSnackBar(SnackBar(content: Text('Gagal menyimpan tema: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      scaffoldMessengerKey: messengerKey,
      title: 'DompetKu',
      debugShowCheckedModeBanner: false,
      themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff087f75)),
        useMaterial3: true,
        cardTheme: const CardThemeData(elevation: 0, margin: EdgeInsets.symmetric(vertical: 5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20)))),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)))),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff65d8c2),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        cardTheme: const CardThemeData(elevation: 0, margin: EdgeInsets.symmetric(vertical: 5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20)))),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)))),
      ),
      routes: {
        '/statistics': (_) => const StatisticsScreen(),
        '/planning': (_) => const Scaffold(body: SafeArea(child: PlanningScreen())),
      },
      home: DashboardScreen(isDark: _dark, onThemeChanged: _setDark),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  final bool isDark;
  final ValueChanged<bool> onThemeChanged;
  const DashboardScreen({
    super.key,
    required this.isDark,
    required this.onThemeChanged,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final db = DatabaseHelper.instance;
  bool loading = true;
  String? error;
  Map<String, double> summary = {};
  List<TransactionItem> latest = [];
  double budget = 0;
  int tab = 0;
  bool hideBalance = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      final now = DateFormat('yyyy-MM').format(DateTime.now());
      final s = await db.getFinancialSummary(monthPrefix: now);
      final l = await db.getAllTransactions(limit: 5);
      final b = await BudgetPreferenceService.getMonthlyBudget();
      if (!mounted) return;
      setState(() {
        summary = s;
        latest = l;
        budget = b;
        loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          error = 'Data tidak dapat dimuat: $e';
          loading = false;
        });
      }
    }
  }

  Future<void> _openForm([TransactionItem? item]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TransactionFormScreen(existingTransaction: item),
      ),
    );
    if (changed == true) await _load();
  }

  Future<void> _budgetDialog() async {
    final c = TextEditingController(text: budget == 0 ? '' : budget.toInt().toString());
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Anggaran Bulanan'),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Batas pengeluaran (Rp)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (result == true) {
      final value = double.tryParse(c.text.trim());
      if (value == null || !value.isFinite || value < 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Anggaran harus angka tidak negatif')),
          );
        }
        return;
      }
      try {
        if (!await BudgetPreferenceService.setMonthlyBudget(value)) {
          throw StateError('Anggaran tidak tersimpan');
        }
        await _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menyimpan: $e')),
          );
        }
      }
    }
    c.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final expense = summary['monthlyExpense'] ?? 0;
    final remaining = (budget - expense).clamp(0, double.infinity).toDouble();

    if (tab != 0) {
      return Scaffold(
        bottomNavigationBar: _navigation(),
        body: SafeArea(child: switch (tab) {
          1 => TransactionsScreen(onChanged: _load),
          2 => const StatisticsScreen(),
          _ => const PlanningScreen(),
        }),
      );
    }
    return Scaffold(
      bottomNavigationBar: _navigation(),
      appBar: AppBar(
        title: const Text('DompetKu', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Statistik Keuangan',
            onPressed: () => setState(() => tab = 2),
            icon: const Icon(Icons.bar_chart),
          ),
          IconButton(
            tooltip: 'Tema gelap',
            onPressed: () => widget.onThemeChanged(!widget.isDark),
            icon: Icon(widget.isDark ? Icons.light_mode : Icons.dark_mode),
          ),
          IconButton(
            tooltip: 'Atur anggaran',
            onPressed: _budgetDialog,
            icon: const Icon(Icons.savings),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Transaksi'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
                ? ListView(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Text(error!),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: _load,
                              child: const Text('Coba lagi'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : LayoutBuilder(
                    builder: (context, constraints) => ListView(
                      padding: EdgeInsets.all(constraints.maxWidth < 360 ? 12 : 16),
                      children: [
                        Text('Ringkasan keuangan', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                        Text(DateFormat('MMMM yyyy', 'id_ID').format(DateTime.now())),
                        const SizedBox(height: 14),
                        _BalanceCard(value: summary['currentBalance'] ?? 0, hidden: hideBalance, onToggle: () => setState(() => hideBalance = !hideBalance)),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            _MetricCard('Pemasukan bulan ini', summary['monthlyIncome'] ?? 0, Colors.green),
                            _MetricCard('Pengeluaran bulan ini', expense, Colors.red),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Anggaran bulan ini', style: TextStyle(fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                Text(
                                  budget == 0
                                      ? 'Belum diatur'
                                      : '${CurrencyHelper.formatRupiah(expense)} dari ${CurrencyHelper.formatRupiah(budget)}',
                                ),
                                if (budget > 0) ...[
                                  const SizedBox(height: 8),
                                  LinearProgressIndicator(value: (expense / budget).clamp(0.0, 1.0).toDouble()),
                                  const SizedBox(height: 6),
                                  Text('Sisa: ${CurrencyHelper.formatRupiah(remaining)}'),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.bar_chart),
                            title: const Text('Statistik Keuangan'),
                            subtitle: const Text('Lihat laporan bulanan dan pengeluaran per kategori'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => setState(() => tab = 2),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _insight(expense),
                        Card(child: ListTile(leading: const Icon(Icons.flag_outlined), title: const Text('Target tabungan'), subtitle: const Text('Rencanakan tujuan finansial'), trailing: const Icon(Icons.chevron_right), onTap: () => setState(() => tab = 3))),
                        const SizedBox(height: 16),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            const Text(
                              '5 transaksi terbaru',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            TextButton(
                              onPressed: () => setState(() => tab = 1),
                              child: const Text('Lihat semua'),
                            ),
                          ],
                        ),
                        if (latest.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(child: Text('Belum ada transaksi.')),
                          )
                        else
                          ...latest.map((t) => _TransactionTile(item: t, onTap: () => _openForm(t))),
                        const SizedBox(height: 90),
                      ],
                    ),
                  ),
      ),
    );
  }
  Widget _navigation() => NavigationBar(
    selectedIndex: tab, onDestinationSelected: (i) { setState(() => tab = i); if (i == 0) _load(); },
    destinations: const [
      NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Beranda'),
      NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Riwayat'),
      NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Statistik'),
      NavigationDestination(icon: Icon(Icons.flag_outlined), label: 'Target'),
    ],
  );
  Widget _insight(double expense) {
    final income = summary['monthlyIncome'] ?? 0;
    final rate = income > 0 ? (income-expense)/income*100 : 0.0;
    final now = DateTime.now();
    final days = DateTime(now.year, now.month+1, 0).day - now.day + 1;
    final left = budget-expense;
    final message = budget <= 0 ? 'Atur batas anggaran untuk melihat batas belanja harian.' : left <= 0 ? 'Anggaran telah habis atau terlampaui.' : 'Sisa batas belanja rata-rata ${CurrencyHelper.formatRupiah(left/days)} per hari hingga akhir bulan.';
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Row(children: [Icon(Icons.auto_awesome_outlined), SizedBox(width: 8), Text('Insight keuangan', style: TextStyle(fontWeight: FontWeight.bold))]),
      const SizedBox(height: 8), Text(message), const SizedBox(height: 8),
      Text(income > 0 ? 'Rasio surplus terhadap pemasukan: ${rate.toStringAsFixed(1)}%' : 'Rasio surplus belum tersedia karena belum ada pemasukan.'),
      const SizedBox(height: 6), const Text('Estimasi berdasarkan transaksi tercatat, bukan prediksi pasti.'),
    ])));
  }
}

class _BalanceCard extends StatelessWidget {
  final double value;
  final bool hidden;
  final VoidCallback onToggle;
  const _BalanceCard({required this.value, required this.hidden, required this.onToggle});
  @override
  Widget build(BuildContext c) => Card(
        color: const Color(0xff075e57),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [const Expanded(child: Text('Saldo saat ini', style: TextStyle(color: Colors.white70))), IconButton(onPressed: onToggle, icon: Icon(hidden ? Icons.visibility_off : Icons.visibility, color: Colors.white))]),
              const SizedBox(height: 6),
              Text(
                hidden ? 'Rp ••••••' : CurrencyHelper.formatRupiah(value),
                style: Theme.of(c).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ],
          ),
        ),
      );
}

class _MetricCard extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const _MetricCard(this.label, this.value, this.color);
  @override
  Widget build(BuildContext c) => SizedBox(
        width: ((MediaQuery.sizeOf(c).width - 44) / 2).clamp(120.0, 480.0).toDouble(),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: color, fontSize: 12)),
                const SizedBox(height: 6),
                Text(
                  CurrencyHelper.formatRupiah(value),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      );
}

class _TransactionTile extends StatelessWidget {
  final TransactionItem item;
  final VoidCallback onTap;
  const _TransactionTile({required this.item, required this.onTap});
  @override
  Widget build(BuildContext c) => Card(
        child: ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            backgroundColor: Color(item.categoryColor ?? 0xff087f75).withValues(alpha: .14),
            child: Icon(CurrencyHelper.getCategoryIconData(item.categoryIcon ?? ''), color: Color(item.categoryColor ?? 0xff087f75)),
          ),
          title: Text(item.categoryName ?? 'Kategori'),
          subtitle: Text(
            '${CurrencyHelper.formatShortDate(item.transactionDate)}${item.description == null ? '' : ' • ${item.description}'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Text(
            '${item.type == 'income' ? '+' : '-'}${CurrencyHelper.formatRupiah(item.amount)}',
            style: TextStyle(
              color: item.type == 'income' ? Colors.green : Colors.red,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
}

class TransactionsScreen extends StatefulWidget {
  final Future<void> Function() onChanged;
  const TransactionsScreen({super.key, required this.onChanged});
  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final db = DatabaseHelper.instance;
  List<TransactionItem> items = [];
  List<model.Category> categories = [];
  bool loading = true;
  String? type;
  int? category;
  String month = DateFormat('yyyy-MM').format(DateTime.now());

  @override
  void initState() {
    super.initState();
    _load();
  }

  int _loadGeneration = 0;
  String? loadError;
  String search = '';
  List<TransactionItem> get visible => items.where((t) => '${t.categoryName ?? ''} ${t.description ?? ''} ${t.amount}'.toLowerCase().contains(search.toLowerCase())).toList();
  Future<void> _copyCsv() async {
    String quote(String v) { final safe = RegExp(r'^[=+@-]').hasMatch(v) ? "'$v" : v; return '"${safe.replaceAll('"', '""')}"'; }
    final rows = ['Tanggal,Tipe,Kategori,Nominal,Catatan', ...visible.map((t) => [t.transactionDate,t.type,t.categoryName ?? '',t.amount.toString(),t.description ?? ''].map(quote).join(','))];
    try { await Clipboard.setData(ClipboardData(text: rows.join('\n'))); if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('CSV disalin. Tempel ke file atau spreadsheet.'))); } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyalin: $e'))); }
  }

  Future<void> _load() async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    setState(() { loading = true; loadError = null; });
    try {
      final t = await db.getAllTransactions(type: type, categoryId: category, monthPrefix: month);
      final c = await db.getCategories();
      if (mounted && generation == _loadGeneration) {
        setState(() {
          items = t;
          categories = c;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted && generation == _loadGeneration) setState(() { loading = false; loadError = 'Gagal memuat: $e'; });
    }
  }

  Future<void> _edit(TransactionItem? t) async {
    final x = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => TransactionFormScreen(existingTransaction: t)),
    );
    if (x == true) {
      await _load();
      await widget.onChanged();
    }
  }

  Future<void> _delete(TransactionItem t) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus transaksi?'),
        content: const Text('Transaksi yang dihapus tidak dapat dikembalikan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yes == true && t.id != null) {
      try {
        await db.deleteTransaction(t.id!);
        await _load();
        await widget.onChanged();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menghapus: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: const Text('Transaksi'), actions: [IconButton(tooltip: 'Salin CSV hasil filter', onPressed: loading || loadError != null ? null : _copyCsv, icon: const Icon(Icons.copy_outlined))]),
        floatingActionButton: FloatingActionButton(
          onPressed: () => _edit(null),
          child: const Icon(Icons.add),
        ),
        body: Column(
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(12,12,12,0), child: TextField(onChanged: (v) => setState(() => search = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Cari transaksi'))),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  DropdownButton<String?>(
                    value: type,
                    hint: const Text('Semua tipe'),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('Semua tipe')),
                      DropdownMenuItem(value: 'income', child: Text('Pemasukan')),
                      DropdownMenuItem(value: 'expense', child: Text('Pengeluaran')),
                    ],
                    onChanged: (v) {
                      setState(() => type = v);
                      _load();
                    },
                  ),
                  DropdownButton<int?>(
                    value: category,
                    hint: const Text('Semua kategori'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Semua kategori')),
                      ...categories.map((x) => DropdownMenuItem(value: x.id, child: Text(x.name))),
                    ],
                    onChanged: (v) {
                      setState(() => category = v);
                      _load();
                    },
                  ),
                  TextButton(
                    onPressed: () async {
                      final picked = await showDatePicker(context: context,
                        initialDate: DateTime.parse('$month-01'),
                        firstDate: DateTime(2020), lastDate: DateTime(2035));
                      if (!mounted || picked == null) return;
                      setState(() => month = DateFormat('yyyy-MM').format(picked));
                      await _load();
                    },
                    child: Text(month),
                  ),
                ],
              ),
            ),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : loadError != null
                      ? Center(child: FilledButton(onPressed: _load, child: Text(loadError!)))
                      : visible.isEmpty
                          ? const Center(child: Text('Tidak ada transaksi untuk filter ini.'))
                          : ListView.builder(
                          itemCount: visible.length,
                          itemBuilder: (_, i) { final item = visible[i]; return Dismissible(
                            key: ValueKey(item.id),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (_) => _delete(item).then((_) => false),
                            background: Container(
                              color: Colors.red,
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              child: const Icon(Icons.delete, color: Colors.white),
                            ),
                            child: _TransactionTile(item: item, onTap: () => _edit(item)),
                          ); },
                        ),
            ),
          ],
        ),
      );
}
