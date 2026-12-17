# Ambajaya Wallet

> Dompet digital untuk mencatat pemasukan dan pengeluaran harian.

## Anggota Kelompok 
| Nama | NIM | 
| --- | --- | 
| _(isi)_ | _(isi)_ | 
| _(isi)_ | _(isi)_ | 
| _(isi)_ | _(isi)_ |
| _(isi)_ | _(isi)_ | 

## Daftar Fitur

- _(contoh: login & registrasi)_
- _(contoh: tambah transaksi)_
- _(contoh: lihat ringkasan saldo)_

## Cara Menjalankan Aplikasi

```bash
flutter pub get
flutter run
```

## Cara Menjalankan Test

```bash
# Unit test
flutter test test/unit

# Widget test
flutter test test/widget

# Semua test
flutter test

# Integration test
flutter test integration_test

```

## Struktur Folder

```
ambajaya_wallet/
  lib/
    main.dart
    auth_gate.dart
    models/       # model data
    states/       # ChangeNotifier untuk Provider
    services/     # API, Firebase, repository
    storage/      # shared_preferences dan SQLite
    pages/        # halaman aplikasi
  test/
    helpers/      # fake / dummy data
    unit/         # unit test
    widget/       # widget test
  integration_test/
  tool/           # skrip rilis, opsional
  README.md
```
