# Penyimpanan Data

Dokumen ini menjelaskan data yang disimpan BirdFly, lokasi penyimpanannya, dan perbedaan perilaku antarplatform. Saat ini aplikasi tidak menyinkronkan jurnal atau profil ke layanan cloud.

## Ringkasan penyimpanan

| Data | Android/iOS | Web |
| :--- | :--- | :--- |
| Jurnal observasi | SQLite (`birdfly.db`) melalui `sqflite` | Memori aplikasi; data hilang saat sesi/halaman dimulai ulang |
| Profil pengguna | Tabel `user_profile` di SQLite | Memori aplikasi; data hilang saat sesi/halaman dimulai ulang |
| Spesies favorit | Berkas `favorite_species.json` di direktori database aplikasi | Bergantung pada dukungan berkas platform; jika penyimpanan gagal, favorit hanya tersedia selama sesi aktif |
| Foto observasi | `image_path` menyimpan path atau URL sumber gambar, bukan byte gambar di SQLite | Umumnya berupa URL sumber sesi, misalnya Blob URL; ketersediaannya tidak dijamin setelah sesi berakhir |

Penyimpanan lokal tidak sama dengan backup. Menghapus data aplikasi atau kehilangan berkas lokal dapat menghilangkan data yang belum disalin ke tempat lain.

## Database SQLite

`AppDatabase` membuka `birdfly.db` melalui `getDatabasesPath()`. Skema saat ini berada pada versi **3**.

### Tabel `observation_journal`

Setiap baris mewakili satu hasil identifikasi yang disimpan sebagai pengamatan.

| Kolom | Tipe | Keterangan |
| :--- | :--- | :--- |
| `id` | `INTEGER`, primary key, autoincrement | ID lokal catatan. |
| `species_name` | `TEXT`, wajib | Nama umum spesies. |
| `scientific_name` | `TEXT`, wajib | Nama ilmiah spesies. |
| `image_path` | `TEXT`, wajib | Path atau URL foto; file gambar tidak disimpan sebagai BLOB di tabel ini. |
| `date` | `TEXT`, wajib | Waktu pengamatan dalam bentuk teks. |
| `location` | `TEXT`, opsional | Lokasi pengamatan yang dapat diedit pengguna. |
| `notes` | `TEXT`, opsional | Deskripsi yang berasal dari hasil identifikasi. |
| `user_notes` | `TEXT`, opsional | Catatan lapangan yang ditulis pengguna. |
| `conservation_status` | `TEXT`, opsional | Status konservasi spesies. |
| `body_length` | `TEXT`, opsional | Perkiraan panjang tubuh. |
| `habitat` | `TEXT`, opsional | Habitat spesies. |
| `diet` | `TEXT`, opsional | Informasi makanan. |
| `distribution` | `TEXT`, opsional | Wilayah persebaran. |

`ObservationJournal.toMap()` dan `ObservationJournal.fromMap()` mengubah model aplikasi ke/dari nama kolom tabel. Catatan dimuat dengan urutan ID terbaru terlebih dahulu. Edit catatan memperbarui `location` dan `user_notes`; penghapusan menghapus baris berdasarkan `id`.

### Tabel `user_profile`

Profil disimpan sebagai satu baris dengan `id = 1`.

| Kolom | Tipe | Keterangan |
| :--- | :--- | :--- |
| `id` | `INTEGER`, primary key, harus bernilai `1` | Membatasi tabel menjadi satu profil lokal. |
| `name` | `TEXT`, wajib | Nama yang ditampilkan pada Profil. |
| `role` | `TEXT`, wajib | Peran/status pengamat. |
| `avatar_path` | `TEXT`, opsional | Path gambar profil jika tersedia. |

Jika tabel atau baris profil belum tersedia, database membuat tabel dan profil bawaan saat dibutuhkan.

## Migrasi skema

Versi database saat ini adalah `3`. Saat versi aplikasi meminta upgrade, `_onUpgrade` memeriksa kolom `observation_journal` dan menambahkan kolom opsional yang belum ada. Proses tersebut juga memastikan tabel dan baris `user_profile` tersedia. Perubahan skema berikutnya perlu menyesuaikan versi database dan prosedur migrasinya.

## Spesies favorit

`FavoriteService` menyimpan daftar favorit sebagai JSON pada `favorite_species.json` di direktori database aplikasi. Setiap entri berisi nama ilmiah, nama umum, URL foto opsional, dan status konservasi. Nama ilmiah dipakai sebagai identitas untuk memeriksa, menambah, atau menghapus favorit.

Layanan menggunakan `ValueNotifier` agar layar seperti Katalog dan Profil dapat memperbarui tampilan saat daftar berubah. Operasi berkas dibungkus penanganan kegagalan; jika penyimpanan platform tidak tersedia, perubahan dapat terlihat selama sesi berjalan tetapi belum tentu tersimpan untuk sesi berikutnya.

## Batasan dan catatan penting

- Jurnal, profil, dan favorit bersifat lokal; tidak ada login, sinkronisasi cloud, ekspor, atau backup otomatis.
- Versi web menyimpan jurnal dan profil dalam memori, bukan IndexedDB atau penyimpanan permanen browser.
- Kolom `image_path` hanya menyimpan referensi gambar. Menghapus baris jurnal tidak menghapus file sumber gambar.
- Foto/URL sementara dari browser dapat tidak tersedia setelah sesi berakhir.

## Dokumen terkait

- [Alur penggunaan fitur](WORKFLOW.md)
- [Arsitektur aplikasi](ARCHITECTURE.md)
- [Setup development](DEVELOPMENT.md)
