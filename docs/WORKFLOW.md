# Alur Kerja Fitur Aplikasi

Dokumen ini menjelaskan alur penggunaan fitur BirdFly dari sudut pandang pengguna.

## Diagram Alur Fitur

```mermaid
flowchart TD
    start["Buka BirdFly"] --> home["Beranda dan navigasi utama"]
    home --> choose{"Pilih fitur"}

    choose -->|Identifikasi| identify["Buka kamera atau galeri"]
    identify --> photo["Tinjau dan kirim foto"]
    photo --> gemini["Gemini memvalidasi dan mengenali burung"]
    gemini --> valid{"Foto valid dan objek burung?"}
    valid -->|Tidak| rejected["Tampilkan alasan hasil tidak valid"]
    valid -->|Ya| taxon["Cari data taksonomi di iNaturalist"]
    taxon --> result["Tampilkan hasil identifikasi"]
    result --> resultAudio{"Rekaman suara tersedia?"}
    resultAudio -->|Ya| playResultAudio["Putar rekaman suara"]
    resultAudio -->|Tidak| save{"Simpan ke Jurnal Observasi?"}
    playResultAudio --> save
    save -->|Ya| saved["Simpan foto dan hasil ke penyimpanan lokal"]
    save -->|Tidak| choose
    saved --> choose
    rejected --> identify

    choose -->|Katalog| catalog["Cari atau jelajahi katalog burung"]
    catalog --> inatCatalog["Muat spesies dari iNaturalist"]
    inatCatalog --> species["Buka detail spesies"]
    species --> speciesAudio{"Rekaman suara tersedia?"}
    speciesAudio -->|Ya| playSpeciesAudio["Putar rekaman suara"]
    speciesAudio -->|Tidak| favorite{"Ubah status favorit?"}
    playSpeciesAudio --> favorite
    favorite -->|Ya| favoriteStore["Simpan perubahan melalui FavoriteService"]
    favorite -->|Tidak| choose
    favoriteStore --> choose

    choose -->|Jurnal| journal["Buka daftar jurnal lokal"]
    journal --> journalDetail["Lihat detail pengamatan"]
    journalDetail --> journalAudio{"Rekaman suara tersedia?"}
    journalAudio -->|Ya| playJournalAudio["Putar rekaman suara"]
    journalAudio -->|Tidak| journalAction{"Edit atau hapus catatan?"}
    playJournalAudio --> journalAction
    journalAction -->|Edit| updateJournal["Simpan lokasi atau catatan yang diperbarui"]
    journalAction -->|Hapus| deleteJournal["Hapus setelah konfirmasi"]
    journalAction -->|Tidak| choose
    updateJournal --> choose
    deleteJournal --> choose

    choose -->|Profil| profile["Lihat profil, statistik, dan favorit"]
    profile --> profileAction{"Edit profil atau lihat favorit?"}
    profileAction -->|Edit profil| updateProfile["Simpan perubahan profil lokal"]
    profileAction -->|Lihat favorit| favorites["Tampilkan daftar spesies favorit"]
    profileAction -->|Tidak| choose
    updateProfile --> choose
    favorites --> choose
```

## Navigasi utama

Navigasi utama menyediakan Beranda, Katalog, Identifikasi, Jurnal Observasi, dan Profil. Tombol kamera di tengah navigasi membuka fitur Identifikasi. Saat pengguna berpindah dari tab kamera, kamera dijeda untuk menghemat sumber daya.

## Identifikasi dan pencatatan pengamatan

1. Buka tab Identifikasi melalui tombol kamera.
2. Ambil foto dengan kamera atau pilih gambar dari galeri.
3. Tinjau gambar, lalu jalankan analisis.
4. BirdFly memeriksa gambar dan meminta Gemini mengenali burung. Jika hasilnya valid, aplikasi mencoba mencocokkan informasi taksonomi melalui iNaturalist.
5. Halaman hasil menampilkan informasi spesies. Rekaman suara ditampilkan jika tersedia.
6. Pilih aksi simpan untuk membuat entri Jurnal Observasi yang berisi foto, waktu, nama spesies, dan informasi hasil identifikasi.

## Menjelajahi katalog dan menyimpan favorit

1. Buka tab Katalog untuk melihat spesies burung Indonesia.
2. Cari spesies menggunakan kolom pencarian atau gulir untuk memuat daftar berikutnya.
3. Buka kartu spesies untuk melihat detail, informasi konservasi, dan rekaman suara jika tersedia.
4. Gunakan aksi favorit untuk menambahkan atau menghapus spesies dari daftar favorit.

## Melihat dan mengelola jurnal

1. Buka tab Jurnal Observasi untuk melihat catatan yang tersimpan di perangkat.
2. Pilih catatan untuk melihat foto, informasi spesies, lokasi, peta, dan audio jika tersedia.
3. Edit lokasi atau catatan lapangan jika ingin memperbarui pengamatan.
4. Hapus catatan melalui aksi hapus dan konfirmasi.

## Mengelola profil

Tab Profil menampilkan nama dan peran pengamat, ringkasan aktivitas berdasarkan jumlah jurnal, serta daftar spesies favorit. Pengguna dapat mengubah nama/peran dan membuka daftar favorit dari halaman ini.

## Penyimpanan data

Pada Android dan iOS, jurnal serta profil disimpan secara lokal menggunakan SQLite. Pada web, keduanya disimpan sementara di memori sehingga dapat hilang saat sesi berakhir. Katalog, pencocokan taksonomi, dan rekaman suara memerlukan koneksi internet.
