
# DompetKu — UAS Pemrograman Multiplatform

DompetKu merupakan aplikasi pencatatan keuangan pribadi berbasis Flutter yang dikembangkan untuk memenuhi tugas Ujian Akhir Semester (UAS) Pemrograman Multiplatform.

## Identitas Mahasiswa

| Keterangan | Informasi |
| --- | --- |
| Nama | Muhamad Kevin Dwi Arisandi |
| NIM | 240605110252 |
| Kelas | A |
| Program Studi | Teknik Informatika |
| Mata Kuliah | Pemrograman Multiplatform |
| Universitas | UIN Maulana Malik Ibrahim Malang |

## Deskripsi Aplikasi

DompetKu dirancang untuk membantu pengguna mencatat pemasukan dan pengeluaran, memantau kondisi keuangan, mengelola anggaran bulanan, serta menentukan target tabungan.

Aplikasi menggunakan SQLite dan SharedPreferences sebagai media penyimpanan data lokal sehingga fungsi utama aplikasi dapat digunakan tanpa koneksi internet.

## Fitur Utama

- Dashboard keuangan.
- Pencatatan pemasukan dan pengeluaran.
- Tambah, edit, dan hapus transaksi.
- Kategori transaksi.
- Pencarian dan filter riwayat transaksi.
- Statistik keuangan.
- Pengelolaan anggaran bulanan.
- Target tabungan.
- Tema terang dan gelap.
- Penyalinan data transaksi dalam format CSV.
- Foto bukti transaksi.

## Pengembangan UTS ke UAS

Pengembangan pada UAS berfokus pada pemanfaatan kemampuan perangkat mobile melalui fitur foto bukti transaksi.

| Aspek | UTS | UAS |
| --- | --- | --- |
| Pencatatan transaksi | Tersedia | Dipertahankan |
| SQLite | Tersedia | Ditambahkan penyimpanan foto |
| SharedPreferences | Tersedia | Dipertahankan |
| Asynchronous Programming | Tersedia | Diintegrasikan dengan akses foto |
| Kamera | Belum tersedia | Pengambilan foto bukti transaksi |
| Galeri | Belum tersedia | Pemilihan foto bukti transaksi |
| Preview foto | Belum tersedia | Menampilkan foto transaksi |
| Pengelolaan foto | Belum tersedia | Tambah, ganti, dan hapus foto |

## Device Capabilities

### Kamera

Pengguna dapat mengambil foto struk atau bukti pembayaran secara langsung menggunakan kamera perangkat.

### Galeri

Pengguna dapat memilih gambar bukti transaksi dari galeri perangkat.

### Pengelolaan Bukti Transaksi

Foto dapat ditampilkan, diperbesar, diganti, dan dihapus melalui halaman tambah atau edit transaksi. Foto bersifat opsional dengan ukuran maksimal 1 MB.

Pada platform web, pengguna dapat memilih gambar melalui pemilih berkas. Akses kamera melalui fitur ini tersedia pada perangkat Android dan iOS.

## Asynchronous Programming

Aplikasi menerapkan Future, async, dan await untuk menjalankan proses pembacaan database, penyimpanan transaksi, pengambilan foto, serta pembacaan preferensi pengguna.

Penanganan kesalahan dilakukan menggunakan try-catch dan informasi melalui SnackBar.

## Data Persistence

### SQLite

Digunakan untuk menyimpan:
- Kategori transaksi.
- Data pemasukan dan pengeluaran.
- Tanggal dan catatan transaksi.
- Foto bukti transaksi.

Foto bukti transaksi disimpan menggunakan tipe data BLOB. Database menggunakan versi 2 dengan mekanisme migrasi dari versi sebelumnya.

### SharedPreferences

Digunakan untuk menyimpan:
- Preferensi tema aplikasi.
- Anggaran bulanan.
- Target tabungan.

## Teknologi dan Package

| Teknologi / Package | Kegunaan |
| --- | --- |
| Flutter | Framework pengembangan aplikasi |
| Dart | Bahasa pemrograman |
| sqflite | Penyimpanan database SQLite |
| sqflite_common_ffi_web | Dukungan SQLite pada web |
| shared_preferences | Penyimpanan preferensi pengguna |
| image_picker | Akses kamera dan galeri |
| intl | Format mata uang dan tanggal |
| path | Pengelolaan lokasi database |
| cupertino_icons | Ikon antarmuka |
| flutter_lints | Analisis kode program |

## Struktur Project

```text
lib/
├── main.dart
├── database/
│   ├── database_helper.dart
│   ├── platform_database.dart
│   ├── platform_database_native.dart
│   └── platform_database_web.dart
├── models/
│   ├── category.dart
│   └── transaction_item.dart
├── screens/
│   ├── planning_screen.dart
│   ├── statistics_screen.dart
│   └── transaction_form_screen.dart
└── services/
    ├── budget_preference_service.dart
    ├── currency_helper.dart
    ├── receipt_service.dart
    └── theme_preference_service.dart
```

## Cara Menjalankan Aplikasi

### Prasyarat

- Flutter SDK
- Dart SDK
- Android SDK
- Visual Studio Code atau Android Studio
- Perangkat Android API 24 atau lebih baru, emulator, atau Google Chrome

### Instalasi Dependensi

Buka direktori project melalui terminal, kemudian jalankan:

```bash
flutter pub get
```

### Menjalankan Aplikasi

```bash
flutter devices
flutter run
```

### Menjalankan pada Web

```bash
flutter run -d chrome
```

### Build APK

```bash
flutter build apk --release
```

## Referensi

- https://flutter.dev/
- https://dart.dev/
- https://pub.dev/packages/sqflite
- https://pub.dev/packages/shared_preferences
- https://pub.dev/packages/image_picker
