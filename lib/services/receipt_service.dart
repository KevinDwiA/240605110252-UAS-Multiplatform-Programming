import 'dart:ui' as ui;

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../database/database_helper.dart';

class ReceiptException implements Exception {
  final String message;

  const ReceiptException(this.message);

  @override
  String toString() => message;
}

class ReceiptService {
  static final ImagePicker _picker = ImagePicker();

  static Uint8List? recoveredPhoto;
  static String? recoveryError;

  static bool get supportsCamera =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<Uint8List> _readPhoto(XFile file) async {
    if (await file.length() >
        DatabaseHelper.maxReceiptBytes) {
      throw const ReceiptException(
        'Foto maksimal 1 MB. Pilih foto yang lebih kecil.',
      );
    }

    final bytes = await file.readAsBytes();

    if (bytes.isEmpty ||
        bytes.lengthInBytes >
            DatabaseHelper.maxReceiptBytes) {
      throw const ReceiptException(
        'Foto kosong atau melebihi 1 MB.',
      );
    }

    try {
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 900,
      );

      try {
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
    } catch (_) {
      throw const ReceiptException(
        'Format foto tidak didukung. Pilih JPG atau PNG.',
      );
    }

    return bytes;
  }

  // Mengambil foto dari kamera atau galeri

  static Future<Uint8List?> pick(
    ImageSource source,
  ) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 75,
        requestFullMetadata: false,
      );

      if (file == null) return null;

      return await _readPhoto(file);
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();

      if (code.contains('access') ||
          code.contains('permission') ||
          code.contains('restricted') ||
          code.contains('denied')) {
        throw const ReceiptException(
          'Akses kamera atau galeri ditolak. '
          'Periksa izin aplikasi di pengaturan perangkat.',
        );
      }

      throw const ReceiptException(
        'Kamera atau galeri tidak tersedia. '
        'Silakan coba kembali.',
      );
    }
  }

  // Memulihkan foto ketika Activity Android dihentikan

  static Future<void> recoverLostPhoto() async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    try {
      final response = await _picker.retrieveLostData();

      if (response.isEmpty) return;

      final files = response.files;

      if (files != null && files.isNotEmpty) {
        recoveredPhoto = await _readPhoto(files.first);
      } else {
        recoveryError =
            'Foto sebelumnya tidak dapat dipulihkan. '
            'Silakan pilih ulang.';
      }
    } catch (_) {
      recoveryError =
          'Foto sebelumnya tidak dapat dipulihkan. '
          'Silakan pilih ulang.';
    }
  }
}