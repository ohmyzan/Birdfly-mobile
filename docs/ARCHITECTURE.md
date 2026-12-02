# Arsitektur Aplikasi

BirdFly adalah aplikasi Flutter yang memisahkan antarmuka layar, model data, layanan integrasi, dan penyimpanan lokal. Aplikasi memanggil Gemini dan iNaturalist langsung dari layanan Flutter; repositori ini tidak menyediakan backend aplikasi. Untuk alur dari sudut pandang pengguna, lihat [Alur Kerja Fitur](WORKFLOW.md).

## Struktur Proyek

```text
lib/
├── theme/
│   ├── app_colors.dart                # Palet warna bersama untuk aplikasi
│   └── app_theme.dart                 # Konfigurasi tema Material
├── database/
│   └── app_database.dart              # Penyimpanan jurnal observasi dan profil
├── models/
│   ├── bird_species.dart              # Data spesies dari katalog iNaturalist
│   ├── identification_result.dart     # Hasil analisis gambar dari Gemini
│   └── observation_journal.dart       # Data entri jurnal pengamatan
├── screens/
│   ├── main_navigation_screen.dart    # Navigasi utama dan tombol kamera
│   ├── home_screen.dart               # Beranda, riwayat, dan jelajah burung
│   ├── catalog_screen.dart            # Katalog spesies burung Indonesia
│   ├── species_detail_screen.dart     # Informasi detail dan konservasi spesies
│   ├── identification_screen.dart     # Kamera dan pemilihan foto identifikasi
│   ├── identification_result_screen.dart # Hasil identifikasi dan simpan ke jurnal
│   ├── journal_screen.dart            # Daftar riwayat pengamatan
│   ├── journal_detail_screen.dart     # Detail dan pengelolaan catatan pengamatan
│   └── profile_screen.dart            # Profil, statistik, dan daftar favorit
├── services/
│   ├── bird_call_player.dart          # Kontrol pemutar suara lintas platform
│   ├── bird_call_player_web.dart      # Pemutaran suara melalui elemen audio browser
│   ├── bird_call_player_stub.dart     # Stub pemutar untuk conditional import
│   ├── gemini_service.dart            # Identifikasi gambar dan pengayaan spesies
│   ├── inaturalist_service.dart       # Integrasi katalog, taksonomi, dan audio
│   ├── identification_service.dart    # Alur identifikasi dan pencocokan spesies
│   └── favorite_service.dart          # Penyimpanan daftar spesies favorit
├── widgets/
│   ├── cross_platform_image.dart      # Tampilan gambar lintas platform
│   └── top_notification.dart          # Notifikasi singkat di atas layar
└── main.dart                          # Titik masuk aplikasi
```

Warna antarmuka dikelola di `lib/theme/app_colors.dart`, sedangkan konfigurasi Material berada di `lib/theme/app_theme.dart`. Gunakan token di sana agar tampilan konsisten di semua layar. Pemutar suara web memakai elemen audio browser untuk sumber iNaturalist yang tidak mengizinkan akses CORS melalui Web Audio.

## Lapisan utama

| Bagian | Tanggung jawab |
| :--- | :--- |
| `lib/main.dart` | Memuat konfigurasi `.env` sebelum menjalankan aplikasi. |
| `lib/screens/` | Menyajikan fitur Beranda, Katalog, Identifikasi, Hasil Identifikasi, Jurnal, Detail Spesies, dan Profil. |
| `lib/services/` | Mengelola komunikasi Gemini/iNaturalist, proses identifikasi, favorit, dan pemutaran rekaman suara. |
| `lib/models/` | Menyediakan bentuk data spesies, hasil identifikasi, dan catatan jurnal. |
| `lib/database/app_database.dart` | Menyimpan jurnal dan profil secara lokal. |
| `lib/widgets/` | Menyediakan komponen bersama untuk gambar lintas platform dan notifikasi. |
| `lib/theme/` | Menyediakan warna dan tema Material yang digunakan oleh seluruh layar. |

