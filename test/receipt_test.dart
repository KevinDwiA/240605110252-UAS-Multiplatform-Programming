import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:dompetku_uts/database/database_helper.dart';
import 'package:dompetku_uts/models/transaction_item.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  sqfliteFfiInit();

  databaseFactory = databaseFactoryFfi;

  final helper = DatabaseHelper.instance;

  DatabaseHelper.databaseName = 'test_receipt_v2.db';

  setUp(() async {
    final db = await helper.database;
    await db.delete('transactions');
  });

  tearDownAll(() async {
    await helper.close();
  });

  test(
    'Bukti transaksi dapat disimpan, diganti, dan dihapus',
    () async {
      final item = TransactionItem(
        categoryId: 5,
        type: 'expense',
        amount: 25000,
        transactionDate: '2026-12-18',
      );

      final photo = Uint8List.fromList([1, 2, 3]);

      final id = await helper.insertTransaction(
        item,
        receipt: photo,
      );

      await helper.close();

      expect(
        await helper.getReceipt(id),
        photo,
      );

      final edited = item.copyWith(
        id: id,
        amount: 30000,
      );

      await helper.updateTransaction(edited);

      expect(
        await helper.getReceipt(id),
        photo,
      );

      expect(
        (await helper.getAllTransactions()).single.amount,
        30000,
      );

      final newPhoto = Uint8List.fromList([4, 5]);

      await helper.updateTransaction(
        edited,
        receipt: newPhoto,
        replaceReceipt: true,
      );

      expect(
        await helper.getReceipt(id),
        newPhoto,
      );

      await helper.updateTransaction(
        edited,
        replaceReceipt: true,
      );

      expect(
        await helper.getReceipt(id),
        isNull,
      );

      await helper.deleteTransaction(id);

      expect(
        await helper.getReceipt(id),
        isNull,
      );
    },
  );

  test(
    'Menolak foto yang melebihi batas ukuran',
    () async {
      final item = TransactionItem(
        categoryId: 5,
        type: 'expense',
        amount: 1000,
        transactionDate: '2026-12-18',
      );

      await expectLater(
        helper.insertTransaction(
          item,
          receipt: Uint8List(
            DatabaseHelper.maxReceiptBytes + 1,
          ),
        ),
        throwsArgumentError,
      );
    },
  );
}