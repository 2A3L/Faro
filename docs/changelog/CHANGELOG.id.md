[English](CHANGELOG.en.md) · [中文](CHANGELOG.zh-CN.md) · [हिन्दी](CHANGELOG.hi.md) · [Español](CHANGELOG.md) · [العربية](CHANGELOG.ar.md) · [Français](CHANGELOG.fr.md) · [বাংলা](CHANGELOG.bn.md) · [Português](CHANGELOG.pt-BR.md) · [Русский](CHANGELOG.ru.md) · **Bahasa Indonesia**

# Perubahan

## 1.1.1 · 2 Januari 2027

### Penyalinan

- Menyalin folder berisi banyak berkas kecil jauh lebih cepat: data dipastikan tersimpan di disk dalam kelompok berisi 32, bukan berkas demi berkas.
- Pembatalan tetap dilayani di antara satu berkas dan berikutnya, juga saat memastikan setiap kelompok tersimpan.

### Dokumentasi dan pengujian

- [Perbandingan](../rendimiento/comparativa.id.md) menambahkan penyalinan, folder berisi 1.000 dan 100.000 berkas, penggunaan sehari-hari, dan rustyfiles.
- Perbandingan kini mengukur kelima pengelola berkas (Faro, PCManFM, Thunar, Dolphin, dan rustyfiles) dalam pengujian yang sama dan dengan metode yang sama, serta menyebutkan di mana Faro tidak unggul.
- Panduan mencantumkan batas 100.000 entri pada pencarian di subfolder.
- Pengukuran baru: `tests/bench_copia.py`, `tests/bench_uso.py`, dan `tests/bench_rustyfiles.py`.

## 1.1.0 · 1 Januari 2027

### Antarmuka

- Di **Komputer**, menu setiap disk lokal memungkinkan Anda memilih akses baca atau tulis, melepas, dan memeriksa drive. Jika pemasangan dengan akses tulis gagal, akan terbuka **Perbaiki**. Perbaikan memerlukan konfirmasi.
- Jika ada dua tab atau lebih, bilah tab muncul di atas bilah jalur. Saat hanya tersisa satu tab, bilah tab disembunyikan.
- Pada jendela sempit dengan beberapa tab, bilah jalur berada di sebelah kanan **Tempat**, dan judul panel tetap terlihat.

### Dokumentasi

- README menjelaskan [penomoran versi Faro](../../README.md#versionado).
- README menautkan ke [panduan penggunaan](../guia/guia.id.md) dan [panduan pengembangan](../desarrollo/desarrollo.id.md). Petunjuk untuk mengintegrasikan Faro dengan KDE kini tersedia dalam sepuluh bahasa.
- Pengukuran Faro 0.2.x, yang sebelumnya tersebar di `dolphin.md` dan `rendimiento.md`, dikumpulkan dalam [riwayat](../rendimiento/historial.id.md) tersendiri, terpisah dari [perbandingan Faro 1.0](../rendimiento/comparativa.id.md).
- README terjemahan berada di `docs/readme/` dan catatan perubahan di `docs/changelog/`.

## 1.0.1 · 1 Januari 2027

### Bahasa

- Antarmuka tersedia dalam sepuluh bahasa yang paling banyak digunakan: Inggris, Tionghoa, Hindi, Spanyol, Arab, Prancis, Bengali, Portugis, Rusia, dan Indonesia.
- Faro dimulai dalam bahasa sistem, berdasarkan `LC_ALL`, `LC_MESSAGES`, `LANG`, dan `LANGUAGE`. Jika bahasa tersebut tidak tersedia, yang dipakai adalah bahasa Inggris; dengan `C` atau `POSIX`, bahasa Spanyol.
- ☰ → **Bahasa** mengganti bahasa saat itu juga dan menyimpan pilihan di `~/.config/faro/language.v1`. Jika berkas itu dihapus, Faro kembali mengikuti sistem.
- Bahasa Tionghoa ditampilkan dengan bentuk aksara Tionghoa Sederhana. Bahasa Arab dibaca dari kanan ke kiri di dalam setiap baris; tata letak jendela tidak dibalik.
- Entri di menu aplikasi memiliki nama generik, deskripsi, dan kata kunci dalam sepuluh bahasa.
- Penampil menuliskan ukuran dengan pemisah desimal sistem.

### Antarmuka

- Judul panduan hotkey, judul Kunjungan, tajuk Penampilan, dan panah urutan kolom ditempatkan sesuai lebar teks, sehingga teks yang lebih panjang tidak saling tumpang tindih.

### Dokumentasi

- README, perbandingan, pengukuran kinerja, dan perbandingan dengan Dolphin tersedia dalam sepuluh bahasa, dengan bilah untuk berganti bahasa di awal setiap dokumen.

### Pengembangan

- Teks yang dapat diterjemahkan ada di `i18n/*.po`. `make pot` membuat ulang templat dan proses kompilasi mengubah katalog menjadi tabel di dalam berkas yang dapat dieksekusi.
- `tests/i18n.py` memeriksa katalog dan `tests/language.py` memeriksa penggantian bahasa serta deteksi dari lingkungan.

## 1.0 · 1 Januari 2027

Versi pertama yang diterbitkan. [Catatan versi](https://github.com/2A3L/Faro/releases/tag/v1.0) merangkum isinya.
