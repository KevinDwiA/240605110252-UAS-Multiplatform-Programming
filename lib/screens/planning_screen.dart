import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/currency_helper.dart';

class PlanningScreen extends StatefulWidget {
  const PlanningScreen({super.key});
  @override
  State<PlanningScreen> createState() => _PlanningScreenState();
}
class _PlanningScreenState extends State<PlanningScreen> {
  static const key = 'dompetku_goals_v1';
  List<Map<String, dynamic>> goals = [];
  bool loading = true, busy = false;
  String? error;
  String money(num n) => CurrencyHelper.formatRupiah(n.toDouble());
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final list = (jsonDecode(p.getString(key) ?? '[]') as List)
          .map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (mounted) setState(() { goals = list; loading = false; error = null; });
    } catch (e) { if (mounted) setState(() { loading = false; error = '$e'; }); }
  }
  Future<void> save(List<Map<String, dynamic>> next) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final p = await SharedPreferences.getInstance();
      if (!await p.setString(key, jsonEncode(next))) throw StateError('Gagal menyimpan');
      if (mounted) setState(() => goals = next);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> edit([int? index]) async {
    final old = index == null ? null : goals[index];
    final result = await showDialog<Map<String, dynamic>>(context: context,
      builder: (_) => _GoalDialog(initial: old));
    if (result == null || !mounted) return;
    final next = [...goals];
    if (index == null) { next.add(result); } else { next[index] = result; }
    await save(next);
  }
  Future<void> remove(int index) async {
    final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Hapus target?'), content: Text(goals[index]['name'] as String),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
      FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus'))]));
    if (yes == true && mounted) { await save([...goals]..removeAt(index)); }
  }
  @override
  Widget build(BuildContext context) {
    final total = goals.fold<double>(0, (a, g) => a + (g['saved'] as num).toDouble());
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) return Center(child: FilledButton(onPressed: load, child: const Text('Coba lagi')));
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text('Rencana masa depan', style: Theme.of(context).textTheme.headlineSmall),
      const Text('Catat target dan perkembangan tabungan secara terpisah dari saldo transaksi.'),
      const SizedBox(height: 16),
      Card(color: Theme.of(context).colorScheme.primaryContainer, child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Total tabungan tercatat'), Text(money(total), style: Theme.of(context).textTheme.headlineMedium), Text('${goals.length} target tabungan')]))),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: busy ? null : () => edit(), icon: const Icon(Icons.add), label: const Text('Buat target baru')),
      if (goals.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Mulai dari target dana darurat, kuliah, atau liburan.'))),
      for (int i = 0; i < goals.length; i++) _goalCard(i),
    ]);
  }
  Widget _goalCard(int i) {
    final g = goals[i]; final target = (g['target'] as num).toDouble(); final saved = (g['saved'] as num).toDouble();
    final ratio = (saved / target).clamp(0.0, 1.0).toDouble();
    final remaining = (target - saved).clamp(0.0, double.infinity);
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const Icon(Icons.flag_outlined), const SizedBox(width: 8), Expanded(child: Text(g['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold))), IconButton(onPressed: busy ? null : () => remove(i), icon: const Icon(Icons.delete_outline))]),
      Text('${money(saved)} / ${money(target)}'), const SizedBox(height: 8), LinearProgressIndicator(value: ratio, minHeight: 10), const SizedBox(height: 8),
      Text(ratio >= 1 ? 'Target tercapai!' : 'Sisa ${money(remaining)} • ${(ratio*100).round()}%'),
      TextButton.icon(onPressed: busy ? null : () => edit(i), icon: const Icon(Icons.edit_outlined), label: const Text('Update target / tabungan')),
    ])));
  }
}
class _GoalDialog extends StatefulWidget {
  final Map<String, dynamic>? initial;
  const _GoalDialog({this.initial});
  @override State<_GoalDialog> createState() => _GoalDialogState();
}
class _GoalDialogState extends State<_GoalDialog> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.initial?['name'] as String? ?? '');
  late final target = TextEditingController(text: widget.initial?['target']?.toString() ?? '');
  late final saved = TextEditingController(text: widget.initial?['saved']?.toString() ?? '0');
  @override void dispose() { name.dispose(); target.dispose(); saved.dispose(); super.dispose(); }
  String? validate(String? s, bool positive) { final n = double.tryParse(s ?? ''); return n == null || !n.isFinite || n < 0 || (positive && n == 0) ? 'Nominal tidak valid' : null; }
  @override Widget build(BuildContext context) => AlertDialog(scrollable: true, title: const Text('Target tabungan'), content: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
    TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Nama target'), validator: (s) => (s ?? '').trim().isEmpty ? 'Wajib diisi' : null),
    TextFormField(controller: target, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Target (Rp)'), validator: (s) => validate(s, true)),
    TextFormField(controller: saved, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sudah ditabung (Rp)'), validator: (s) => validate(s, false)),
  ])), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')), FilledButton(onPressed: () { if (form.currentState!.validate()) Navigator.pop(context, {'name':name.text.trim(),'target':double.parse(target.text),'saved':double.parse(saved.text)}); }, child: const Text('Simpan'))]);
}
