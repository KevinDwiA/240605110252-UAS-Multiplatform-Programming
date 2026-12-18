import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/database_helper.dart';
import '../models/transaction_item.dart';
import '../services/currency_helper.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late Future<List<TransactionItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
  }

  Future<List<TransactionItem>> _fetch() => DatabaseHelper.instance
      .getAllTransactions(monthPrefix: DateFormat('yyyy-MM').format(_month));

  void _moveMonth(int offset) {
    setState(() {
      _month = DateTime(_month.year, _month.month + offset);
      _future = _fetch();
    });
  }

  Future<void> _refresh() async {
    final next = _fetch();
    setState(() => _future = next);
    try { await next; } catch (_) { /* FutureBuilder displays the error. */ }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Statistik Keuangan')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                IconButton(tooltip: 'Bulan sebelumnya', onPressed: () => _moveMonth(-1), icon: const Icon(Icons.chevron_left)),
                Expanded(child: Text(DateFormat('MMMM yyyy', 'id_ID').format(_month), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium)),
                IconButton(tooltip: 'Bulan berikutnya', onPressed: () => _moveMonth(1), icon: const Icon(Icons.chevron_right)),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<TransactionItem>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Padding(padding: const EdgeInsets.all(16), child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Gagal memuat statistik.'), const SizedBox(height: 8), FilledButton(onPressed: _refresh, child: const Text('Coba lagi'))])));
                }
                final items = snapshot.data ?? <TransactionItem>[];
                double income = 0, expense = 0;
                final categories = <int, double>{};
                final names = <int, String>{};
                final icons = <int, String>{};
                for (final item in items) {
                  if (item.type == 'income') {
                    income += item.amount;
                  } else if (item.type == 'expense') {
                    expense += item.amount;
                    categories.update(item.categoryId, (v) => v + item.amount, ifAbsent: () => item.amount);
                    names[item.categoryId] = item.categoryName ?? 'Kategori';
                    icons[item.categoryId] = item.categoryIcon ?? '';
                  }
                }
                final sorted = categories.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
                final scheme = Theme.of(context).colorScheme;
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    children: [
                      Card(
                        color: scheme.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Selisih keuangan periode ini', style: TextStyle(color: scheme.onPrimaryContainer)),
                            const SizedBox(height: 8),
                            Text(CurrencyHelper.formatRupiah(income - expense), style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: scheme.onPrimaryContainer, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            Text('${items.length} transaksi', style: TextStyle(color: scheme.onPrimaryContainer)),
                          ]),
                        ),
                      ),
                      _metric('Total pemasukan', income, Icons.arrow_downward, scheme.primary),
                      _metric('Total pengeluaran', expense, Icons.arrow_upward, scheme.error),
                      const SizedBox(height: 20),
                      Text('Pengeluaran per kategori', style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      if (expense <= 0)
                        const Card(child: Padding(padding: EdgeInsets.all(24), child: Text('Belum ada pengeluaran pada periode ini.', textAlign: TextAlign.center)))
                      else
                        ...sorted.map((entry) {
                          final fraction = (entry.value / expense).clamp(0.0, 1.0).toDouble();
                          return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [Icon(CurrencyHelper.getCategoryIconData(icons[entry.key]!), color: scheme.primary), const SizedBox(width: 8), Expanded(child: Text(names[entry.key]!, style: const TextStyle(fontWeight: FontWeight.bold)))]),
                            const SizedBox(height: 8),
                            Text('${CurrencyHelper.formatRupiah(entry.value)} • ${(fraction * 100).toStringAsFixed(1)}%'),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(value: fraction, minHeight: 8),
                          ])));
                        }),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, double value, IconData icon, Color color) => Card(
    child: ListTile(
      leading: Icon(icon, color: color),
      title: Text(label),
      subtitle: Text(CurrencyHelper.formatRupiah(value), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
    ),
  );
}
