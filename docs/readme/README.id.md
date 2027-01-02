[English](README.en.md) · [中文](README.zh-CN.md) · [हिन्दी](README.hi.md) · [Español](../../README.md) · [العربية](README.ar.md) · [Français](README.fr.md) · [বাংলা](README.bn.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · **Bahasa Indonesia**

# Faro 1.1.1

Pengelola berkas untuk Linux x86-64, ditulis dalam assembler NASM, dengan pengelolaan disk dalam C dan penampil gambar dalam Rust di dalam berkas eksekusi yang sama. Membuka folder berisi 10.000 berkas dalam sekitar 60 ms dan memakai sekitar 20 MiB memori. Memiliki tab, panel ganda, galeri gambar beserta subfolder, penampil terintegrasi, pencarian di subfolder, dan urungkan.

Antarmukanya, “klien ringan”, memakai SDL3 untuk jendela dan masukan, Cairo untuk penggambaran, dan Pango untuk teks. Berjalan di Wayland natif, melalui memori bersama, dan di X11 dengan permukaan CPU. GIO menangani asosiasi berkas, volume, dan tong sampah.

![Faro dalam angka: berkas eksekusi 4,3 MB, membuka 10.000 berkas dalam 59 ms, membaca lebih dari 20 format gambar, dan memuat 55 pustaka, dibandingkan 64 pada rustyfiles, 84 pada PCManFM, 91 pada Thunar, dan 273 pada Dolphin](../infografias/resumen.gif)

**Isi:** [Mengapa Faro](#mengapa-faro) · [Apa yang bisa Anda lakukan](#apa-yang-bisa-anda-lakukan) · [Format](#format) · [Konsumsi terukur](#konsumsi-terukur) · [Kompilasi dan pemasangan](#kompilasi-dan-pemasangan) · [Dokumentasi](#dokumentasi)

## Mengapa Faro

- **Membuka folder dengan cepat dan hemat memori.** Dengan 10.000 berkas, isinya tampil dalam 59 ms, 4,9 kali lebih cepat daripada PCManFM, yang tercepat berikutnya dari kelima pengelola berkas yang diukur, dan memakai 21 MiB, kurang dari setengah PCManFM. Angka-angkanya ada [di bawah](#konsumsi-terukur).
- **Membuat miniatur dengan sedikit memori.** Setiap miniatur foto 12 megapiksel menghabiskan 27 ms CPU, sedikit lebih banyak daripada Thunar (23 ms) dan Dolphin (25 ms); PCManFM menghabiskan 125 ms dan rustyfiles, tanpa GPU, 89 ms. Dengan 24 miniatur terlihat, Faro memakai 29 MiB dalam satu proses; yang lain, dengan 16 atau 48, dari 43 hingga 184 MiB. JPEG didekode langsung dalam ukuran yang sudah diperkecil, tanpa melalui foto utuh.
- **Gambar dilihat di dalam pengelola berkas.** Ada penampil dan sebuah [galeri](../guia/guia.id.md#galeri-gambar) yang juga mengumpulkan foto dari subfolder. Anda bisa menghapus, menyalin, atau mengganti nama tanpa keluar darinya. Membaca lebih dari 20 format gambar, termasuk RAW kamera. Lihat [tabel format](#format).
- **Mengisolasi pembaca format yang paling berisiko.** PDF, video, SVG, AVIF, HEIC, JPEG XL, PSD, dan JPEG 2000 dibuka dengan `ffmpeg` atau `pdftoppm` di dalam `bubblewrap`, lingkungan yang terisolasi dari bagian sistem lainnya. Di sana mereka tidak punya jaringan, hanya menerima berkas itu, dan bekerja dengan batas memori, CPU, dan waktu. Sisanya dibaca oleh kode Rust dengan batas ukuran.
- **Tidak menimpa berkas Anda.** Salinan tidak pernah mengganti berkas yang sudah ada. Urungkan memeriksa bahwa item masih sama sebelum menyentuhnya. Tong sampah meminta konfirmasi. Lihat [Perlindungan data](../guia/guia.id.md#perlindungan-data-dan-batasan).
- **Hanya satu berkas eksekusi 4,3 MB** yang tidak memerlukan GTK, Qt, atau pustaka KDE. Setelah terbuka, ia memuat 55 pustaka bersama, dibandingkan 64 pada rustyfiles, 84 pada PCManFM, 91 pada Thunar, dan 273 pada Dolphin.
- **Tidak keluar dari komputer Anda.** Tidak mengandung kode jaringan, telemetri, atau akun. Riwayat [kunjungan](../guia/guia.id.md#kunjungan) disimpan di folder pribadi Anda dan bisa Anda jeda atau hapus.

**Batasan.** Hanya berjalan di Linux x86-64. Tidak mengekspos kontrolnya kepada pembaca layar (AT-SPI); untuk mereka dipertahankan sebuah [antarmuka GTK](../desarrollo/desarrollo.id.md#kompatibilitas) terpisah. Tidak menjelajahi sumber daya jaringan (SMB, SFTP) atau isi berkas terkompresi. Tidak menyimpan miniatur di disk. **Buka terminal di sini** memakai Konsole.

## Apa yang bisa Anda lakukan

- Menjelajah dengan tab (hingga delapan) dan membagi masing-masing menjadi dua panel untuk menyalin antarfolder. Lihat [Bekerja dengan dua folder](../guia/guia.id.md#bekerja-dengan-dua-folder).
- Melihat foto di [penampil](../guia/guia.id.md#melihat-gambar), dengan zum, putar, dan layar penuh, atau semuanya sekaligus di [galeri](../guia/guia.id.md#galeri-gambar), dengan batas tingkat subfolder.
- Menyaring folder atau [mencari di subfolder](../guia/guia.id.md#mencari-dan-menyesuaikan) tanpa membedakan huruf besar-kecil maupun tanda aksen, dan melompat ke sebuah berkas dengan mengetik huruf awalnya.
- Menyalin, memindahkan, mengganti nama, dan mengirim ke tong sampah, dengan progres, pembatalan, dan [urungkan](../guia/guia.id.md#transfer-dan-urungkan). Bertukar berkas dengan aplikasi lain melalui seret dan papan klip.
- Melihat di mana Anda menghabiskan waktu di [Kunjungan](../guia/guia.id.md#kunjungan) dan [Terbaru](../guia/guia.id.md#kunjungan), menyimpan [pintasan](../guia/guia.id.md#pintasan) dan favorit, serta [memasang, melepas, dan memperbaiki disk](../guia/guia.id.md#disk) dari **Komputer**.
- Memilih tema terang atau gelap, empat warna aksen, tiga kerapatan, dan lima ukuran ikon. Semuanya juga bisa dioperasikan dengan [papan ketik](../guia/guia.id.md#papan-ketik-dan-tetikus).
- Memakai Faro dalam salah satu dari sepuluh [bahasa](../guia/guia.id.md#bahasa) yang paling banyak dituturkan di dunia. Dimulai dalam bahasa sistem dan bisa diganti dari menu.

## Format

| Format | Di penampil Faro | Miniatur di folder |
| --- | --- | --- |
| JPEG | Rust | Rust, didekode dalam ukuran diperkecil (dari 1/2 hingga 1/8) |
| PNG, WebP | Rust, juga WebP animasi | GdkPixbuf, WebP hanya statis |
| GIF animasi, BMP, TIFF, ICO | Rust | FFmpeg terisolasi |
| QOI, DDS (DXT1, DXT3, dan DXT5), HDR, OpenEXR | Rust. HDR dan OpenEXR dipotong ke rentang tampak, dalam sRGB | FFmpeg terisolasi |
| PNM: PBM, PGM, PPM, dan PAM | Rust | FFmpeg terisolasi; `.pnm`, Rust |
| Targa | Rust | Rust |
| RAW kamera: DNG, CR2, CR3, NEF, ARW, RAF, ORF, RW2, PEF, dan 17 ekstensi lainnya | Pratinjau JPEG yang disimpan kamera, dibaca dalam Rust. Faro tidak memproses data sensor | Pratinjau terkecil yang memenuhi sel, dibaca dalam Rust |
| SVG, SVGZ | librsvg di FFmpeg terisolasi, pada 2048 px, dengan fon sistem | Sama, pada 256 px |
| AVIF, HEIC, HEIF, JPEG XL, PSD, JPEG 2000 | FFmpeg terisolasi | FFmpeg terisolasi |
| PDF | Aplikasi sistem | Halaman pertama, dengan `pdftoppm` terisolasi |
| Video: MP4, MOV, M4V, 3GP, MKV, WebM, AVI, OGV, MPEG, MTS, M2TS, FLV, dan WMV | Aplikasi sistem | Bingkai pertama, dengan FFmpeg terisolasi |
| Teks | Aplikasi sistem | Cuplikan 12 baris di **Rincian** |

“Terisolasi” berarti di dalam `bubblewrap`, tanpa jaringan dan dengan batas sumber daya. Jika sebuah berkas melampaui batas ukuran [penampil](../guia/guia.id.md#melihat-gambar) atau [miniatur](../guia/guia.id.md#perlindungan-data-dan-batasan), isolasi tidak tersedia, atau pembacanya tidak ada, yang ditampilkan adalah ikon jenis berkas. Penampil tidak menyunting gambar.

## Konsumsi terukur

![Membuka folder berisi 10.000 berkas: Faro membutuhkan 59 ms, PCManFM 291 ms, Dolphin 299 ms, rustyfiles 318 ms, dan Thunar 488 ms](../infografias/apertura.gif)

Faro 1.1.1, PCManFM 1.4.0, Thunar 4.20.10, Dolphin 26.08.3, dan rustyfiles 1.3.5 diukur pada komputer yang sama pada 2 Januari 2027, dalam satu rangkaian, di server X virtual (Xvfb) tanpa GPU, dengan profil baru dan jendela 1170 × 744. Tidak adanya GPU merugikan rustyfiles. Angkanya adalah median dari enam putaran untuk membuka folder dan lima putaran untuk miniatur. Setiap pengelola berkas berjalan dalam grup prosesnya sendiri, dan semua yang dijalankan untuknya ikut dihitung, seperti `kioworker` milik Dolphin atau `tumblerd` milik Thunar.

Faro tidak unggul dalam segala hal: **saat menyalin dari jendela, mediannya paling buruk di antara kelimanya dengan berkas besar** dan hanya mengalahkan rustyfiles dengan 10.000 berkas kecil (Faro memastikan setiap berkas tersimpan di disk; PCManFM, Thunar, dan Dolphin tidak). Ini median dari tiga putaran dengan rentang yang tumpang tindih, juga dengan PCManFM pada berkas besar. Metode, rentang, dan pengujian lainnya ada di [docs/rendimiento/comparativa.id.md](../rendimiento/comparativa.id.md).

![Miniatur 48 foto: CPU per miniatur, Thunar 23 ms, Dolphin 25 ms, Faro 27 ms, rustyfiles 89 ms, dan PCManFM 125 ms; Faro memakai 29,1 MiB dalam satu proses](../infografias/miniaturas.gif)

## Kompilasi dan pemasangan

Di CachyOS dan Arch diperlukan NASM, Make, GCC, Rust ≥ 1.85 dengan Cargo, pkgconf, SDL3 ≥ 3.2, wayland-client ≥ 1.24, libX11, Cairo, Pango, GLib/GIO ≥ 2.72, SQLite ≥ 3.38, dan GdkPixbuf. Perintah `rsvg-convert` dari librsvg mengubah ikon menjadi PNG saat kompilasi. Berkas eksekusi membawa sumber dayanya di dalamnya. Kompilasi pertama mengunduh pustaka Rust yang ditetapkan di `visor/Cargo.lock`. Python menghasilkan katalog bahasa dan menjalankan pengujian. Untuk melepas di subfolder dan mengoperasikan keturunan hasil pencarian digunakan `openat2`. Jika kernel tidak mengizinkan resolusi terbatas, operasi ditolak.

```sh
make -j
./build/faro .
make install
```

Menu disk menggunakan UDisks2 dan agen otorisasi Polkit dari desktop. Utilitas `ntfs-3g` diperlukan untuk memeriksa dan memperbaiki NTFS.

Untuk miniatur dan penampil format terisolasi diperlukan `bubblewrap` dan `ffmpeg` dengan librsvg; untuk PDF, `pdftoppm` dari Poppler. Tanpanya, berkas-berkas itu ditampilkan dengan ikonnya dan penampil memberi tahu bahwa ia tidak dapat membukanya.

Pemasangan per pengguna mengganti berkas eksekusi `~/.local/bin/faro` dan memperbarui entri menu beserta ikonnya. Tidak mengubah aplikasi bawaan maupun berkas favorit. Jika ada jendela yang terbuka, jalankan jendela lain untuk memakai berkas eksekusi yang baru. `make uninstall` menghapus ketiga berkas yang terpasang dan mempertahankan favorit.

Agar aplikasi KDE lain membuka folder dengan Faro dan memakai pemilih berkasnya, lihat [integrasi dengan KDE](../desarrollo/desarrollo.id.md#integrasi-faro-dengan-desktop-kde).

## Dokumentasi

- [Panduan penggunaan](../guia/guia.id.md): membuka, melihat gambar, tab dan panel, pintasan papan ketik, bahasa, dan perlindungan data.
- [Pengembangan](../desarrollo/desarrollo.id.md): antarmuka GTK, integrasi dengan KDE, pengujian, cara mengukur, dan peta kode.
- [Faro dibandingkan PCManFM, Thunar, Dolphin, dan rustyfiles](../rendimiento/comparativa.id.md): versi, metode, angka beserta rentangnya, batasan perbandingan, dan cara mengulanginya.
- [Pengukuran sebelumnya](../rendimiento/historial.id.md): Faro 0.2.x dibandingkan Dolphin, dibandingkan varian GTK Faro, dan selama migrasi ke SDL3.
- [Perubahan](../changelog/CHANGELOG.id.md): apa yang dibawa setiap versi.
- [Infografis](../infografias/): GIF dalam dokumen ini. `make infografias` membuatnya ulang dengan [tools/infografias](../../tools/infografias/) dari `datos.json`.
- Di dalam Faro, **F1** membuka panduan pintasan, dengan satu halaman untuk penampil dan galeri.
