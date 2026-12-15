# 🦜 BirdFly — Aplikasi Identifikasi Spesies Burung & Jurnal Observasi Lapangan

**BirdFly** adalah aplikasi Flutter untuk membantu mengidentifikasi burung dari foto, menjelajahi data spesies Indonesia, dan mencatat pengamatan lapangan. Identifikasi menggunakan **Google Gemini**, data taksonomi dan rekaman suara bersumber dari **iNaturalist**, sedangkan jurnal disimpan secara lokal.

---

## ✨ Fitur Utama

### 1. Identifikasi Burung dari Foto

- **Live Camera Viewfinder:** Membuka pratinjau kamera secara langsung saat tab Identifikasi dipilih, dilengkapi bingkai bidik (_viewfinder corners_), kontrol _flash_, serta opsi unggah foto dari galeri.
- **Validasi Objek & Analisis Spesies:** Menggunakan multimodal AI untuk memverifikasi apakah objek di dalam foto merupakan burung, lalu menyajikan informasi lengkap meliputi nama umum (Bahasa Indonesia), nama ilmiah (Latin), status konservasi IUCN, perkiraan ukuran tubuh dewasa, habitat, makanan utama, serta wilayah persebaran di Indonesia.
- **Multi-Model Failover & Backup API Key:** Dilengkapi mekanisme _automatic retry_ dan perpindahan model otomatis (`gemini-3.5-flash-lite` → `gemini-3.8-flash` → `gemini-3.1-pro-preview`) serta dukungan `GEMINI_API_KEY_BACKUP` untuk menjaga keandalan aplikasi saat terjadi lonjakan trafik server (_high demand_).

### 2. Katalog Burung Indonesia

- Terhubung langsung dengan **iNaturalist API v1** untuk menampilkan daftar spesies burung Indonesia beserta foto referensi, taksonomi, status konservasi IUCN, dan pengayaan deskripsi spesies.
- Dilengkapi fitur **Spesies Favorit** agar pengguna dapat menyimpan daftar spesies burung yang diminati.

### 3. Jurnal Observasi Lapangan (_Offline-First_)

- Setiap hasil identifikasi dapat disimpan ke dalam database lokal **SQLite (`sqflite`)** lengkap dengan foto tangkapan, catatan pengamatan, lokasi/koordinat peta (**Flutter Map / OpenStreetMap**), dan waktu observasi.
- Mendukung pengelolaan riwayat pengamatan (lihat detail observasi, sunting catatan, dan hapus entri).

### 4. Beranda & Profil Aktivitas Dinamis

- **Beranda:** Menyediakan akses cepat menuju kamera identifikasi, daftar **Hasil Identifikasi Saya** terbaru langsung dari jurnal lokal, serta eksplorasi burung endemik Indonesia.
- **Profil:** Menampilkan ringkasan statistik aktivitas pengguna (_Identifikasi Sukses_ dan _Spesies Favorit_), daftar spesies favorit tersimpan, serta penyuntingan profil lokal.

---

## 🛠️ Teknologi & Paket yang Digunakan

| Kategori             | Teknologi / Paket                        | Kegunaan                                                    |
| :------------------- | :--------------------------------------- | :---------------------------------------------------------- |
| **Framework**        | Flutter (Dart SDK `^3.12.1`)             | Pengembangan aplikasi lintas platform                       |
| **AI Vision & Text** | Google Gemini REST API (`http`)          | Identifikasi gambar burung & pengayaan informasi spesies    |
| **Taksonomi Alam**   | iNaturalist API v1                       | Katalog spesies burung Indonesia & data taksonomi           |
| **Kamera & Media**   | `camera`, `image_picker`, `audioplayers` | _Live camera viewfinder_, pemilihan galeri, & pemutar audio |
| **Database Lokal**   | `sqflite`, `path`                        | Penyimpanan jurnal observasi & profil secara lokal          |
| **Peta & Lokasi**    | `flutter_map`, `latlong2`                | Visualisasi peta titik observasi lapangan                   |
| **Audio Web**        | `web`                                    | Pemutaran rekaman suara di browser                           |
| **Konfigurasi**      | `flutter_dotenv`                         | Memuat konfigurasi lokal saat pengembangan                  |

---

## 📁 Struktur Proyek

