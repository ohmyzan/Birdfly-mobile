# Panduan Development

Panduan ini membantu menyiapkan BirdFly secara lokal, menjalankan pemeriksaan, dan memastikan commit Git dikaitkan ke akun GitHub yang benar.

## Prasyarat

- Flutter SDK dengan Dart SDK yang memenuhi constraint proyek (`^3.12.1`).
- Editor dan toolchain platform yang sesuai, misalnya Android Studio untuk Android atau Xcode pada macOS untuk iOS.
- Perangkat/emulator untuk aplikasi mobile atau Chrome untuk menjalankan versi web.
- Kunci API Gemini untuk menguji identifikasi dan pengayaan spesies.

## Menyiapkan proyek

1. Clone repositori dan masuk ke direktori proyek:

   ```bash
   git clone https://github.com/ohmyzan/Birdfly-mobile.git
   cd Birdfly-mobile
   ```

2. Pasang dependensi:

   ```bash
   flutter pub get
   ```

3. Buat `.env` dari `.env.example`.

   PowerShell:

   ```powershell
   Copy-Item .env.example .env
   ```

   macOS/Linux:

   ```bash
   cp .env.example .env
   ```

4. Isi `GEMINI_API_KEY` di `.env`. `GEMINI_API_KEY_BACKUP` opsional. Jangan commit `.env` atau memakai kunci produksi yang tidak dibatasi di aplikasi klien. Baca [Integrasi API](API_INTEGRATION.md#konfigurasi-kunci) untuk catatan keamanan.

## Menjalankan dan memeriksa

Jalankan pada perangkat atau emulator yang aktif:

```bash
flutter run
```

Jalankan versi web di Chrome:

```bash
flutter run -d chrome
```

Sebelum mengirim perubahan, jalankan:

```bash
flutter analyze
flutter test
```

## Mengatur identitas Git

Atur nama dan email hanya untuk repositori ini jika akun pada komputer dipakai untuk beberapa proyek:

```bash
git config user.name "Nama Anda"
git config user.email "email-terverifikasi-atau-alamat-noreply-GitHub"
```

GitHub mengaitkan commit berdasarkan alamat email commit, bukan hanya `user.name`. Gunakan alamat yang telah diverifikasi di akun GitHub atau alamat `noreply` yang disediakan akun tersebut. Jangan mencantumkan email pribadi di dokumentasi publik.

Periksa remote repositori sebelum melakukan push:

```bash
git remote -v
git status
```

Clone dari URL proyek biasanya sudah mengatur remote `origin`. Jangan menambahkan remote kedua dengan nama yang sama.

## Alur kontribusi yang disarankan

1. Buat branch untuk perubahan.
2. Implementasikan perubahan sekecil dan sejelas mungkin.
3. Jalankan `flutter analyze` dan `flutter test`.
4. Tinjau `git diff` untuk memastikan hanya file yang dimaksud berubah.
5. Commit perubahan dan kirim melalui pull request sesuai akses repositori.

Untuk konteks struktur dan alur fitur, lihat [Arsitektur](ARCHITECTURE.md) dan [Alur Kerja Fitur](WORKFLOW.md).
