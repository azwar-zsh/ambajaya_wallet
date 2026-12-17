# ambajaya_wallet

> Nama aplikasi dan deskripsi singkat. Contoh: dompet digital untuk mencatat
> pemasukan dan pengeluaran harian.

## Anggota Kelompok & Pembagian Tugas

| Nama | NIM | Tugas |
| --- | --- | --- |
| _(isi)_ | _(isi)_ | _(mis. UI / halaman)_ |
| _(isi)_ | _(isi)_ | _(mis. state management / Provider)_ |
| _(isi)_ | _(isi)_ | _(mis. API & Firebase)_ |
| _(isi)_ | _(isi)_ | _(mis. storage & testing)_ |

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

## Endpoint API yang Dipakai

| Method | Endpoint | Keterangan |
| --- | --- | --- |
| _(GET)_ | _(https://...)_ | _(keterangan)_ |
| _(POST)_ | _(https://...)_ | _(keterangan)_ |

## Struktur Data Firestore

_(Contoh: jelaskan koleksi dan field-nya)_

```
users/{uid}
  ├─ name: string
  ├─ email: string
  └─ balance: number

transactions/{id}
  ├─ uid: string
  ├─ amount: number
  ├─ type: string   // "income" | "expense"
  └─ createdAt: timestamp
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

## Catatan Kontribusi

- Setiap permintaan (perubahan) dilakukan dengan commit yang bermakna
  dengan pesan commit yang deskriptif.
- Beri tag versi pada rilis akhir, misalnya `v1.0.0`.

```bash
git add .
git commit -m "feat: tambahkan halaman login"
git tag v1.0.0
```
