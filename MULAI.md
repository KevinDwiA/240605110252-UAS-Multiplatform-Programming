# DompetKu UAS

Ekstrak ke folder tersendiri, buka folder yang berisi pubspec.yaml di VS Code. Aktifkan Developer Mode Windows jika belum.

## Chrome
```powershell
flutter pub get
dart run sqflite_common_ffi_web:setup
flutter run -d chrome --web-port=8080
```
Atau jalankan `powershell -ExecutionPolicy Bypass -File .\SETUP_WEB.ps1`. Worker dan WASM dihasilkan oleh setup; belum disertakan. Gunakan port yang sama untuk penyimpanan browser; data tidak otomatis disinkronkan dengan Android.

## Android
```powershell
flutter pub get
flutter devices
flutter run -d ID_ANDROID
```
Ganti ID_ANDROID dengan ID dari flutter devices.

## Validasi
`flutter analyze`, `flutter test`, lalu uji tambah/edit/hapus transaksi dan statistik. Flutter SDK tidak tersedia di lingkungan pembuat ZIP sehingga build dan tes belum dijalankan.

## Fitur final
Beranda, riwayat (filter dan pencarian), statistik bulanan, target tabungan CRUD, sembunyikan saldo, insight berbasis anggaran, salin CSV hasil filter, dark mode. Target tabungan dicatat terpisah dan tidak mengurangi saldo transaksi. Tidak ada sinkronisasi cloud.
