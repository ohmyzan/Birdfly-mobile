# 🦜 BirdFly — Aplikasi Identifikasi Spesies Burung & Jurnal Observasi Lapangan

**BirdFly** adalah aplikasi mobile berbasis **Flutter** untuk mengidentifikasi spesies burung di Indonesia secara instan menggunakan kecerdasan buatan (**Google Gemini AI**), dipadukan dengan data taksonomi dari **iNaturalist API** serta pencatatan jurnal pengamatan lapangan berbasis **SQLite (Offline-First)**.

---

## ✨ Fitur Utama

### 1. Identifikasi Burung Real-Time (_Camera-First AI_)

- **Live Camera Viewfinder:** Membuka pratinjau kamera secara langsung saat tab Identifikasi dipilih, dilengkapi bingkai bidik (_viewfinder corners_), kontrol _flash_, serta opsi unggah foto dari galeri.
- **Validasi Objek & Analisis Spesies:** Menggunakan multimodal AI untuk memverifikasi apakah objek di dalam foto merupakan burung, lalu menyajikan informasi lengkap meliputi nama umum (Bahasa Indonesia), nama ilmiah (Latin), status konservasi IUCN, perkiraan ukuran tubuh dewasa, habitat, makanan utama, serta wilayah persebaran di Indonesia.
- **Multi-Model Failover & Backup API Key:** Dilengkapi mekanisme _automatic retry_ dan perpindahan model otomatis (`gemini-3.5-flash-lite` → `gemini-3.8-flash` → `gemini-3.1-pro-preview`) serta dukungan `GEMINI_API_KEY_BACKUP` untuk menjaga keandalan aplikasi saat terjadi lonjakan trafik server (_high demand_).

### 2. Katalog Burung Endemik Indonesia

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
| **Framework**        | Flutter (Dart SDK `^3.12.1`)             | Pengembangan antarmuka aplikasi mobile                      |
| **AI Vision & Text** | Google Gemini REST API (`http`)          | Identifikasi gambar burung & pengayaan informasi spesies    |
| **Taksonomi Alam**   | iNaturalist API v1                       | Katalog spesies burung Indonesia & data taksonomi           |
| **Kamera & Media**   | `camera`, `image_picker`, `audioplayers` | _Live camera viewfinder_, pemilihan galeri, & pemutar audio |
| **Database Lokal**   | `sqflite`, `path`                        | Penyimpanan jurnal observasi & profil secara lokal          |
| **Peta & Lokasi**    | `flutter_map`, `latlong2`                | Visualisasi peta titik observasi lapangan                   |
| **Konfigurasi**      | `flutter_dotenv`                         | Pengelolaan API Key secara aman melalui berkas `.env`       |

---

## 📁 Struktur Proyek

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
│   ├── species_detail_screen.dart      # Detail lengkap spesies & status konservasi
│   ├── identification_screen.dart      # Live camera viewfinder & pratinjau foto
│   ├── identification_result_screen.dart # Tampilan hasil identifikasi & simpan ke jurnal
│   ├── journal_screen.dart             # Daftar riwayat jurnal observasi
│   ├── journal_detail_screen.dart      # Detail & pengelolaan entri jurnal
│   └── profile_screen.dart             # Profil pengguna, statistik aktivitas, & daftar favorit
├── services/
│   ├── gemini_service.dart             # Integrasi Gemini API (multi-model fallback & retry)
│   ├── inaturalist_service.dart        # Integrasi iNaturalist API v1
│   ├── identification_service.dart     # Orkestrasi proses identifikasi & pencocokan data
│   └── favorite_service.dart           # Manajemen daftar spesies favorit
├── widgets/
│   ├── cross_platform_image.dart        # Image widget for mobile and web
│   └── top_notification.dart            # Komponen notifikasi ringan di bagian atas layar
└── main.dart                           # Entry point aplikasi
```

Warna antarmuka dikelola di `lib/theme/app_colors.dart`, sedangkan konfigurasi Material berada di `lib/theme/app_theme.dart`. Gunakan token di sana saat menambahkan atau mengubah warna agar tampilannya konsisten di seluruh layar.

---

## 🚀 Cara Menjalankan Proyek

### 1. Prasyarat

- Flutter SDK (`^3.12.1` atau lebih baru)
- Android Studio / VS Code dengan perangkat fisik atau emulator Android (disarankan perangkat fisik untuk menguji _live camera_)
- Kunci API dari [Google AI Studio](https://aistudio.google.com/)

### 2. Instalasi Dependensi

```bash
git clone https://github.com/username-kamu/birdfly2.git
cd birdfly2
flutter pub get
```

### 3. Konfigurasi Environment (`.env`)

Buat berkas `.env` di direktori _root_ proyek (sejajar dengan `pubspec.yaml`) lalu isi API Key Gemini Anda:

```env
GEMINI_API_KEY=masukkan_api_key_utama_anda_di_sini
GEMINI_API_KEY_BACKUP=masukkan_api_key_cadangan_opsional_di_sini
```

> **Catatan Keamanan:** Pastikan berkas `.env` sudah tercantum di dalam `.gitignore` agar kunci API tidak ikut terunggah ke repositori publik.

### 4. Jalankan Aplikasi

```bash
flutter run
```

---

## 📄 Lisensi

Proyek ini dikembangkan untuk keperluan pembelajaran dan penelitian aplikasi identifikasi biodiversitas berbasis kecerdasan buatan.
