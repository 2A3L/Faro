[English](README.en.md) · [中文](README.zh-CN.md) · [हिन्दी](README.hi.md) · [Español](README.md) · [العربية](README.ar.md) · [Français](README.fr.md) · [বাংলা](README.bn.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · **Bahasa Indonesia**

# Faro 1.0.1

Pengelola berkas untuk Linux x86-64, ditulis dalam assembler NASM, dengan penampil gambar dalam Rust di dalam berkas eksekusi yang sama. Membuka folder berisi 10.000 berkas dalam sekitar 70 ms dan memakai sekitar 20 MiB memori. Memiliki tab, panel ganda, galeri gambar beserta subfolder, penampil terintegrasi, pencarian di subfolder, dan urungkan.

Antarmukanya, “klien ringan”, memakai SDL3 untuk jendela dan masukan, Cairo untuk penggambaran, dan Pango untuk teks. Berjalan di Wayland natif, melalui memori bersama, dan di X11 dengan permukaan CPU. GIO menangani asosiasi berkas, volume, dan tong sampah.

![Faro dalam angka: berkas eksekusi 4,9 MB, membuka 10.000 berkas dalam 73 ms, membaca lebih dari 20 format gambar, dan memuat 55 pustaka, dibandingkan 84 pada PCManFM, 91 pada Thunar, dan 273 pada Dolphin](docs/infografias/resumen.gif)

**Isi:** [Mengapa Faro](#mengapa-faro) · [Apa yang bisa Anda lakukan](#apa-yang-bisa-anda-lakukan) · [Format](#format) · [Konsumsi terukur](#konsumsi-terukur) · [Membuka](#membuka) · [Papan ketik dan tetikus](#papan-ketik-dan-tetikus) · [Mencari dan menyesuaikan](#mencari-dan-menyesuaikan) · [Bahasa](#bahasa) · [Transfer dan urungkan](#transfer-dan-urungkan) · [Perlindungan data](#perlindungan-data-dan-batasan) · [Kompilasi dan pemasangan](#kompilasi-dan-pemasangan) · [Pengujian](#pengujian) · [Dokumentasi](#dokumentasi) · [Kode](#kode)

## Mengapa Faro

- **Membuka folder dengan cepat dan hemat memori.** Dengan 10.000 berkas, isinya tampil dalam 73 ms, 4,4 kali lebih cepat daripada PCManFM, yang tercepat berikutnya dari keempat pengelola berkas yang diukur, dan memakai 19 MiB, kurang dari setengah PCManFM. Angka-angkanya ada [di bawah](#konsumsi-terukur).
- **Membuat miniatur tanpa boros.** Setiap miniatur foto 12 megapiksel menghabiskan 28 ms CPU, mirip dengan Thunar (26 ms) dan Dolphin (29 ms); PCManFM menghabiskan 125 ms. Dengan 24 miniatur terlihat, Faro memakai 26,5 MiB dalam satu proses; yang lain, dengan 48, dari 40 hingga 119 MiB. JPEG didekode langsung dalam ukuran yang sudah diperkecil, tanpa melalui foto utuh.
- **Gambar dilihat di dalam pengelola berkas.** Ada penampil dan sebuah [galeri](#galeri-gambar) yang juga mengumpulkan foto dari subfolder. Anda bisa menghapus, menyalin, atau mengganti nama tanpa keluar darinya. Membaca lebih dari 20 format gambar, termasuk RAW kamera. Lihat [tabel format](#format).
- **Mengisolasi pembaca format yang paling berisiko.** PDF, video, SVG, AVIF, HEIC, JPEG XL, PSD, dan JPEG 2000 dibuka dengan `ffmpeg` atau `pdftoppm` di dalam `bubblewrap`, lingkungan yang terisolasi dari bagian sistem lainnya. Di sana mereka tidak punya jaringan, hanya menerima berkas itu, dan bekerja dengan batas memori, CPU, dan waktu. Sisanya dibaca oleh kode Rust dengan batas ukuran.
- **Tidak menimpa berkas Anda.** Salinan tidak pernah mengganti berkas yang sudah ada. Urungkan memeriksa bahwa item masih sama sebelum menyentuhnya. Tong sampah meminta konfirmasi. Lihat [Perlindungan data](#perlindungan-data-dan-batasan).
- **Hanya satu berkas eksekusi 4,9 MB** yang tidak memerlukan GTK, Qt, atau pustaka KDE. Setelah terbuka, ia memuat 55 pustaka bersama, dibandingkan 84 pada PCManFM, 91 pada Thunar, dan 273 pada Dolphin.
- **Tidak keluar dari komputer Anda.** Tidak mengandung kode jaringan, telemetri, atau akun. Riwayat [kunjungan](#kunjungan) disimpan di folder pribadi Anda dan bisa Anda jeda atau hapus.

**Batasan.** Hanya berjalan di Linux x86-64. Tidak mengekspos kontrolnya kepada pembaca layar (AT-SPI); untuk mereka dipertahankan sebuah [antarmuka GTK](#kompatibilitas) terpisah. Tidak menjelajahi sumber daya jaringan (SMB, SFTP) atau isi berkas terkompresi. Tidak menyimpan miniatur di disk. **Buka terminal di sini** memakai Konsole.

## Apa yang bisa Anda lakukan

- Menjelajah dengan tab (hingga delapan) dan membagi masing-masing menjadi dua panel untuk menyalin antarfolder. Lihat [Bekerja dengan dua folder](#bekerja-dengan-dua-folder).
- Melihat foto di [penampil](#melihat-gambar), dengan zum, putar, dan layar penuh, atau semuanya sekaligus di [galeri](#galeri-gambar), dengan batas tingkat subfolder.
- Menyaring folder atau [mencari di subfolder](#mencari-dan-menyesuaikan) tanpa membedakan huruf besar-kecil maupun tanda aksen, dan melompat ke sebuah berkas dengan mengetik huruf awalnya.
- Menyalin, memindahkan, mengganti nama, dan mengirim ke tong sampah, dengan progres, pembatalan, dan [urungkan](#transfer-dan-urungkan). Bertukar berkas dengan aplikasi lain melalui seret dan papan klip.
- Melihat di mana Anda menghabiskan waktu di [Kunjungan](#kunjungan) dan [Terbaru](#kunjungan), menyimpan [pintasan](#pintasan) dan favorit, serta mengaitkan disk dari **Komputer**.
- Memilih tema terang atau gelap, empat warna aksen, tiga kerapatan, dan lima ukuran ikon. Semuanya juga bisa dioperasikan dengan [papan ketik](#papan-ketik-dan-tetikus).
- Memakai Faro dalam salah satu dari sepuluh [bahasa](#bahasa) yang paling banyak dituturkan di dunia. Dimulai dalam bahasa sistem dan bisa diganti dari menu.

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

“Terisolasi” berarti di dalam `bubblewrap`, tanpa jaringan dan dengan batas sumber daya. Penampil menerima berkas hingga 256 MiB dan 100 megapiksel. Miniatur, hingga 24 MiB dan 36 megapiksel; dari RAW hanya 32 MiB pertama yang dibaca. Di luar batas tersebut, tanpa isolasi yang tersedia, atau tanpa pembaca yang terpasang, yang ditampilkan adalah ikon jenis berkas. Penampil tidak menyunting gambar.

## Konsumsi terukur

![Membuka folder berisi 10.000 berkas: Faro membutuhkan 73 ms, PCManFM 322 ms, Dolphin 420 ms, dan Thunar 510 ms](docs/infografias/apertura.gif)

Faro 1.0, PCManFM 1.4.0, Thunar 4.20.10, dan Dolphin 26.08.3 diukur pada komputer yang sama pada 31 Desember 2026, di server X virtual (Xvfb), dengan profil baru dan jendela 1170 × 744. Angkanya adalah median dari enam putaran untuk membuka folder dan lima putaran untuk miniatur. Setiap pengelola berkas berjalan dalam grup prosesnya sendiri, dan semua yang dijalankan untuknya ikut dihitung, seperti `kioworker` milik Dolphin atau `tumblerd` milik Thunar. Metode lengkap dan rentang tiap putaran ada di [docs/comparativa.id.md](docs/comparativa.id.md).

**Membuka folder.** Diukur waktu hingga dua nama pertama dan jumlah total berkas terlihat, serta CPU yang terpakai sampai saat itu. Memori adalah PSS dari semua prosesnya: memori sendiri ditambah bagiannya dari memori yang dibagi dengan program lain.

| Berkas | Metrik | Faro | PCManFM | Thunar | Dolphin |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Terlihat | 54 ms | 139 ms | 206 ms | 392 ms |
| 100 | CPU saat membuka | 43 ms | 158 ms | 239 ms | 238 ms |
| 100 | Memori | 16,0 MiB | 38,5 MiB | 70,5 MiB | 88,6 MiB |
| 10.000 | Terlihat | 73 ms | 322 ms | 510 ms | 420 ms |
| 10.000 | CPU saat membuka | 66 ms | 372 ms | 652 ms | 597 ms |
| 10.000 | Memori | 19,0 MiB | 46,5 MiB | 102,2 MiB | 98,5 MiB |

Saat diam, Faro memakai 1 ms CPU setiap 1,5 s; yang lain hampir selalu 0.

![Miniatur 48 foto: Faro memakai 28 ms CPU per miniatur, dengan 24 terlihat, 26,5 MiB dan satu proses; Thunar 26 ms dengan 74,3 MiB; Dolphin 29 ms dengan 118,7 MiB; PCManFM 125 ms dengan 39,8 MiB](docs/infografias/miniaturas.gif)

**Miniatur 48 foto JPEG 12 megapiksel**, tanpa tembolok sebelumnya. Setiap pengelola berkas menampilkan sebanyak yang muat dengan ukuran ikon bawaannya, sehingga yang dibandingkan adalah CPU per miniatur. Memori tidak dibandingkan pada jumlah miniatur yang sama: Faro menampilkan 24 dan yang lain 48.

| Metrik | Faro | PCManFM | Thunar | Dolphin |
| --- | ---: | ---: | ---: | ---: |
| Miniatur terlihat | 24 | 48 | 48 | 48 |
| Total CPU | 0,68 s | 5,99 s | 1,23 s | 1,40 s |
| CPU per miniatur | 28 ms | 125 ms | 26 ms | 29 ms |
| Memori semua prosesnya | 26,5 MiB | 39,8 MiB | 74,3 MiB | 118,7 MiB |
| Proses | 1 | 7 | 12 | 8 |

Dolphin dan Thunar menyimpan miniatur di disk: saat kembali ke folder dengan profil yang sama, mereka memakai 0,35 dan 0,37 s CPU. PCManFM kembali memakai 6 s. Faro tidak menulis miniatur ke disk: ia menyimpannya di memori, dengan batas 8 MiB, selama masih terbuka, dan saat kembali memakai 0,71 s. Angka-angka ini bergantung pada komputer, beban, dan pustaka yang terpasang.

## Membuka

Cari **Faro** di menu aplikasi. Buka folder dengan klik ganda atau pilih sebuah item lalu tekan **Enter**. Gambar dibuka di [penampil Faro](#melihat-gambar). Berkas lainnya diserahkan ke aplikasi yang terkait dengan jenisnya di desktop. Tombol kanan pada sebuah item membuka tindakannya. Di galeri, pada hasil pencarian di subfolder, dan pada tautan simbolis, **Buka lokasi** menuju folder yang memuat berkas tersebut, atau folder tujuannya jika berupa tautan, dan membiarkannya terpilih. **Buka dengan Code** mengirim berkas dan folder terpilih ke `code`. Untuk satu folder, **Buka terminal di sini** menjalankan Konsole di dalamnya. Saat menekan tombol kanan pada latar belakang, kedua opsi memakai folder panel saat ini. Di sana Anda juga bisa menampilkan berkas tersembunyi dan menyegarkan tampilan.

Anda juga bisa menjalankan Faro dari terminal. Tanpa argumen, ia membuka folder pribadi Anda. Jika menerima sebuah berkas, ia menampilkan folder yang memuatnya.

```sh
faro
faro ~/Descargas
```

### Melihat gambar

Pilih sebuah gambar dan tekan **Spasi** untuk melihatnya pada sebuah kartu di atas folder. **Enter** atau klik ganda membukanya di penampil, yang menempati jendela Faro. Tombol panah, PgUp, dan PgDn menelusuri gambar sesuai urutan dan saringan folder. Home dan End menuju yang pertama dan terakhir. **Esc** kembali ke folder dengan gambar yang dilihat terpilih. Pada kartu, **Spasi** juga menutupnya. Membuka dan menutup kartu tanpa menelusuri mempertahankan pilihan yang Anda miliki. Untuk menandai berkas tanpa membuka kartu, gunakan **Ctrl + Spasi**.

Di penampil, roda memperbesar ke arah penunjuk dan menyeret akan menggeser gambar yang diperbesar. **0** memaskan gambar ke jendela, **1** menampilkannya dalam ukuran asli, serta **+** dan **−** mengubah zum. **R** memutar ke kanan dan **Shift + R** ke kiri. Putaran hanya memengaruhi layar. **F** atau **F11** mengalihkan layar penuh dan **Esc** keluar darinya sebelum menutup. Area transparan terlihat di atas pola papan catur.

Tindakan berkas diterapkan pada gambar yang terlihat, juga jika Anda memilih beberapa. **Delete** meminta konfirmasi dan beralih ke yang berikutnya. Jika Anda mengganti namanya, penampil tetap menampilkan foto yang sama. **Ctrl + C**, **Ctrl + X**, **F2**, dan **Ctrl + Z** berfungsi sama seperti di folder. Tombol kanan membuka menu berkas. **Buka dengan aplikasi lain** menyerahkannya ke aplikasi bawaan desktop.

Penampil membuka format-format pada [tabel](#format). Dua utas membaca di latar belakang dan juga menyiapkan gambar sebelumnya dan berikutnya pada skala jendela. Hanya gambar saat ini yang mempertahankan resolusi penuhnya. Yang sudah dilihat disimpan dalam ukuran pas jendela, dengan batas 128 MiB, dan memori dibebaskan saat penampil ditutup. Pembacaan serentak berbagi anggaran 1 GiB. Batasnya 256 MiB per berkas, 100 megapiksel, dan 32.767 piksel per sisi. Animasi menerima hingga 192 MiB dan 4.096 bingkai. Penampil tidak mengikuti tautan simbolis. **Enter** pada gambar yang ditautkan memakai aplikasi sistem.

### Galeri gambar

Untuk melihat sekaligus gambar dari sebuah folder dan subfoldernya, tekan tombol kanan pada folder dan pilih **Lihat gambar**. Faro masuk ke dalamnya dan hanya menampilkan gambar yang bisa dibuka penampil, sebagai ikon dan dengan jalur relatifnya. Folder, berkas lain, dan tautan simbolis tidak disertakan. Untuk folder saat ini gunakan tombol **Gambar**, tombol ketiga dari tombol tampilan di kanan atas, di samping **Ikon** dan **Daftar**, atau **Ctrl + 3**, **Ctrl + G**, atau **Lihat gambar** di menu latar belakang. **Ctrl + G** juga berfungsi untuk keluar. **Ikon** dan **Daftar** (**Ctrl + 1** dan **Ctrl + 2**) keluar dari galeri. Bagian bawah menunjukkan jumlah gambar.

Setiap galeri dimulai dengan **Semua** subfolder. Kontrol **Subfolder** pada bilah menetapkan berapa tingkat yang ditelusuri: **Tidak ada** hanya menampilkan folder itu, **1 tingkat** menambahkan subfolder langsungnya, dan seterusnya. Gunakan **−** dan **+** atau **Alt + −** dan **Alt + +**. Dari **Semua**, **−** beralih ke tingkat tepat di atas gambar yang paling dalam. Ketika batas sudah tidak lagi mengecualikan folder mana pun, kontrol kembali ke **Semua**. Batas yang lebih kecil juga mengurangi pembacaan. Jika ruang kurang, kontrol hanya menampilkan angkanya, dan pada bilah yang paling sempit ia meniadakan label dan **×**.

Dengan urutan menurut **Nama**, galeri berjalan folder demi folder: pertama gambar dari folder itu, lalu gambar tiap subfolder, menurut urutan abjad. Setiap gambar dari subfolder menampilkan foldernya pada satu baris dan nama berkas di bawahnya. Jika tidak muat, folder mempertahankan bagian akhirnya dan nama mempertahankan awal serta ekstensinya. **Spasi**, **Enter**, dan penampil menelusuri gambar galeri sesuai urutannya, dan tindakan berkas berfungsi sama seperti di folder. **Ctrl + F** menyaring menurut jalur yang terlihat. **Ctrl + roda** memperbesar miniatur. **Esc** lebih dulu menghilangkan pemberitahuan atau pilihan, baru kemudian keluar dari galeri. **Ctrl + G** dan **×** pada kontrol juga keluar. Saat keluar, tampilan sebelumnya dipulihkan, sebagai ikon atau daftar, yang juga diwarisi oleh tab yang dibuka dari galeri. Setiap tab memiliki galerinya sendiri, dan berpindah folder mengakhirinya. Halaman **Gambar** pada panduan (**F1**) merangkum pintasan penampil dan galeri.

Untuk membuat folder atau berkas, keluarlah dulu dari galeri: di dalamnya mereka hanya akan terlihat jika berupa gambar. **Tempel** tetap berfungsi. Galeri diperbarui ketika sebuah gambar dibuat, dipindahkan, dihapus, atau selesai ditulis. Berlaku batas yang sama dengan pencarian di subfolder: tidak mengikuti tautan, dan setiap pembacaan menerima hingga 100.000 entri dan 8.192 subfolder.

### Kunjungan

Tekan **Ctrl + J** atau pilih **Kunjungan** di bilah samping. Dengan panah kiri dan kanan atau **Tab** Anda beralih di antara empat tampilan.

- **7 hari terakhir** mengelompokkan kunjungan dalam 168 jam terakhir menurut folder.
- **Per folder** menghitung semua kunjungan tersimpan, tanpa batas usia.
- **Riwayat** menampilkan setiap entri dengan jalur dan waktu lokalnya, dari yang terbaru hingga terlama.
- **Tempat → Tong Sampah** membuka di dalam Faro folder lokal `$XDG_DATA_HOME/Trash/files` (biasanya `~/.local/share/Trash/files`). Tidak menggabungkan tong sampah disk lain dan tidak memulihkan secara otomatis ke lokasi asal.
- **Terbaru** juga dibuka dari **Tempat → Terbaru**, di bawah **Pintasan**. Menampilkan setiap folder sekali, menurut urutan kunjungan terakhir. Berbagi batas, jeda, dan penghapusan dengan Kunjungan.

Klik sebuah baris atau pilih dengan tombol panah lalu tekan **Enter** untuk menuju folder itu. Anda juga bisa memakai roda, bilah gulir, Home, End, PgUp, dan PgDn. **F5** membaca ulang riwayat. **Esc** menutup kotak.

Faro menghitung satu kunjungan saat selesai membuka folder, termasuk folder awal. Mundur atau maju dan membuka folder lain di tab baru dihitung. Memuat ulang tampilan, berganti tab, menggandakan panel, menyaring, mengurutkan, dan menerima perubahan dari disk tidak mengubah hitungan. Jalur yang berbeda dihitung terpisah. Pencatatan terbatas pada navigasi di Faro dan dimulai ketika versi ini digunakan.

Tombol **Batas** atau **Ctrl + L** di dalam Kunjungan memungkinkan Anda mengetik angka dari 1 hingga 1.000.000. Nilai awalnya **50.000 catatan**. Saat mencapai batas, setiap kunjungan baru menggeser yang terlama. Jika menguranginya akan menghapus catatan, konfirmasi akan diminta. Menaikkannya kemudian tidak memulihkan yang sudah dibuang. Pada riwayat yang sangat besar, kueri dan pemangkasan bisa memakan waktu.

**Jeda** atau **P** menghentikan pencatatan dan mempertahankan entri sebelumnya. **Lanjutkan** mengaktifkannya kembali. **Hapus riwayat** atau **Delete** meminta konfirmasi dan mempertahankan pengaturan. Jendela-jendela berbagi konfigurasi. Basis data SQLite lokal berisi jalur dan tanggal, tanpa enkripsi sendiri, di `$XDG_STATE_HOME/faro/visits.sqlite3` atau `~/.local/state/faro/visits.sqlite3`. Menutup atau menghapus pemasangan Faro mempertahankan data ini.

### Memilih dengan mengetik

Di tampilan berkas, tekan sebuah huruf awal untuk memilih kecocokan berikutnya, tanpa menyaring daftar. Misalnya, jika Anda sudah memilih **Album**, tekan **A** untuk beralih ke **Arsip**. Ulangi huruf itu untuk menelusuri kecocokan secara melingkar. Ketik beberapa huruf dengan jeda kurang dari satu detik untuk mencari awalan. Perbandingan mengabaikan huruf besar-kecil dan tanda aksen. Tanpa kecocokan, pilihan dipertahankan. Tekan **Enter** untuk membuka. Di bidang teks Anda bisa terus mengetik seperti biasa.

### Pintasan

Di **Tempat → Pintasan** dikumpulkan tautan yang dibuat di Faro. Pilih sebuah folder atau beberapa item, tekan tombol kanan, dan pilih **Tambah ke Pintasan**. Untuk membuka folder di tab lain, Anda juga bisa memakai klik tengah.

Tautan disimpan di `$XDG_DATA_HOME/faro/Accesos directos`, biasanya `~/.local/share/faro/Accesos directos`. Berkasnya tidak perlu disalin. Jika dua nama sama, Faro menambahkan angka pada tautan baru. **F2** mengganti nama pintasan dan **Delete** memungkinkan Anda mengirimnya ke tong sampah. Aslinya dipertahankan. Jika Anda memindahkan aslinya, hapus pintasan lama dan tambahkan lagi di lokasi barunya. **Buka lokasi** pada sebuah pintasan menampilkan aslinya di foldernya. Bintang Favorit tetap menyematkan folder satu per satu di panel samping.

### Disk

Di **Komputer**, volume yang tersedia tetapi belum dikaitkan tampil dengan status **Belum dikaitkan**. Tekan salah satunya untuk mengaitkan dan membukanya. Jika sistem menolak operasi itu, Faro menampilkan galatnya.

### Memilih dengan tetikus

Seret dari latar belakang atau dari ruang kosong antaritem untuk menggambar persegi panjang. Dalam daftar, Anda juga bisa memulai di sebelah kanan nama. Tahan **Ctrl** untuk menambah ke pilihan atau memulai di atas ikon. Dekatkan penunjuk ke tepi atas atau bawah untuk menggulir tampilan. **Esc** memulihkan pilihan sebelumnya. Jika ingin menyalin dengan menyeret, mulailah di atas ikon atau nama berkas.

### Bekerja dengan dua folder

Gunakan **Tab baru** di samping **Baru** untuk menggandakan lokasi aktif. Pada jendela kecil, tombol itu disingkat menjadi **Tab** atau menjadi ikon tab dengan tanda plus.

1. Buka folder sumber dan tekan **F3** untuk membagi tab. Di panel kedua gunakan **Ctrl + L** untuk menuju tujuan.
2. Dengan **F6** kembali ke sumber. Pilih berkas dan seret ke panel lain. Anda juga bisa memakai **Ctrl + C**, **F6**, dan **Ctrl + V**.
3. Jika sebuah nama sudah terpakai, pilih **Batal**, **Lewati**, atau **Simpan keduanya**. Opsi ketiga membuat nama yang belum terpakai seperti `foto (salinan 2).jpg`. Berkas yang sudah ada di tujuan dipertahankan.
4. **Ctrl + Z** mengurungkan item terakhir yang selesai. **F3** menutup pembagian dan membiarkan panel yang berfokus tetap terlihat.

Garis berwarna menandai panel aktif. Setiap tab mempertahankan folder, saringan, pilihan, mode tampilan, riwayat, dan posisi gulirnya. Anda bisa membuka hingga delapan tab, masing-masing dengan satu atau dua panel. Klik tengah pada folder membukanya di tab lain. Pada tab, klik tengah menutupnya.

### Papan ketik dan tetikus

| Tindakan | Pintasan |
| --- | --- |
| Menggandakan lokasi di tab baru | Ctrl + T |
| Berganti tab | Ctrl + Tab atau Ctrl + Shift + Tab |
| Menutup tab, atau jendela jika itu yang terakhir | Ctrl + W |
| Membagi atau menggabungkan tampilan | F3 |
| Mengaktifkan panel lain | F6 atau klik pada panel |
| Menyunting jalur, termasuk jalur relatif dan `~/` | Ctrl + L |
| Menelusuri kontrol yang terlihat ke dua arah | Tab atau Shift + Tab |
| Memindahkan pilihan di folder | Panah, Home, End, PgUp, dan PgDn |
| Beralih dari saringan ke hasilnya | Tab atau ↓ |
| Melihat hitungan, riwayat, dan konfigurasi kunjungan | Ctrl + J |
| Melompat ke kecocokan berikutnya | Huruf awal atau awalan |
| Menyaring menurut nama di folder saat ini | Ctrl + F |
| Mencari juga di subfolder | Ctrl + Shift + F |
| Membuka satu-satunya hasil saringan | Enter |
| Mundur, maju, dan naik satu tingkat | Alt + ←, Alt + →, Alt + ↑ |
| Ke Beranda | Alt + Home |
| Ikon, daftar dengan ukuran dan tanggal, atau hanya gambar | Ctrl + 1, Ctrl + 2, Ctrl + 3 |
| Menampilkan atau menyembunyikan berkas tersembunyi | Ctrl + H |
| Menyimpan atau menghapus folder saat ini dari Favorit | Ctrl + D |
| Melihat rincian dan pratinjau | F4 |
| Menyegarkan folder | F5 |
| Menampilkan atau menyembunyikan Tempat | F9 |
| Membuat folder atau berkas kosong | Ctrl + Shift + N, Ctrl + N |
| Mengganti nama item terpilih | F2 |
| Memilih semua atau membatalkan pilihan | Ctrl + A, Ctrl + Shift + A |
| Menyalin, memotong, dan menempel antarjendela dan aplikasi | Ctrl + C, Ctrl + X, Ctrl + V |
| Mengurungkan operasi berkas terakhir | Ctrl + Z |
| Membuka Penampilan | Ctrl + koma |
| Memperbesar, memperkecil, atau mengatur ulang ikon | Ctrl + roda, Ctrl + plus, Ctrl + minus, atau Ctrl + 0 |
| Menyalin jalur sebagai teks ke papan klip desktop | Ctrl + Shift + C |
| Meminta konfirmasi untuk memindahkan ke tong sampah | Delete |
| Pratinjau gambar atau membukanya di penampil | Spasi, Enter |
| Membuka atau menutup galeri gambar folder | Ctrl + G |
| Mengubah tingkat subfolder galeri | Alt + −, Alt + + |
| Menandai atau menghapus tanda item yang berfokus | Ctrl + Spasi |
| Keluar dari penyuntingan atau saringan, membatalkan transfer, menghapus pilihan, atau keluar dari galeri | Esc |
| Melihat pintasan papan ketik | F1 |
| Menutup seluruh jendela | Ctrl + Q |

Roda menggulir area di bawah penunjuk, termasuk Tempat dan Rincian. Pada jendela kecil, F9 dan F4 memberi ruang bagi panel yang diminta. Tombol-tombol menampilkan pintasannya saat penunjuk berhenti di atasnya. Menu **Nama** memungkinkan pengurutan menurut nama, tanggal, atau ukuran. Folder muncul lebih dulu. Ctrl dan Shift memungkinkan pemilihan beberapa item. Bintang menyimpan favorit di `$XDG_CONFIG_HOME/faro/favorites.v1`, biasanya `~/.config/faro/favorites.v1`. Tanda × pada sebuah favorit hanya menghapus pintasannya.

## Mencari dan menyesuaikan

**Ctrl + F** menyaring folder yang terlihat. **Ctrl + Shift + F** menelusuri subfolder di latar belakang. Keduanya mengabaikan huruf besar-kecil dan tanda aksen. Misalnya, `fotografia` menemukan `Fotografía`. Kueri dengan `/` mencari di jalur relatif. Hasilnya menampilkan jalur itu untuk membedakan nama yang berulang. Tekan **Tab** atau **↓** untuk beralih ke berkas dan **Esc** untuk keluar dari pencarian.

Pencarian rekursif tidak mengikuti tautan dan membatasi setiap penelusuran hingga 100.000 entri, 8.192 subfolder, 32 tingkat, dan perkiraan sekitar 48 MiB indeks. Jika pembacaan tidak lengkap, sebuah pemberitahuan ditampilkan. Biayanya bergantung pada ukuran setiap pohon yang dibuka. **F5** memperbarui hasil.

Di **Opsi lainnya → Penampilan**, pilih tema terang atau gelap, aksen mint, biru, lila, atau koral, tiga kerapatan, dan lima ukuran ikon. Gunakan tombol panah untuk mencobanya, **Enter** untuk menyimpan, dan **Esc** untuk membatalkan. Preferensi disimpan di `$XDG_CONFIG_HOME/faro/appearance.v1`, biasanya `~/.config/faro/appearance.v1`. Pengaturan zum cepat disimpan seketika.

## Bahasa

Faro berbicara dalam bahasa Inggris, Tionghoa Sederhana, Hindi, Spanyol, Arab, Prancis, Bengali, Portugis Brasil, Rusia, dan Indonesia, sepuluh bahasa yang paling banyak dituturkan menurut Ethnologue (2025). Saat pertama dijalankan, bahasa sistem yang dipakai: `LC_ALL`, `LC_MESSAGES`, atau `LANG`, dan daftar preferensi `LANGUAGE`. Dengan locale `C` atau `POSIX`, bahasanya tetap Spanyol, bahasa aslinya. Jika sistem meminta bahasa yang tidak dimiliki Faro, ia memakai bahasa Inggris.

Untuk menggantinya, buka **Opsi lainnya → Bahasa**. Setiap bahasa tampil dengan namanya sendiri. Perubahan diterapkan seketika dan disimpan di `~/.config/faro/language.v1`. Berkas itu diutamakan di atas lingkungan pada peluncuran berikutnya; jika Anda menghapusnya, Faro kembali mengikuti sistem.

- Terjemahan ada di [i18n/](i18n/), dalam format PO. `make pot` mengekstrak 517 teks antarmuka dari berkas eksekusi ke `i18n/faro.pot`. Saat kompilasi, [catalogo.py](tools/i18n/catalogo.py) mengubah berkas `.po` menjadi tabel di dalam berkas eksekusi itu sendiri: tidak ada berkas yang perlu dipasang dan tidak ada gettext saat berjalan. Jika sebuah terjemahan tidak ada, teks dalam bahasa Spanyol yang ditampilkan.
- Tanggal, ukuran, dan pesan galat sistem mengikuti locale sistem, bukan bahasa yang dipilih di Faro.
- Bahasa Arab dibaca dari kanan ke kiri di dalam setiap baris, tetapi tata letak jendela tidak dicerminkan.
- Antarmuka GTK lama dan nama pintasan yang disimpan di disk tetap dalam bahasa Spanyol.

## Transfer dan urungkan

- Menyeret menawarkan penyalinan, baik antarpanel maupun dengan aplikasi lain. Lepaskan di latar belakang panel atau langsung di sebuah folder. Untuk memindahkan, gunakan **Ctrl + X** dan **Ctrl + V**. Penerima eksternal menentukan opsi apa yang ditampilkannya.
- Papan klip bertukar jalur lokal melalui `text/uri-list`, format GNOME, dan penanda potong KDE. Jika pengelola papan klip kehilangan penanda itu, yang diterima adalah salinan. Teks polos tidak pernah ditafsirkan sebagai daftar berkas. **Ctrl + Shift + C** menyalin jalur sebagai teks.
- Pada pekerjaan yang memakan waktu lama, Faro menampilkan kemajuan dan memungkinkan pembatalan. Jika total bita diketahui, ia menghitung persentase, kecepatan, dan sisa waktu. Pada pohon tanpa ukuran total yang diketahui, ia menunjukkan item dan bita yang sudah diproses.
- Setiap jendela mengingat hingga **24 item** yang telah selesai. Dalam satu batch, item diurungkan satu per satu dalam urutan terbalik. Mengurungkan penyalinan atau pembuatan mengirim hasilnya ke tong sampah. Mengurungkan pemindahan atau penggantian nama mencoba memulihkan nama asli tanpa mengganti apa pun. Jika sudah terpakai, kosongkan lokasi itu dan tekan lagi **Ctrl + Z**.
- Faro memverifikasi identitas dan metadata sebelum bertindak. Jika item telah berubah atau datanya tidak cukup, ia tidak menyingkirkannya. Pada pohon dengan lebih dari 32.768 simpul atau 128 tingkat, pembalikan itu dinonaktifkan. Riwayat menyimpan deskriptor yang dapat membuat sebuah drive tetap sibuk sampai jendela ditutup. **Ctrl + Z** diabaikan saat Anda mengetik di sebuah bidang dan **Ctrl + Shift + Z** tidak menjalankan urungkan lagi.
- Untuk memulihkan dari tong sampah lokal XDG, Faro memeriksa objek yang disimpan dan informasi pemulihannya. Pada tong sampah di volume lain dan pada kasus yang ambigu, gunakan tong sampah desktop.

## Perlindungan data dan batasan

- Salinan disiapkan di tujuan dan diterbitkan dengan `renameat2(RENAME_NOREPLACE)`. Jika nama sudah ada, berkas yang ada dipertahankan. Penyalinan pohon menghormati tautan simbolis, termasuk yang rusak. Batasnya 128 tingkat direktori.
- Pemindahan dan penggantian nama terbatas pada sistem berkas yang sama. Antarvolume, Anda bisa menyalin dan memverifikasi hasilnya sebelum memutuskan apa yang akan dilakukan pada aslinya.
- Sebuah batch berhenti pada galat pertama dan mempertahankan operasi yang sudah selesai. Esc meminta pembatalan. Tidak menyela penerbitan yang sudah selesai.
- Tong sampah memerlukan konfirmasi dan menjadikan **Batal** sebagai jawaban bawaan. Jika tidak ada tong sampah yang tersedia, Faro mempertahankan aslinya dan menunjukkan galatnya.
- Salinan mempertahankan data dan izin dasar berkas biasa. Tidak mereplikasi ACL, atribut diperluas, atau hubungan tautan keras. Pohon yang sedang disunting secara bersamaan bukan merupakan snapshot.
- Miniatur dihitung di latar belakang, dengan batas 24 MiB per berkas, 36 megapiksel, dan 16.384 piksel per sisi. Dari sebuah RAW hanya 32 MiB pertama yang dibaca. Tembolok miniatur dan cuplikan memiliki anggaran 8 MiB. Pada kisi yang sangat besar, resolusi miniatur disesuaikan. Memori dekode sementara dihitung terpisah. Cuplikan teks dibatasi 12 baris dan 1.024 bita. Panel tidak mengikuti tautan dan tidak membuka berkas khusus.
- Saat membuka atau mengubah sebuah entri, Faro mencocokkan identitasnya di disk dengan pilihan yang terlihat. Saat membuat, memindahkan, menyalin, atau mengganti nama, ia juga memeriksa folder tujuan. Jika sebuah folder diganti selama dialog berlangsung, operasi dibatalkan. Penyalinan atau pemotongan yang gagal membuang papan klip internal sebelumnya.

### Miniatur dan pratinjau

JPEG didekode dalam Rust dalam ukuran yang sudah diperkecil. Dari RAW kamera dipakai pratinjau tertanam terkecil yang masih memenuhi sel, diorientasikan seperti fotonya. Targa dan PNM juga dibaca oleh pustaka Rust milik penampil, tanpa proses bantu. PNG dan WebP statis melewati GdkPixbuf. Format lain pada [tabel](#format) memakai `ffmpeg` atau `pdftoppm` dari Poppler di dalam `bubblewrap`, hanya ketika diperlukan. Para pembaca menerima sebuah deskriptor berkas, bekerja tanpa jaringan, dan memiliki batas sumber daya. Jika sistem menghalangi isolasi atau sebuah pembaca tidak ada, ikon dipertahankan. Video lebih dari 64 GiB dan PDF lebih dari 64 MiB dilewati.

## Kompilasi dan pemasangan

Di CachyOS dan Arch diperlukan NASM, Make, GCC untuk penautan, Rust ≥ 1.85 dengan Cargo, pkgconf, SDL3 ≥ 3.2, wayland-client ≥ 1.24, libX11, Cairo, Pango, GLib/GIO ≥ 2.72, SQLite ≥ 3.38, dan GdkPixbuf. Perintah `rsvg-convert` dari librsvg mengubah ikon menjadi PNG saat kompilasi. Berkas eksekusi membawa sumber dayanya di dalamnya. Kompilasi pertama mengunduh pustaka Rust yang ditetapkan di `visor/Cargo.lock`. Python hanya terlibat dalam pengujian. Untuk melepas di subfolder dan mengoperasikan keturunan hasil pencarian digunakan `openat2`. Jika kernel tidak mengizinkan resolusi terbatas, operasi ditolak.

```sh
make -j
./build/faro .
make install
```

Untuk miniatur dan penampil format terisolasi diperlukan `bubblewrap` dan `ffmpeg` dengan librsvg; untuk PDF, `pdftoppm` dari Poppler. Tanpanya, berkas-berkas itu ditampilkan dengan ikonnya dan penampil memberi tahu bahwa ia tidak dapat membukanya.

Pemasangan per pengguna mengganti berkas eksekusi `~/.local/bin/faro` dan memperbarui entri menu beserta ikonnya. Tidak mengubah aplikasi bawaan maupun berkas favorit. Jika ada jendela yang terbuka, jalankan jendela lain untuk memakai berkas eksekusi yang baru. `make uninstall` menghapus ketiga berkas yang terpasang dan mempertahankan favorit.

### Kompatibilitas

Klien ringan menggambar kontrolnya sendiri. Memungkinkan penggunaan papan ketik, teks UTF-8, pemilihan dengan seret, dan papan klip teks. Tidak menyediakan pohon aksesibilitas AT-SPI dari widget GTK. Untuk pengguna pembaca layar dan untuk membandingkan kedua versi, antarmuka sebelumnya dipertahankan sebagai opsi terpisah. Ia berbagi favorit dan mesin operasi. Target normal kompilasi dan pemasangan hanya memerlukan pustaka klien ringan.

```sh
make gtk
./build/faro-gtk .
```

Varian sebelumnya memerlukan GTK 4.12 atau lebih baru dan `glib-compile-resources`. Pada beberapa direktori besar, kisinya bisa dimulai di tengah daftar. Tombol Home mengembalikannya ke awal. Pada klien ringan, baris pertama diperiksa sebelum tombol itu dikirim.

## Pengujian

`make test` memvalidasi ELF, penautannya tanpa GTK maupun Qt, peluncur, dan pengujian klien ringan. Memerlukan Python 3, Pillow, binutils, Xvfb, xauth, xdotool, setxkbmap, dbus-run-session, desktop-file-utils, gettext (`msgfmt`), dan dependensi kompilasi. Operasinya memakai profil dan berkas sementara. `make test-gtk` menguji antarmuka sebelumnya dengan dependensi tambahannya, termasuk PyGObject.

| Pengujian | Apa yang diamati |
| --- | --- |
| `tests/fs.py` | Tabrakan nama, pohon, tautan, berkas jarang (sparse), pembatalan, dan pemulihan tong sampah. |
| `tests/light_preview.py` | Piksel, proporsi, rotasi EXIF, UTF-8, invalidasi, tembolok, antrean miniatur, dan format tanpa pembaca eksternal. |
| `tests/light_ui.py` | Jendela nyata di Xvfb, item pertama dari 10.000, pemilihan, perubahan eksternal, riwayat, favorit, operasi, dan saringan. |
| `tests/workspaces.py` | Tab, panel, seret, tabrakan nama, fokus penyuntingan, pencarian serentak, dan pembukaan item bernama sama. |
| `tests/visits.py` dan `tests/activity.py` | Persistensi, kapasitas, jeda, penghapusan, akses serentak, dan kunjungan nyata dibandingkan pemuatan ulang. |
| `tests/typeahead.py` | Huruf awal, awalan, papan ketik Spanyol, penyuntingan, pengguliran, dan pemisahan panel. |
| `tests/shortcuts.py` | Tautan setelah memulai ulang, klik ganda dan klik tengah, tabrakan nama, nama khusus, perubahan folder, dan pelestarian berkas asli. |
| `tests/marquee.py` | Tepi yang terlihat saat menyeret, himpunan yang disalin, pembatalan, roda, dan isolasi panel. |
| `tests/undo.py` | Identitas, tanda terima, penggantian, perubahan pada keturunan, percobaan ulang, dan batas riwayat. |
| `tests/clipboard.py` dan `tests/foreign_actions.py` | MIME desktop, 9.000 jalur, konten dari luar, dan transfer antara dua proses. |
| `tests/appearance.py` | Tema, kerapatan, zum, konfigurasi rusak, mulai ulang, dan pembatalan. |
| `tests/i18n.py` | Templat cocok dengan teks berkas eksekusi; setiap bahasa menerjemahkan semuanya, dengan penanda format dan nama tombol yang sama, dan lolos `msgfmt --check`. Entri desktop dalam sepuluh bahasa. |
| `tests/language.py` | Penggantian bahasa dari menu, profil tersimpan dan mulai ulang, kembali persis ke bahasa Spanyol, penolakan tautan dan isi yang tidak dikenal, serta pemilihan melalui `LANG` dan `LANGUAGE`. |
| `tests/context.py` | Code dan Konsole dari menu item dan latar belakang, jalur literal, pilihan ganda, dan Tong Sampah lokal tanpa menjalankan aplikasi lain. |
| `tests/volumes.py` | Pengaitan dari **Komputer** tanpa mengubah perangkat komputer. |
| `tests/gallery.py` | Menu folder, saringan gambar, batas tingkat, penampil dan tong sampah di subfolder, Esc, Ctrl+G, berakhir saat bernavigasi, dan **Buka lokasi** dari galeri, pencarian, dan tautan. |
| `tests/viewer.py` dan `make test-visor` | Orientasi EXIF, zum ke arah penunjuk, penelusuran, GIF animasi, format terisolasi, tautan, tong sampah, penggantian nama, layar penuh, dan pratinjau. |
| `tests/open.py` | Asosiasi uji dalam sesi privat, jalur persis dan isi menurut SHA-256, termasuk spasi dan tanda persen literal. |

### Mengukur konsumsi dan respons

[Faro 1.0 dibandingkan PCManFM, Thunar, dan Dolphin](docs/comparativa.id.md) · [Perbandingan Faro 0.2.1 dan 0.2.2 dengan Dolphin](docs/dolphin.id.md) · [Pengukuran Faro 0.2.1 dan migrasi](docs/rendimiento.id.md).

Diperlukan Tesseract dengan bahasa Spanyol. `make bench` mengukur klien ringan. Untuk membandingkan dengan GTK dan dengan variannya tanpa GL/Vulkan, jalankan kedua kompilasi dan selang-selingkan urutan keenam putaran.

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

Untuk membandingkan dengan pengelola berkas lain, `tests/bench_dolphin.py` mengukur pembukaan folder dan `tests/bench_imagenes.py` mengukur miniatur 48 foto, dibandingkan Dolphin atau pengelola berkas yang Anda tentukan dengan `--app Nombre=ruta`. `make infografias` membuat ulang GIF di `docs/infografias` dari angka di `tools/infografias/datos.json`; memerlukan `rsvg-convert` dan `ffmpeg`.

Setiap proses memakai profil baru di Xvfb, jendela 1170 × 744 yang sama, dan folder sementara berisi 100 dan 10.000 berkas. Penghitung waktu membedakan nama pertama yang terlihat dari saat terlihatnya dua nama pertama yang terurut dan jumlah total yang tepat. Kalibrasi dengan OCR dilakukan di luar selang waktu. Memori RSS dan PSS proporsional berasal dari `/proc/PID/smaps_rollup` milik proses jendela. Terhadap pengelola berkas lain, proses yang dijalankan masing-masing juga dijumlahkan, dan layanan yang biasanya sudah berjalan di desktop dijalankan sebelum penghitung waktu ([metode](docs/comparativa.id.md)). Pengujian membiarkan tembolok sistem utuh. Hasilnya bergantung pada pustaka bersama, ukuran jendela, dan beban komputer. Desktop Wayland dan penyimpanan dalam keadaan dingin dievaluasi terpisah.

## Dokumentasi

- [Faro 1.0 dibandingkan PCManFM, Thunar, dan Dolphin](docs/comparativa.id.md): versi, metode, angka beserta rentangnya, batasan perbandingan, dan cara mengulanginya.
- [Faro dan Dolphin pada komputer yang sama](docs/dolphin.id.md): perbandingan Faro 0.2.1 dan 0.2.2 dengan Dolphin serta perangkat pengukurannya.
- [Kinerja Faro](docs/rendimiento.id.md): Faro 0.2.1 dibandingkan varian GTK-nya dan migrasi ke klien ringan.
- [Perubahan](CHANGELOG.id.md): apa yang dibawa setiap versi.
- [Infografis](docs/infografias/): GIF dalam dokumen ini. `make infografias` membuatnya ulang dengan [tools/infografias](tools/infografias/) dari `datos.json`.
- [Integrasi dengan KDE](integration/README.md): jembatan `org.freedesktop.FileManager1` dan pemilih berkas portal, keduanya opsional.
- Di dalam Faro, **F1** membuka panduan pintasan, dengan satu halaman untuk penampil dan galeri.

## Kode

- [visits.asm](src/light/visits.asm) menyimpan peristiwa dan menghasilkan hitungan untuk [Kunjungan](src/light/activity.inc).
- [typeahead.inc](src/light/typeahead.inc) melompat ke kecocokan berikutnya pada nama yang sudah dinormalisasi.
- [shortcuts.asm](src/light/shortcuts.asm) membuat tautan tanpa mengganti berkas yang ada.
- [marquee.inc](src/light/marquee.inc) menghitung dan menggambar pilihan persegi panjang, dengan pengguliran saat mencapai tepi dan pembatalan dengan **Esc**.
- [workspaces.inc](src/light/workspaces.inc) mengoordinasikan tab dan panel dengan model dan tampilan setiap lokasi.
- [search.inc](src/light/search.inc) mendaftar subfolder dan memeriksa identitas setiap induk.
- [drop.inc](src/light/drop.inc), [drag_wl.asm](src/light/drag_wl.asm), [drag_x.asm](src/light/drag_x.asm), dan [clipboard.asm](src/light/clipboard.asm) bertukar berkas dengan desktop.
- [undo.asm](src/light/undo.asm) mengelola riwayat dan [transfer.asm](src/light/transfer.asm) menampilkan progres dan konflik.
- [appearance.asm](src/light/appearance.asm) menyimpan pengaturan penampilan.
- [i18n.asm](src/light/i18n.asm) memilih bahasa dan menerjemahkan setiap teks antarmuka dengan tabel yang dihasilkan [tools/i18n](tools/i18n/) dari [i18n/](i18n/).
- [main.asm](src/light/main.asm), [wayland.asm](src/light/wayland.asm), dan [window.inc](src/light/window.inc) mengelola jendela, pertukaran buffer, dan penyampaian peristiwa.
- [gallery.inc](src/light/gallery.inc) menampilkan galeri gambar beserta batas subfoldernya.
- [viewer.inc](src/light/viewer.inc) mengintegrasikan penampil ke dalam jendela. [visor/](visor/src/) membaca, menskalakan, dan menggambar gambar dalam Rust, serta mendekode miniatur JPEG, RAW, Targa, dan PNM.
- [paint.asm](src/light/paint.asm), [chrome.inc](src/light/chrome.inc), [pointer.inc](src/light/pointer.inc), dan [views.asm](src/light/views.asm) menggambar pengelola berkas dan mengelola fokus.
- [model.asm](src/light/model.asm) mendaftar dan memantau direktori, memproses saringan Unicode, dan mempertahankan pilihan berdasarkan identitas.
- [nav_light.inc](src/light/nav_light.inc), [commands.inc](src/light/commands.inc), [editor.asm](src/light/editor.asm), dan [menu.asm](src/light/menu.asm) mengimplementasikan navigasi, tindakan, penyuntingan, dan menu.
- [inspector.asm](src/light/inspector.asm) dan [preview.asm](src/light/preview.asm) menampilkan rincian, teks, dan miniatur.
- [actions.asm](src/light/actions.asm) menyiapkan operasi yang dijalankan oleh [mesin bersama](src/fs.asm).
- [sidebar.asm](src/light/sidebar.asm) dan [favorites.asm](src/light/favorites.asm) mengelola pintasan, disk, dan ruang yang tersedia.
- [assets/icons](assets/icons) dan [assets/ui](assets/ui) berisi ikon asli. Antarmuka GTK sebelumnya mempertahankan [deskripsi](assets/window.ui) dan [gaya](assets/faro.css)-nya.