<<<<<<< HEAD
Bagan struktur direktori dan penjelasan setiap bagian proyek tersedia di [Arsitektur Aplikasi](docs/ARCHITECTURE.md#struktur-proyek).
=======
```text
lib/
├── theme/
│   ├── app_colors.dart                # Central color palette for the app
│   └── app_theme.dart                 # Shared Material theme configuration
├── database/
│   └── app_database.dart               # Pengelolaan SQLite (tabel jurnal observasi & profil)
├── models/
│   ├── bird_species.dart               # Model data spesies dari katalog iNaturalist
│   ├── identification_result.dart      # Model hasil analisis AI dari Gemini
│   └── observation_journal.dart        # Model entri jurnal pengamatan lapangan
├── screens/
│   ├── main_navigation_screen.dart     # Navigasi utama & kontrol tombol shutter tengah
│   ├── home_screen.dart                # Beranda (Hero card, hasil identifikasi saya, jelajah)
│   ├── catalog_screen.dart             # Katalog spesies burung Indonesia
│   ├── species_detail_screen.dart      # Detail terpadu spesies, identifikasi, & observasi
│   ├── identification_screen.dart      # Live camera viewfinder & pratinjau foto
│   ├── journal_screen.dart             # Daftar riwayat jurnal observasi
│   └── profile_screen.dart             # Profil pengguna, statistik aktivitas, & daftar favorit
├── services/
│   ├── bird_call_player.dart            # Pemutar suara lintas platform
│   ├── bird_call_player_web.dart        # Pemutaran audio browser tanpa pipeline Web Audio
│   ├── bird_call_player_stub.dart       # Implementasi pengganti untuk platform non-web
│   ├── gemini_service.dart             # Integrasi Gemini API (multi-model fallback & retry)
│   ├── inaturalist_service.dart        # Integrasi iNaturalist API v1
│   ├── identification_service.dart     # Orkestrasi proses identifikasi & pencocokan data
│   └── favorite_service.dart           # Manajemen daftar spesies favorit
├── widgets/
│   ├── cross_platform_image.dart        # Image widget for mobile and web
│   └── top_notification.dart            # Komponen notifikasi ringan di bagian atas layar
└── main.dart                           # Entry point aplikasi
```
>>>>>>> be6bdd1 (Update UI and features)

---

## 📚 Panduan Dokumentasi

Pilih dokumen sesuai kebutuhan:

| Dokumen | Isi |
| :--- | :--- |
| [Development](docs/DEVELOPMENT.md) | Persiapan lingkungan, perintah analisis, pengujian, dan konfigurasi Git lokal. |
| [Penyimpanan Data](docs/DATA_STORAGE.md) | Skema jurnal/profil, penyimpanan favorit, migrasi, dan perbedaan antarplatform. |
| [Alur Kerja Fitur](docs/WORKFLOW.md) | Panduan langkah demi langkah untuk menggunakan identifikasi, katalog, jurnal, dan profil. |
| [Integrasi API](docs/API_INTEGRATION.md) | Konfigurasi dan alur integrasi Gemini serta iNaturalist, termasuk penggunaan kunci API dan penanganan respons. |
| [Arsitektur Aplikasi](docs/ARCHITECTURE.md) | Struktur komponen Flutter dan alur data identifikasi, katalog, jurnal, favorit, serta pemutaran audio. |
| [Kontributor](docs/CONTRIBUTORS.md) | Daftar kontributor proyek dan perannya. |
| [Aset Layar Peluncuran iOS](ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md) | Petunjuk mengganti gambar layar peluncuran iOS. |

README ini menjadi titik awal untuk mengenal fitur dan menjalankan aplikasi. Bagan struktur proyek ada di [Arsitektur Aplikasi](docs/ARCHITECTURE.md#struktur-proyek).

---

## 🚀 Cara Menjalankan Proyek

### Prasyarat

- Flutter SDK yang menyertakan Dart SDK `^3.12.1`
- Android Studio / VS Code
- Perangkat fisik atau emulator Android untuk menjalankan aplikasi mobile
- Kunci API Gemini dari [Google AI Studio](https://aistudio.google.com/)

### Clone repositori

```bash
git clone https://github.com/ohmyzan/Birdfly-mobile.git
cd Birdfly-mobile
```

### Konfigurasi `.env`

Salin `.env.example` menjadi `.env` di direktori root proyek, sejajar dengan `pubspec.yaml`.

macOS / Linux:

```bash
cp .env.example .env
```

Windows PowerShell:

```powershell
Copy-Item .env.example .env
```

Buka `.env`, lalu ganti placeholder `YOUR_GEMINI_API_KEY` dengan API key milik Anda. `GEMINI_API_KEY_BACKUP` opsional dan boleh dibiarkan kosong.

```env
GEMINI_API_KEY=YOUR_GEMINI_API_KEY
GEMINI_API_KEY_BACKUP=
```

`.env` sudah diabaikan oleh `.gitignore`; jangan commit atau membagikan berkas tersebut. `.env.example` hanya berisi placeholder dan aman untuk disimpan di repositori.

> **Penting:** Flutter menyertakan asset `.env` ke dalam build aplikasi. Karena itu, `.env` mencegah key masuk ke Git, tetapi **tidak** merahasiakan key dari pengguna aplikasi yang sudah dibangun. Gunakan key terbatas untuk pengembangan; untuk aplikasi publik/produksi, panggil Gemini melalui backend yang mengelola key di server.

### Instal dependensi

```bash
flutter pub get
```

### Jalankan aplikasi

Mobile (dengan perangkat/emulator aktif):

```bash
flutter run
```

Chrome:

```bash
flutter run -d chrome
```

Jika perintah `flutter run` tidak menemukan target, periksa target yang tersedia dengan `flutter devices`.

### Analisis dan pengujian

Jalankan pemeriksaan statis dan widget test dari direktori proyek:

```bash
flutter analyze
flutter test
```

Panduan setup dan alur kontribusi tersedia di [Development](docs/DEVELOPMENT.md).

---

## 📄 Lisensi

Proyek ini dikembangkan untuk keperluan pembelajaran dan penelitian aplikasi identifikasi biodiversitas berbasis kecerdasan buatan.
