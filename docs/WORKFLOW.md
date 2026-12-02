# Alur Kerja Fitur Aplikasi

Dokumen ini menjelaskan alur penggunaan fitur BirdFly dari sudut pandang pengguna.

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