## Alur data antarkomponen

```mermaid
flowchart LR
    cameraScreen["IdentificationScreen"] --> identify["IdentificationService"]
    identify --> geminiService["GeminiService"]
    identify --> inatService["INaturalistService"]
    geminiService --> geminiApi["Gemini API"]
    inatService --> inatApi["iNaturalist API"]

    catalogScreen["CatalogScreen"] --> inatService
    speciesScreen["SpeciesDetailScreen"] --> inatService
    speciesScreen --> geminiService
    speciesScreen --> player["BirdCallPlayer"]
    resultScreen["IdentificationResultScreen"] --> database["AppDatabase"]
    journalScreen["JournalScreen / JournalDetailScreen"] --> database
    journalScreen --> player
    catalogScreen --> favorites["FavoriteService"]
    profileScreen["ProfileScreen"] --> database
    profileScreen --> favorites

    player --> nativeAudio["audioplayers pada perangkat"]
    player --> webAudio["Elemen audio browser"]
```

## Alur tiap fitur

### Identifikasi burung

1. `IdentificationScreen` mengambil foto dari kamera atau galeri.
2. `IdentificationService` mengirim gambar ke `GeminiService` untuk validasi dan analisis spesies.
3. Untuk foto valid, layanan mencari data taksonomi pendukung melalui `INaturalistService`.
4. `IdentificationResultScreen` menampilkan hasil, mengambil rekaman suara bila tersedia, dan dapat menyimpan pengamatan.
5. Saat disimpan, data hasil dan lokasi foto diteruskan ke `AppDatabase`.

### Katalog dan Detail Spesies

`CatalogScreen` mengambil data secara bertahap dari iNaturalist dan menyediakan pencarian serta aksi favorit. `SpeciesDetailScreen` melengkapi data taksonomi dengan informasi pengayaan dari Gemini dan rekaman suara iNaturalist.

### Jurnal dan Profil

`JournalScreen` dan `JournalDetailScreen` membaca serta mengelola catatan melalui `AppDatabase`, termasuk memperbarui catatan lapangan dan menghapus entri. `ProfileScreen` menggunakan penyimpanan yang sama untuk nama/peran pengguna. Daftar spesies favorit dikelola terpisah oleh `FavoriteService`.

## Penyimpanan per platform

- **Android/iOS:** jurnal dan profil menggunakan SQLite melalui `sqflite`. Data favorit disimpan sebagai berkas JSON lokal.
- **Web:** jurnal dan profil menggunakan penyimpanan sementara di memori sebagai pengganti SQLite. Data tersebut tidak bertahan setelah sesi web berakhir. Penyimpanan favorit juga bergantung pada dukungan berkas di platform.
- Foto yang dicatat menggunakan path atau URL sumbernya; tampilan gambar lintas platform ditangani oleh `CrossPlatformImage`.

## Pemutaran audio

`BirdCallPlayer` menyediakan antarmuka kontrol yang sama untuk layar detail. Pada perangkat, pemutaran memakai paket `audioplayers`; pada web, `BirdCallWebPlayer` memakai elemen audio browser agar rekaman iNaturalist dapat diputar tanpa pipeline Web Audio.

## Konfigurasi dan keamanan

`flutter_dotenv` memuat kunci Gemini dari `.env`. Karena nilai tersebut disertakan dalam asset aplikasi Flutter, pendekatan ini sesuai untuk pengembangan, bukan penyimpanan rahasia untuk aplikasi publik. Untuk produksi, gunakan backend yang mengelola kunci dan meneruskan permintaan AI.

## Dokumen terkait

- [Alur penggunaan fitur](WORKFLOW.md)
- [Integrasi API](API_INTEGRATION.md)
- [Penyimpanan data](DATA_STORAGE.md)
- [Setup development dan pengujian](DEVELOPMENT.md)