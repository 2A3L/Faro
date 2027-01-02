[English](comparativa.en.md) · [中文](comparativa.zh-CN.md) · [हिन्दी](comparativa.hi.md) · [Español](comparativa.md) · [العربية](comparativa.ar.md) · [Français](comparativa.fr.md) · [বাংলা](comparativa.bn.md) · [Português](comparativa.pt-BR.md) · [Русский](comparativa.ru.md) · **Bahasa Indonesia**

# Faro 1.0 dibandingkan pengelola berkas lain · 31 Desember 2026

Dua pengujian di komputer yang sama, dengan profil baru dan di server X virtual (Xvfb) berukuran 1440 × 960, tanpa kompositor. Jendelanya berukuran 1170 × 744. Angka yang ditampilkan adalah median; di dalam kurung siku, nilai minimum dan maksimum dari semua putaran.

![Membuka folder berisi 10.000 berkas](../infografias/apertura.gif)

- Komputer: CachyOS x86-64, kernel 6.18 LTS, SDL 3.4.20, Cairo 1.18.6, GdkPixbuf 2.44.8 dengan glycin 2.2.6, FFmpeg 9.0.2, dan bubblewrap 0.13.1.
- Faro 1.0 dalam pengembangan, di atas `8ee60c5` · SHA-256 `53e6e4b560ac96df74f49757b0259a9ee64a002c5d1a4a03967396e2116c45f2` · 4.891.392 bita.
- PCManFM 1.4.0 (GTK 3, LXDE) · `0626f3bbde791c0e4b331416108c8f5b1d79fc08bd8352ffe5713e0ee71e2fff`.
- Thunar 4.20.10 (GTK 3, Xfce) dengan tumbler 4.20.2 · `e8bd3f33d23d08dc8b5898dfaccec48ae1d3989d42fd139af9ab3383b6b0a231`.
- Dolphin 26.08.3 dengan kio-extras 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`.

## Cara pengukuran

- **Grup sendiri.** Setiap pengelola berkas berjalan di grup kontrolnya sendiri (`systemd-run --user --scope`) dengan bus D-Bus privat di dalamnya. CPU dan memori mencakup proses yang memisahkan diri dari pohon prosesnya, seperti `kioworker` milik Dolphin yang menjadi anak init, serta layanan yang diaktifkan pengelola berkas: `tumblerd` dan `xfconfd` pada Thunar, dan pembaca `glycin` milik GdkPixbuf, yang diisolasi dengan `bwrap`, pada PCManFM dan Thunar.
- **Layanan sesi.** Sebelum penghitung waktu dimulai, bus menjalankan apa yang sudah aktif di sebuah desktop: portal-portal dan bus aksesibilitas. Proses mulai dan memorinya tidak dihitung; CPU yang mereka pakai sesudahnya untuk melayani pengelola berkas tetap dihitung.
- **Memori.** PSS: memori milik sendiri ditambah bagian yang menjadi tanggungannya dari memori yang dibagi dengan program lain. Nilainya adalah jumlah dari proses-proses yang hidup di dalam grup.
- **Profil.** Tampilan ikon dan miniatur berkas lokal tanpa batas ukuran. PCManFM memiliki batas bawaan 2 MiB, tepat di atas ukuran foto-foto ini, dan Thunar menyerahkan tugasnya kepada `tumbler`, yang batasnya juga dihapus. Ukuran ikon adalah bawaan pabrik masing-masing. Konfigurasinya ada di `tests/bench_apps.py`.

## Membuka folder

Enam putaran per baris dengan `tests/bench_dolphin.py`, dengan urutan berselang-seling. Isinya folder berkas teks kosong di tmpfs. **Terlihat** adalah waktu sampai dua nama pertama dan jumlah total berkas terlihat; **CPU** adalah CPU yang terpakai sampai bingkai tersebut. RSS adalah milik proses jendela, dengan memori bersama dihitung utuh.

| Berkas | Pengelola berkas | Terlihat (ms) | CPU saat membuka (ms) | PSS grup (MiB) | RSS jendela (MiB) |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Faro 1.0 | 54 [47–69] | 43 [41–53] | 16,0 | 37,1 |
| 100 | PCManFM | 139 [102–207] | 158 [143–162] | 38,5 | 51,7 |
| 100 | Thunar | 206 [194–211] | 239 [234–266] | 70,5 | 52,8 |
| 100 | Dolphin | 392 [236–644] | 238 [208–263] | 88,6 | 115,2 |
| 10.000 | Faro 1.0 | 73 [57–104] | 66 [61–70] | 19,0 | 40,0 |
| 10.000 | PCManFM | 322 [300–366] | 372 [362–393] | 46,5 | 59,7 |
| 10.000 | Thunar | 510 [493–675] | 652 [627–679] | 102,2 | 84,4 |
| 10.000 | Dolphin | 420 [310–883] | 597 [592–672] | 98,5 | 125,0 |

PSS hampir tidak berubah antarputaran: kurang dari 0,5 MiB di setiap baris. Dengan 10.000 berkas, Faro menampilkan folder 4,4 kali lebih cepat daripada PCManFM, yang berada di urutan berikutnya, dengan 18% CPU-nya dan 41% memorinya. PCManFM dan Thunar menjalankan pembaca `glycin` meskipun folder hanya berisi teks: begitulah cara mereka memuat ikon SVG-nya.

**Saat diam**, selama 1,5 detik setelah membuka, Faro memakai 1 ms CPU pada 10 dari 12 putaran. PCManFM dan Thunar memakai 0 ms di semua putaran, dan Dolphin 1 ms pada dua putaran. Faro terbangun secara berkala meskipun tidak ada pekerjaan.

## Miniatur foto

Lima putaran per pengelola berkas dengan `tests/bench_imagenes.py`, dengan urutan berselang-seling, ditambah satu putaran pemanasan yang tidak dihitung. Folder berisi 48 JPEG berukuran 4000 × 3000 (total 92 MiB), diberi derau agar bobotnya seperti foto, dan tanpa miniatur EXIF. **Selesai** adalah perubahan terakhir pada jendela sebelum dua detik tanpa perubahan, dengan miniatur sudah terlihat. Perubahan sebesar 600 piksel atau kurang, seperti kursor yang berkedip, tidak dihitung.

![Miniatur dari 48 foto](../infografias/miniaturas.gif)

| Pengelola berkas | Terlihat | Selesai (ms) | CPU (ms) | CPU per miniatur | PSS grup (MiB) | Proses |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Faro 1.0 | 24 | 507 [506–548] | 675 [639–690] | 28 ms | 26,5 [25,5–28,9] | 1 |
| PCManFM | 48 | 5946 [5786–6120] | 5986 [5875–6241] | 125 ms | 39,8 [39,1–40,3] | 7 |
| Thunar | 48 | 1195 [1141–1761] | 1232 [1176–1742] | 26 ms | 74,3 [71,9–75,0] | 12 |
| Dolphin | 48 | 1131 [1111–1402] | 1403 [1267–1488] | 29 ms | 118,7 [113,2–122,8] | 8 |

Dengan ukuran ikon bawaan pabriknya, yang lain menampilkan miniatur dua kali lebih banyak daripada Faro; pada Thunar, baris terakhir terpotong oleh tepi jendela. Karena itu yang dibandingkan adalah CPU per miniatur. Thunar memakai 2 ms lebih sedikit daripada Faro, dan Dolphin 1 ms lebih banyak. PCManFM, yang mendekode setiap foto secara utuh dengan `glycin`, memakai 4,4 kali lebih banyak. Faro menempati memori grup terkecil, dalam satu proses saja, tetapi dengan setengah jumlah miniatur yang terlihat: perbandingan itu tidak dilakukan pada jumlah yang sama. Hanya proses utama Thunar (25,2 MiB) yang memakai memori sedikit di bawah Faro (26,5 MiB). Proses-prosesnya:

- PCManFM: `pcmanfm` dan pembaca `glycin` di dalam `bwrap`.
- Thunar: `thunar`, `tumblerd`, `xfconfd`, dan pembaca `glycin` di dalam `bwrap`.
- Dolphin: `dolphin` dan tujuh `kioworker`.

Dengan metode sebelumnya, versi Faro sebelum perubahan ini (`8ee60c5`) memakai 90 ms per miniatur, karena menyerahkan foto utuh kepada glycin.

**Kunjungan kedua.** Saat dibuka kembali dengan profil yang sama, Dolphin dan Thunar membaca miniatur dari tembolok mereka di disk: 351 dan 373 ms CPU. PCManFM kembali memakai 6045 ms. Faro tidak menyimpan miniatur di disk dan memakai 708 ms.

![Faro dalam angka](../infografias/resumen.gif)

## Penyalinan, penggunaan sehari-hari, dan rustyfiles · 2 Januari 2027

Diukur dengan Faro 1.1.0 ditambah penyalinan dengan `fsync` berkelompok, yang diterbitkan oleh 1.1.1 (SHA-256 `8dbfe752637f81632e7705e5a3da70a3eb0195b69164ba35a8bfb39bc9eca0ba`), di komputer CachyOS yang sama. Penyalinan, tong sampah, penggunaan sehari-hari, dan perbandingan dengan rustyfiles memakai ext4 di SSD NVMe; folder berisi 1.000 dan 100.000 berkas berada di tmpfs, seperti pada pengujian pertama. Komputer tersebut memiliki beban yang tinggi dan berubah-ubah, sehingga waktu penyalinan sangat tersebar: perhatikan rentangnya. Angka yang ditampilkan adalah median dari tiga putaran, kecuali disebutkan lain; dalam kurung siku, nilai minimum dan maksimum. Setiap tabel adalah rangkaian pengukuran yang berbeda, dengan beban yang lain: jangan membandingkan waktu dari satu tabel dengan waktu dari tabel lain.

### Penyalinan dan tong sampah

Sebelum menerbitkan salinan, Faro memastikan setiap berkas tersimpan di disk dengan `fsync`. Hingga 1.1.0 ia melakukannya satu per satu; kini ia memulai penulisan dan memastikannya tersimpan dalam kelompok berisi 32. `cp` tidak memastikan apa pun, jadi yang sebanding adalah `cp` diikuti `sync`.

| Kasus, dengan mesin penyalin tanpa jendela | Faro | `cp` | `cp` + `sync` |
| --- | ---: | ---: | ---: |
| 10.000 berkas berukuran 4 KiB dalam satu folder | 1,6 s [1,6–1,8] | 0,15 s [0,14–0,22] | 0,21 s [0,18–0,24] |
| 150 berkas berukuran 22 MiB | 70,9 s [69,3–72,6] | 25,8 s [19,7–26,5] | 64,2 s [60,9–64,9] |
| Satu berkas berukuran 4 GiB | 68,3 s [67,6–76,5] | 70,2 s [52,2–88,0] | 85,1 s [71,6–101,3] |
| 20 folder berisi 1.000 berkas ke tong sampah | 0,05 s [0,03–0,06] | — | 0,06 s [0,05–0,07] dengan `gio trash` |

Pada berkas 4 GiB dan pada tong sampah, rentangnya tumpang tindih: tidak ada perbedaan yang terbukti. Peningkatan ini berlaku saat menyalin **folder**. Jika Anda memilih banyak berkas lepas, masing-masing diterbitkan secara terpisah dan menunggu `fsync`-nya sendiri.

### Faro dan rustyfiles 1.3.5 untuk Linux

[rustyfiles](https://github.com/gelenmedya/rustyfiles) menerbitkan angkanya di Windows 11, yang memakai mesin penyalin lain. Di sini yang diukur adalah AppImage Linux x86-64 miliknya (SHA-256 `fd18258de50565f97e1404b0da839b9158c31ed64d4e78282a43f6ff250cd618`), diisolasi dan tanpa jaringan. Layarnya virtual dan tidak memiliki GPU: rustyfiles menggambar dengan llvmpipe, yang membebaninya dengan waktu dan memori. **Angka pembukaan tidak berlaku untuk desktop dengan GPU.**

| Pengujian | Faro | rustyfiles |
| --- | ---: | ---: |
| Membuka 1.000 berkas | 83 ms · 13,7 MiB | 294 ms · 155,8 MiB |
| Membuka 10.000 berkas | 86 ms · 16,3 MiB | 305 ms · 158,1 MiB |
| Membuka 100.000 berkas | 315 ms · 42,4 MiB | 396 ms · 170,2 MiB |
| Menyalin 10.000 berkas berukuran 4 KiB | 1,9 s [1,5–22,5] | 35,7 s [25,6–56,9] |
| Menyalin 150 berkas berukuran 22 MiB | 40,1 s [38,9–57,0] | 91,6 s [74,8–94,6] |

Waktu pembukaan dihitung dari menjalankan program sampai perubahan terakhir pada jendela. Penyalinan dihitung dari **Ctrl + V** sampai semua berkas ada dengan nama akhirnya. Menurut kodenya (`crates/rf-linux/src/ops.rs`), di Linux rustyfiles melakukan satu `fsync` per berkas, satu per satu.

### Membuka folder berisi 1.000 dan 100.000 berkas

Metode yang sama dengan [pengujian pertama](#membuka-folder), dengan enam putaran.

| Pengelola berkas | 1.000: terlihat (ms) | 1.000: PSS (MiB) | 100.000: terlihat (ms) | 100.000: PSS (MiB) |
| --- | ---: | ---: | ---: | ---: |
| Faro | 59 [57–312] | 16,8 | 156 [126–247] | 45,5 |
| PCManFM | 140 [125–154] | 39,9 | 2428 [2279–2494] | 120,5 |
| Thunar | 226 [198–253] | 73,5 | 4397 [3883–4897] | 380,9 |
| Dolphin | 304 [259–15936] | 79,5 | 1293 [988–4654] | 177,2 |

### Penggunaan Faro sehari-hari

Hanya Faro, jadi ini tidak menunjukkan apakah yang lain melakukannya lebih baik. Lima putaran. Waktunya dihitung dari penekanan tombol sampai perubahan di layar.

| Pengujian | Hasil |
| --- | ---: |
| **PgDn** pada 10.000 berkas, sampai perubahan pertama | 17 ms [16–23] |
| Tab baru atas 10.000 berkas | 35 ms [29–41] |
| Memori dengan 1 dan dengan 6 tab berisi 10.000 berkas | 18,4 dan 33,0 MiB |
| Pratinjau JPEG 12 megapiksel dengan **Spasi** | 78 ms [76–105] |
| Mencari di subfolder di antara 100.000 berkas, sejak **Ctrl + Shift + F**, termasuk penelusurannya | 164 ms [150–172] |
| 5 s dengan 1.000 penggantian nama per detik: CPU Faro | 640 ms [580–690] |
| Melihat berkas baru satu detik kemudian | 150 ms [138–205] |

**Pencarian di subfolder berhenti pada 100.000 entri** dan memberi tahu bahwa hasilnya sebagian. Durasi setiap bingkai tidak diukur.

### Windows

Tidak ada angka Faro di Windows karena Faro tidak berjalan di Windows: ia ditulis untuk Linux x86-64 dan memanggil kernelnya secara langsung. Di bawah WSL2, yang terukur adalah Linux di dalam mesin virtual, yang tidak sebanding dengan pengelola berkas Windows.

## Batasan

- Foto sintetis tanpa miniatur EXIF. Dengan foto dari kamera, pengelola berkas lain bisa memakai miniatur yang tertanam.
- Tembolok sistem dalam keadaan hangat; pengujian pembukaan dibandingkan dengan penjelajah berkas lain dan pengujian gambar mini memakai berkas di tmpfs. Pembacaan disk dalam keadaan dingin tidak diukur.
- Xvfb tanpa GPU maupun kompositor. Pada desktop Wayland, KWin atau kompositor lain ikut berperan.
- Selama rangkaian pengujian, ada proses lain yang aktif di komputer tersebut, yang memiliki 20 utas. Putaran-putaran berselang-seling urutan pengelola berkasnya; waktu absolut dapat berbeda dari satu rangkaian ke rangkaian lain, dan angkanya hanya dapat dibandingkan dalam rangkaian yang sama.
- PCManFM-Qt tidak diukur: pustaka `libfm-qt` miliknya tidak dapat diunduh tanpa memperbarui seluruh sistem.
- Faro 1.0 mendekode di prosesnya sendiri JPEG sekuensial hingga empat pindaian, dalam RGB atau abu-abu. JPEG progresif, CMYK, dan yang tidak lengkap tetap memakai glycin, secara terisolasi.

## Cara mengulanginya

Diperlukan Python 3, Pillow, Tesseract dengan bahasa Spanyol, Xvfb, xauth, xdotool, dbus-run-session, `gdbus`, pengelola layanan pengguna systemd, dan pengelola berkas yang diuji.

```sh
make
apps="--app Dolphin=/usr/bin/dolphin --app PCManFM=/usr/bin/pcmanfm --app Thunar=/usr/bin/thunar"
python3 -B tests/bench_dolphin.py build/faro $apps --rondas 6
python3 -B tests/bench_imagenes.py build/faro $apps --rondas 5
python3 -B tests/bench_dolphin.py build/faro $apps --tamanos 1000,100000 --rondas 6
python3 -B tests/bench_copia.py build/fs.o
python3 -B tests/bench_uso.py build/faro --rondas 5
# squashfs-root adalah hasil dari «rustyfiles-linux-x86_64.AppImage --appimage-extract»
python3 -B tests/bench_rustyfiles.py build/faro squashfs-root
```

`bench_copia.py` dan `bench_rustyfiles.py` menulis di `~/.cache` dan memerlukan sekitar 10 GiB ruang kosong. Yang terakhir juga memerlukan `bubblewrap`.

Tersedia juga profil untuk PCManFM-Qt (`--app PCManFM-Qt=/usr/bin/pcmanfm-qt`), yang belum diuji. Tangkapan layar disimpan di `faro-bench-listado` dan `faro-bench-imagenes`, di dalam direktori sementara sistem, atau di tempat yang ditentukan oleh `--capturas`. Tangkapan tersebut memperlihatkan disk komputer di bilah samping: periksa sebelum membagikannya.

Infografik dihasilkan dari `tools/infografias/datos.json` dengan `make infografias`, yang memerlukan `rsvg-convert` dan `ffmpeg`. Angka-angkanya disalin dari median rangkaian pengujian dan kesimpulannya ditulis berdasarkan angka tersebut. `generar.py` menggambar SVG dan `animar.py` menganimasikannya: membuat batang tumbuh, menghitung naik angka-angka, dan membiarkan bingkai terakhir sama dengan SVG-nya.
