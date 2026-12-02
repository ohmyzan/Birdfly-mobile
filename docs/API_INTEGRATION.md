# Integrasi API

Dokumen ini menjelaskan integrasi **Google Gemini** untuk identifikasi/pengayaan spesies dan **iNaturalist API v1** untuk taksonomi, katalog, serta rekaman suara. Untuk alur penggunaan fitur, lihat [Alur Kerja Fitur](WORKFLOW.md).

## Google Gemini

Integrasi Gemini berada di `lib/services/gemini_service.dart` dan dipanggil melalui `IdentificationService`.

### Konfigurasi kunci

Buat berkas `.env` di direktori utama proyek dengan variabel berikut:

```env
GEMINI_API_KEY=KUNCI_API_UTAMA
GEMINI_API_KEY_BACKUP=KUNCI_API_CADANGAN
```

`GEMINI_API_KEY_BACKUP` bersifat opsional. Jika kedua kunci tersedia, aplikasi mencoba kunci utama terlebih dahulu, lalu kunci cadangan. Jangan mengisi nilai kunci sungguhan ke dokumentasi atau commit berkas `.env`.

> **Catatan keamanan:** `.env` membantu agar kunci tidak masuk ke Git, tetapi Flutter memasukkan asset tersebut ke dalam build aplikasi. Karena itu kunci yang dipakai aplikasi publik tidak dapat dianggap rahasia. Untuk produksi, letakkan kunci di backend yang dikendalikan dan panggil Gemini melalui backend tersebut.

### Alur identifikasi gambar

1. `IdentificationService.processIdentification` mengirim byte foto ke `GeminiService.analyzeImage`.
2. Foto dikirim sebagai data JPEG Base64 bersama instruksi agar Gemini mengembalikan JSON identifikasi.
3. Respons memuat validitas foto, apakah objek merupakan burung, nama spesies, dan informasi pendukung seperti status konservasi, ukuran, habitat, makanan, serta persebaran.
4. Jika foto valid dan memiliki nama ilmiah, `IdentificationService` mencari kecocokan taksonomi di iNaturalist.
5. Hasil Gemini dan detail iNaturalist diteruskan ke layar hasil identifikasi.

Gemini mencoba model sesuai urutan pada `GeminiService`: `gemini-3.5-flash-lite`, `gemini-3.8-flash`, lalu `gemini-3.1-pro-preview`. Permintaan identifikasi melakukan paling banyak dua percobaan per pasangan kunci/model. Respons `429` dan `503` dicoba ulang; untuk respons lain, layanan melanjutkan ke model berikutnya. Setelah model-model pada satu kunci gagal, layanan mencoba kunci berikutnya. Timeout dan gangguan jaringan juga dicoba kembali sebelum pesan kegagalan diteruskan ke layar hasil.

### Endpoint dan operasi

| Layanan | Endpoint yang digunakan | Kegunaan |
| :--- | :--- | :--- |
| Gemini | `POST /v1beta/models/{model}:generateContent` | Menganalisis gambar atau meminta pengayaan data spesies. Kunci dikirim sebagai parameter `key`. |
| iNaturalist | `GET https://api.inaturalist.org/v1/taxa` | Mencari takson dengan nama ilmiah atau memuat katalog burung Indonesia. |
| iNaturalist | `GET https://api.inaturalist.org/v1/observations` | Mencari observasi yang memiliki rekaman suara untuk suatu takson. |

Parameter kueri iNaturalist dibentuk oleh `INaturalistService`. Katalog menggunakan halaman berisi hingga 30 takson dan filter burung/wilayah Indonesia; pencarian nama ilmiah meminta satu hasil spesies.

### Pengayaan detail spesies

`GeminiService.enrichSpeciesDetails` mengirim nama umum dan nama ilmiah tanpa gambar. Responsnya digunakan oleh fitur Detail Spesies untuk melengkapi status konservasi, ukuran, habitat, makanan, persebaran, deskripsi, dan ciri-ciri.

## iNaturalist API v1

Integrasi iNaturalist berada di `lib/services/inaturalist_service.dart`. API ini tidak memerlukan kunci di aplikasi.

| Operasi | Penggunaan di aplikasi |
| :--- | :--- |
| Pencarian takson berdasarkan nama ilmiah | Mencocokkan hasil identifikasi dan mencari ID takson untuk data lanjutan. |
| Katalog takson burung Indonesia | Mengisi Katalog dan bagian Jelajah di Beranda; mendukung pencarian serta pemuatan per halaman. |
| Observasi dengan rekaman suara | Mencari contoh suara untuk fitur pemutar pada Detail Spesies dan Detail Jurnal. |

Katalog membatasi hasil ke takson burung dan wilayah Indonesia. Informasi foto, nama lokal, nama ilmiah, dan status konservasi dari respons API dipetakan ke model `BirdSpecies`.

Untuk rekaman suara, aplikasi menggunakan URL dan atribusi pengamat jika tersedia. Implementasi web menyesuaikan URL HTTP menjadi HTTPS dan mengutamakan format audio yang didukung browser.

## Batasan dan penanganan masalah

- Periksa bahwa `.env` tersedia saat aplikasi dijalankan dan nama variabel kunci sudah benar jika identifikasi Gemini gagal.
- Koneksi internet diperlukan untuk Gemini dan iNaturalist; jurnal dan profil tetap disimpan secara lokal.
- Data spesies atau suara mungkin tidak tersedia untuk setiap hasil. Layar menggunakan status/konten alternatif jika layanan tidak mengembalikan data.
- Jangan menaruh kunci API pada kode sumber, laporan, atau tangkapan layar.

## Dokumen terkait

- [Setup dan pengujian](DEVELOPMENT.md)
- [Alur kerja pengguna](WORKFLOW.md)
- [Arsitektur aplikasi](ARCHITECTURE.md)