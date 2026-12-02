# Alur Kerja Fitur Aplikasi

Dokumen ini menjelaskan alur penggunaan fitur BirdFly dari sudut pandang pengguna.

Untuk diagram komponen dan penyimpanan data, lihat [Arsitektur Aplikasi](ARCHITECTURE.md). Untuk konfigurasi layanan eksternal, lihat [Integrasi API](API_INTEGRATION.md).

## Diagram Alur Fitur

```mermaid
flowchart TD
    app["Buka BirdFly"] --> menu{"Pilih fitur dari navigasi"}

    menu --> identifyStart
    menu --> catalogStart
    menu --> journalStart
    menu --> profileStart

    subgraph identification["Identifikasi dan pencatatan"]
        direction TB
        identifyStart["Kamera atau galeri"] --> source{"Pilih sumber foto"}
        source -->|Kamera| capture["Ambil foto"]
        source -->|Galeri| selectImage["Pilih foto"]
        capture --> review["Tinjau foto"]
        selectImage --> review
        review --> analyze["Analisis dengan Gemini"]
        analyze --> valid{"Foto valid dan objek burung?"}
        valid -->|Tidak| rejected["Tampilkan alasan penolakan"]
        rejected --> source
        valid -->|Ya| match["Cari takson di iNaturalist"]
        match --> result["Tampilkan hasil identifikasi"]
        result --> soundAvailable{"Rekaman suara tersedia?"}
        soundAvailable -->|Ya| playResultSound["Putar rekaman"]
        soundAvailable -->|Tidak| saveChoice{"Simpan ke jurnal?"}
        playResultSound --> saveChoice
        saveChoice -->|Ya| saveJournal["Simpan foto dan hasil pengamatan"]
    end

    subgraph catalog["Katalog dan favorit"]
        direction TB
        catalogStart["Buka Katalog"] --> search["Cari atau jelajahi spesies"]
        search --> loadCatalog["Muat hasil dari iNaturalist"]
        loadCatalog --> speciesDetail["Buka detail spesies"]
        speciesDetail --> speciesSound{"Ada rekaman suara?"}
        speciesSound -->|Ya| playSpeciesSound["Putar rekaman"]
        speciesSound -->|Tidak| favoriteChoice{"Ubah status favorit?"}
        playSpeciesSound --> favoriteChoice
        favoriteChoice -->|Ya| saveFavorite["Simpan melalui FavoriteService"]
    end

    subgraph journal["Jurnal Observasi"]
        direction TB
        journalStart["Buka Jurnal"] --> loadJournal["Muat catatan lokal"]
        loadJournal --> journalDetail["Buka detail pengamatan"]
        journalDetail --> journalChoice{"Pilih aksi"}
        journalChoice -->|Edit| editJournal["Perbarui lokasi atau catatan"]
        journalChoice -->|Hapus| deleteJournal["Hapus setelah konfirmasi"]
    end

    subgraph profile["Profil"]
        direction TB
        profileStart["Buka Profil"] --> loadProfile["Muat profil dan statistik"]
        loadProfile --> profileChoice{"Pilih aksi"}
        profileChoice -->|Edit profil| editProfile["Simpan perubahan profil"]
        profileChoice -->|Lihat favorit| viewFavorites["Tampilkan daftar favorit"]
    end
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
