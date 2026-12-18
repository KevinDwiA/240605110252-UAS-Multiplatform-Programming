import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../database/database_helper.dart';
import '../models/category.dart' as model;
import '../models/transaction_item.dart';
import '../services/currency_helper.dart';
import '../services/receipt_service.dart';

class TransactionFormScreen extends StatefulWidget {
  final TransactionItem? existingTransaction;

  const TransactionFormScreen({
    super.key,
    this.existingTransaction,
  });

  @override
  State<TransactionFormScreen> createState() =>
      _TransactionFormScreenState();
}

class _TransactionFormScreenState
    extends State<TransactionFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _amountController = TextEditingController();
  final _descController = TextEditingController();

  String _type = 'expense';

  DateTime _selectedDate = DateTime.now();

  int? _selectedCategoryId;

  List<model.Category> _categories = [];

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isPicking = false;
  bool _isReceiptLoading = false;
  bool _receiptChanged = false;

  Uint8List? _receipt;
  String? _receiptError;

  bool get _busy =>
      _isSaving || _isPicking || _isReceiptLoading;

  bool get _isEdit =>
      widget.existingTransaction != null;

  @override
  void initState() {
    super.initState();

    final transaction = widget.existingTransaction;

    if (transaction != null) {
      _type = transaction.type;

      _amountController.text =
          transaction.amount.toInt().toString();

      _descController.text =
          transaction.description ?? '';

      _selectedCategoryId = transaction.categoryId;

      try {
        _selectedDate =
            DateTime.parse(transaction.transactionDate);
      } catch (_) {
        _selectedDate = DateTime.now();
      }
    }

    _loadCategories();
    _loadReceipt();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Memuat kategori dari SQLite

  Future<void> _loadCategories() async {
    setState(() => _isLoading = true);

    try {
      final categories =
          await DatabaseHelper.instance.getCategories(
        type: _type,
      );

      if (!mounted) return;

      setState(() {
        _categories = categories;

        if (_selectedCategoryId == null ||
            !categories.any(
              (c) => c.id == _selectedCategoryId,
            )) {
          _selectedCategoryId = categories.isNotEmpty
              ? categories.first.id
              : null;
        }

        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _categories = [];
        _selectedCategoryId = null;
        _isLoading = false;
      });

      _showMessage('Gagal memuat kategori: $e');
    }
  }

  void _onTypeChanged(String newType) {
    if (_type == newType) return;

    setState(() {
      _type = newType;
      _selectedCategoryId = null;
    });

    _loadCategories();
  }

  // Memilih tanggal transaksi

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );

    if (mounted && picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  // Membaca foto dari database

  Future<void> _loadReceipt() async {
    final id = widget.existingTransaction?.id;

    if (id == null) return;

    setState(() {
      _isReceiptLoading = true;
      _receiptError = null;
    });

    try {
      final bytes =
          await DatabaseHelper.instance.getReceipt(id);

      if (!mounted) return;

      setState(() {
        _receipt = bytes;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _receiptError =
              'Bukti transaksi gagal dimuat.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isReceiptLoading = false;
        });
      }
    }
  }

  // Mengambil foto dari kamera atau galeri

  Future<void> _pickReceipt(ImageSource source) async {
    if (_busy) return;

    setState(() {
      _isPicking = true;
    });

    try {
      final photo = await ReceiptService.pick(source);

      if (!mounted) return;

      if (photo == null) {
        _showMessage('Pemilihan foto dibatalkan.');
        return;
      }

      setState(() {
        _receipt = photo;
        _receiptChanged = true;
        _receiptError = null;
        ReceiptService.recoveryError = null;
      });
    } catch (e) {
      _showMessage('Gagal mengambil foto: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isPicking = false;
        });
      }
    }
  }

  // Menampilkan gambar dalam ukuran lebih besar

  void _showFullImage(Uint8List photo) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Bukti Transaksi',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        Navigator.pop(dialogContext);
                      },
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height:
                    MediaQuery.of(dialogContext).size.height *
                        0.55,
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Image.memory(
                    photo,
                    fit: BoxFit.contain,
                    errorBuilder: (_, error, stack) {
                      return const Center(
                        child: Text(
                          'Foto tidak dapat ditampilkan.',
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Komponen foto bukti transaksi

  Widget _receiptSection() {
    final theme = Theme.of(context);
    final photo = _receipt;
    final recovered = ReceiptService.recoveredPhoto;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: theme.dividerColor,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Bukti Transaksi',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Tambahkan foto struk atau bukti pembayaran.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),

            if (_isReceiptLoading || _isPicking)
              const Column(
                children: [
                  LinearProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Memproses foto...'),
                ],
              )
            else if (_receiptError != null)
              TextButton.icon(
                onPressed:
                    _busy ? null : _loadReceipt,
                icon: const Icon(Icons.refresh),
                label: Text(
                  '$_receiptError Coba lagi',
                ),
              )
            else if (photo != null)
              InkWell(
                borderRadius:
                    BorderRadius.circular(12),
                onTap: _busy
                    ? null
                    : () => _showFullImage(photo),
                child: ClipRRect(
                  borderRadius:
                      BorderRadius.circular(12),
                  child: Image.memory(
                    photo,
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.contain,
                    errorBuilder: (_, error, stack) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Foto tidak dapat ditampilkan.',
                        ),
                      );
                    },
                  ),
                ),
              )
            else
              Container(
                height: 145,
                decoration: BoxDecoration(
                  color: theme
                      .colorScheme.surfaceContainerHighest,
                  borderRadius:
                      BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisAlignment:
                      MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 42,
                      color:
                          theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Belum ada foto bukti transaksi',
                    ),
                    const Text(
                      'Opsional',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),

            if (ReceiptService.recoveryError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  ReceiptService.recoveryError!,
                ),
              ),

            if (recovered != null)
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () {
                        setState(() {
                          _receipt = recovered;
                          _receiptChanged = true;
                          _receiptError = null;
                          ReceiptService.recoveredPhoto =
                              null;
                        });
                      },
                icon: const Icon(Icons.restore),
                label: const Text(
                  'Gunakan foto dari sesi sebelumnya',
                ),
              ),

            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (ReceiptService.supportsCamera)
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _pickReceipt(
                              ImageSource.camera,
                            ),
                    icon: const Icon(
                      Icons.camera_alt_outlined,
                    ),
                    label: const Text('Kamera'),
                  ),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _pickReceipt(
                            ImageSource.gallery,
                          ),
                  icon: const Icon(
                    Icons.photo_library_outlined,
                  ),
                  label: const Text('Galeri'),
                ),
                if (photo != null)
                  TextButton.icon(
                    onPressed: _busy
                        ? null
                        : () {
                            setState(() {
                              _receipt = null;
                              _receiptChanged = true;
                            });
                          },
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                    ),
                    label: const Text(
                      'Hapus Foto',
                      style: TextStyle(
                        color: Colors.red,
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 8),

            Text(
              'Ukuran maksimal 1 MB. '
              'Foto disimpan secara lokal bersama transaksi.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  // Menyimpan transaksi beserta bukti foto

  Future<void> _saveTransaction() async {
    if (_busy) return;

    if (!_formKey.currentState!.validate()) return;

    if (_selectedCategoryId == null) {
      _showMessage(
        'Silakan pilih kategori terlebih dahulu.',
      );
      return;
    }

    final matchedCategory = _categories.any(
      (c) =>
          c.id == _selectedCategoryId &&
          c.type == _type,
    );

    if (!matchedCategory) {
      _showMessage(
        'Kategori tidak sesuai dengan tipe transaksi.',
      );
      return;
    }

    final amount = double.tryParse(
      _amountController.text.trim(),
    );

    if (amount == null ||
        !amount.isFinite ||
        amount <= 0) {
      _showMessage(
        'Nominal harus lebih besar dari 0.',
      );
      return;
    }

    setState(() => _isSaving = true);

    final item = TransactionItem(
      id: widget.existingTransaction?.id,
      categoryId: _selectedCategoryId!,
      type: _type,
      amount: amount,
      transactionDate: DateFormat(
        'yyyy-MM-dd',
      ).format(_selectedDate),
      description:
          _descController.text.trim().isEmpty
              ? null
              : _descController.text.trim(),
      createdAt:
          widget.existingTransaction?.createdAt,
    );

    try {
      if (!_isEdit) {
        await DatabaseHelper.instance.insertTransaction(
          item,
          receipt: _receipt,
        );
      } else {
        await DatabaseHelper.instance.updateTransaction(
          item,
          receipt: _receipt,
          replaceReceipt: _receiptChanged,
        );
      }

      if (!mounted) return;

      setState(() => _isSaving = false);

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      setState(() => _isSaving = false);

      _showMessage(
        'Gagal menyimpan transaksi: $e',
      );
    }
  }

  // Tampilan halaman tambah dan edit transaksi

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEdit
              ? 'Edit Transaksi'
              : 'Tambah Transaksi',
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => _onTypeChanged(
                                        'expense',
                                      ),
                              icon: const Icon(
                                Icons.arrow_downward,
                                size: 18,
                              ),
                              label: const Text(
                                'Pengeluaran',
                              ),
                              style:
                                  ElevatedButton.styleFrom(
                                backgroundColor:
                                    _type == 'expense'
                                        ? Colors.red.shade600
                                        : Colors.grey.shade300,
                                foregroundColor:
                                    _type == 'expense'
                                        ? Colors.white
                                        : Colors.black87,
                                padding:
                                    const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => _onTypeChanged(
                                        'income',
                                      ),
                              icon: const Icon(
                                Icons.arrow_upward,
                                size: 18,
                              ),
                              label: const Text(
                                'Pemasukan',
                              ),
                              style:
                                  ElevatedButton.styleFrom(
                                backgroundColor:
                                    _type == 'income'
                                        ? Colors.green.shade600
                                        : Colors.grey.shade300,
                                foregroundColor:
                                    _type == 'income'
                                        ? Colors.white
                                        : Colors.black87,
                                padding:
                                    const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      TextFormField(
                        controller: _amountController,
                        enabled: !_busy,
                        keyboardType:
                            TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter
                              .digitsOnly,
                        ],
                        decoration: InputDecoration(
                          labelText: 'Nominal (Rp) *',
                          hintText: 'Contoh: 50000',
                          prefixIcon: const Icon(
                            Icons.attach_money,
                          ),
                          border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(12),
                          ),
                        ),
                        validator: (value) {
                          if (value == null ||
                              value.trim().isEmpty) {
                            return 'Nominal wajib diisi';
                          }

                          final amount =
                              double.tryParse(value);

                          if (amount == null ||
                              !amount.isFinite ||
                              amount <= 0) {
                            return 'Nominal harus lebih dari 0';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      DropdownButtonFormField<int>(
                        key: ValueKey(_type),
                        initialValue:
                            _selectedCategoryId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Kategori *',
                          prefixIcon: const Icon(
                            Icons.category,
                          ),
                          border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(12),
                          ),
                        ),
                        items: _categories.map((category) {
                          return DropdownMenuItem<int>(
                            value: category.id,
                            child: Row(
                              children: [
                                Icon(
                                  CurrencyHelper
                                      .getCategoryIconData(
                                    category.icon,
                                  ),
                                  color:
                                      Color(category.color),
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    category.name,
                                    overflow:
                                        TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: _busy
                            ? null
                            : (value) {
                                setState(() {
                                  _selectedCategoryId =
                                      value;
                                });
                              },
                        validator: (value) {
                          return value == null
                              ? 'Kategori wajib dipilih'
                              : null;
                        },
                      ),

                      const SizedBox(height: 16),

                      InkWell(
                        onTap:
                            _busy ? null : _pickDate,
                        borderRadius:
                            BorderRadius.circular(12),
                        child: Container(
                          padding:
                              const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: theme.dividerColor,
                            ),
                            borderRadius:
                                BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.calendar_today,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  DateFormat(
                                    'EEEE, d MMMM yyyy',
                                    'id_ID',
                                  ).format(_selectedDate),
                                ),
                              ),
                              const Icon(
                                Icons.arrow_drop_down,
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      TextFormField(
                        controller: _descController,
                        enabled: !_busy,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText:
                              'Catatan (Opsional)',
                          hintText:
                              'Contoh: Belanja kebutuhan',
                          prefixIcon: const Icon(
                            Icons.notes,
                          ),
                          alignLabelWithHint: true,
                          border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(12),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      _receiptSection(),

                      const SizedBox(height: 24),

                      ElevatedButton(
                        onPressed: _busy
                            ? null
                            : _saveTransaction,
                        style:
                            ElevatedButton.styleFrom(
                          padding:
                              const EdgeInsets.symmetric(
                            vertical: 16,
                          ),
                          shape:
                              RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(12),
                          ),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child:
                                    CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                _isEdit
                                    ? 'Perbarui Transaksi'
                                    : 'Simpan Transaksi',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight:
                                      FontWeight.bold,
                                ),
                              ),
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}