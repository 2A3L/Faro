[English](comparativa.en.md) · [中文](comparativa.zh-CN.md) · [हिन्दी](comparativa.hi.md) · [Español](comparativa.md) · [العربية](comparativa.ar.md) · [Français](comparativa.fr.md) · [বাংলা](comparativa.bn.md) · [Português](comparativa.pt-BR.md) · [Русский](comparativa.ru.md) · **Bahasa Indonesia**

# Faro 1.1.1 dibandingkan PCManFM, Thunar, Dolphin, dan rustyfiles · 2 Januari 2027

Kelima pengelola berkas, di komputer yang sama, pada hari yang sama, dan dengan metode yang sama (setiap pengujian menyebutkan rangkaiannya): profil baru dan server X virtual (Xvfb) berukuran 1440 × 960, tanpa kompositor maupun GPU, dengan jendela berukuran 1170 × 744. Angka yang ditampilkan adalah median; di dalam kurung siku, nilai minimum dan maksimum dari semua putaran.

![Membuka folder berisi 10.000 berkas](../infografias/apertura.gif)

- Komputer: CachyOS x86-64, 20 utas, kernel 6.18 LTS, SDL 3.4.20, Cairo 1.18.6, GdkPixbuf 2.44.8 dengan glycin 2.2.6, FFmpeg 9.0.2, dan bubblewrap 0.13.1. Disk: sebuah SSD NVMe dengan ext4 dan tmpfs.
- Faro 1.1.1 · SHA-256 `b0e1b8702aff18ca63ca9046d75778b4537c5d594480e5a55e4cf70e6d0e2f7a` · 5.348.496 bita. Ini adalah hasil kompilasi lokal dari `make`, dengan simbol debug; yang diterbitkan dikompilasi dari kode sumber yang sama dan tanpa simbol (`strip`): sekitar 4,3 MB.
- PCManFM 1.4.0 (GTK 3, LXDE) · `0626f3bbde791c0e4b331416108c8f5b1d79fc08bd8352ffe5713e0ee71e2fff`.
- Thunar 4.20.10 (GTK 3, Xfce) dengan tumbler 4.20.2 · `e8bd3f33d23d08dc8b5898dfaccec48ae1d3989d42fd139af9ab3383b6b0a231`.
- Dolphin 26.08.3 dengan kio-extras 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`.
- [rustyfiles](https://github.com/gelenmedya/rustyfiles) 1.3.5 untuk Linux x86-64 · AppImage `fd18258de50565f97e1404b0da839b9158c31ed64d4e78282a43f6ff250cd618` · berkas eksekusi di dalamnya `a5cfbad26b84cf33f56e0c11a903888db4f16d08ac8c184e2a3d8e521849a7ed`.

## Di mana Faro tidak unggul

- **Menyalin dari jendela.** Pada median tiga putaran, dengan rentang yang sangat tumpang tindih, Faro adalah yang paling lambat dari kelimanya dengan 150 berkas berukuran 22 MiB sampai tersimpan di disk (40,7 s), dan dengan 10.000 berkas kecil ia hanya mengalahkan rustyfiles. Faro memastikan setiap berkas tersimpan dengan `fsync`; PCManFM, Thunar, dan Dolphin tidak.
- **CPU per miniatur.** Thunar (23 ms) dan Dolphin (25 ms) memakai lebih sedikit daripada Faro (27 ms).
- **Kunjungan kedua ke foto.** Faro tidak menyimpan miniatur di disk: 640 ms CPU, dibandingkan 222 pada Dolphin, 264 pada Thunar, dan 341 pada rustyfiles.
- **Mencari di subfolder.** Pengujian ini tidak membedakan Faro dari rustyfiles (230 dan 232 ms, dengan rentang yang tumpang tindih): sekitar 207 ms adalah waktu tunggu dan penekanan tombol, dan Faro sudah menelusuri pohon folder selama waktu tunggu itu. Pada rangkaian lain di hari yang sama rustyfiles lebih unggul (231 dibandingkan 249 ms). Selain itu, Faro menghentikan pencarian pada 100.000 entri.
- **Folder yang berubah.** rustyfiles dan Dolphin memakai lebih sedikit CPU selama penggantian nama, meskipun Dolphin belum menampilkan nama-nama barunya. PCManFM dan Thunar lebih cepat menampilkan berkas baru.
- **PgDn.** Dolphin merespons lebih cepat daripada Faro (median 5,9 dibandingkan 8,5 ms, dengan rentang yang tumpang tindih).

## Cara pengukuran

- **Grup sendiri.** Setiap pengelola berkas berjalan di grup kontrolnya sendiri (`systemd-run --user --scope`) dengan bus D-Bus privat di dalamnya. CPU dan memori mencakup proses yang memisahkan diri dari pohon prosesnya, seperti `kioworker` milik Dolphin, serta layanan yang diaktifkannya: `tumblerd` dan `xfconfd` pada Thunar, dan pembaca `glycin` pada PCManFM dan Thunar.
- **rustyfiles** adalah biner unduhan: ia hanya dijalankan di dalam `bubblewrap`, tanpa jaringan dan tanpa bus D-Bus dalam jangkauannya. Di dalamnya ia melihat `/usr` dan `/etc` dalam mode hanya-baca, AppImage-nya yang sudah diekstrak, folder sementara pengujian, dan soket Xvfb. Angka memorinya mencakup kedua proses `bubblewrap`. Tanpa GPU ia menggambar dengan llvmpipe, yang membebaninya dengan waktu, CPU, dan memori: **angka-angkanya tidak berlaku untuk desktop dengan GPU**.
- **Layanan sesi.** Sebelum penghitung waktu dimulai, bus menjalankan apa yang sudah aktif di sebuah desktop: portal-portal dan bus aksesibilitas. Proses mulai dan memorinya tidak dihitung; CPU yang mereka pakai sesudahnya untuk melayani pengelola berkas tetap dihitung.
- **Memori.** PSS: memori milik sendiri ditambah bagian yang menjadi tanggungannya dari memori bersama. Nilainya adalah jumlah dari proses-proses yang hidup di dalam grup.
- **Profil.** Tampilan ikon dan miniatur berkas lokal tanpa batas ukuran; ukuran ikon adalah bawaan pabrik. Untuk penggunaan sehari-hari, layar sambutan Plasma dinonaktifkan di profil Dolphin karena terbuka di atas pencarian; pada pengujian lain ia tidak muncul. Konfigurasinya ada di `tests/bench_apps.py`.

## Membuka folder

Enam putaran per sel dengan `tests/bench_dolphin.py`, dengan urutan berselang-seling. Isinya folder berkas teks kosong di tmpfs. **Terlihat** adalah waktu sampai dua nama pertama dan jumlah total berkas terlihat; **CPU** adalah CPU yang terpakai sampai bingkai tersebut. RSS adalah milik proses jendela.

| Berkas | Pengelola berkas | Terlihat (ms) | CPU saat membuka (ms) | PSS grup (MiB) | RSS jendela (MiB) |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Faro | 49 [46–54] | 43 [39–46] | 18,4 | 37,3 |
| 100 | PCManFM | 107 [93–282] | 144 [122–161] | 41,0 | 51,5 |
| 100 | Thunar | 192 [170–295] | 221 [190–243] | 74,2 | 52,6 |
| 100 | Dolphin | 251 [214–612] | 222 [189–248] | 97,7 | 115,3 |
| 100 | rustyfiles | 326 [309–1363] | 436 [400–541] | 194,0 | 242,8 |
| 1.000 | Faro | 52 [49–161] | 47 [44–62] | 18,2 | 37,6 |
| 1.000 | PCManFM | 113 [99–1077] | 158 [142–179] | 41,7 | 52,5 |
| 1.000 | Thunar | 208 [175–380] | 260 [223–295] | 76,2 | 55,7 |
| 1.000 | Dolphin | 253 [226–712] | 252 [230–262] | 98,6 | 116,3 |
| 1.000 | rustyfiles | 363 [308–5048] | 457 [404–473] | 191,4 | 241,2 |
| 10.000 | Faro | 59 [48–410] | 60 [53–74] | 20,8 | 40,3 |
| 10.000 | PCManFM | 291 [284–329] | 343 [334–372] | 48,1 | 59,5 |
| 10.000 | Thunar | 488 [468–1107] | 609 [579–630] | 105,4 | 84,3 |
| 10.000 | Dolphin | 299 [287–3375] | 562 [554–594] | 108,2 | 125,3 |
| 10.000 | rustyfiles | 318 [305–1392] | 430 [414–516] | 195,1 | 245,1 |
| 100.000 | Faro | 134 [125–248] | 155 [142–169] | 47,0 | 66,2 |
| 100.000 | PCManFM | 2197 [2116–2470] | 2226 [2170–2355] | 121,6 | 132,7 |
| 100.000 | Thunar | 3777 [3640–4486] | 4196 [4150–4322] | 384,6 | 363,4 |
| 100.000 | Dolphin | 928 [881–3928] | 3756 [3691–3818] | 197,1 | 214,6 |
| 100.000 | rustyfiles | 331 [309–1114] | 542 [502–704] | 214,5 | 264,7 |

Nilai maksimum **Terlihat** yang menyendiri berasal dari putaran tertentu yang sangat lambat; median mengesampingkannya. Dengan 10.000 berkas, Faro menampilkan folder 4,9 kali lebih cepat daripada PCManFM, yang berada di urutan berikutnya, dengan 17% CPU-nya dan 43% memorinya.

**Saat diam**, selama 1,5 s setelah membuka, Faro memakai paling banyak 1 ms CPU. PCManFM dan Dolphin, 0 atau 1 ms; Thunar, 0 ms kecuali satu putaran 33 ms; rustyfiles, 1 hingga 4 ms di semua putaran.

## Miniatur foto

Lima putaran per pengelola berkas dengan `tests/bench_imagenes.py`, dengan urutan berselang-seling, ditambah satu putaran pemanasan yang tidak dihitung. Folder berisi 48 JPEG berukuran 4000 × 3000 (92 MiB), diberi derau agar bobotnya seperti foto, dan tanpa miniatur EXIF. **Selesai** adalah perubahan terakhir pada jendela sebelum dua detik tanpa perubahan. CPU adalah milik seluruh sesi sampai saat itu, termasuk proses mulai.

![Miniatur dari 48 foto](../infografias/miniaturas.gif)

| Pengelola berkas | Terlihat | Selesai (ms) | CPU (ms) | CPU per miniatur | PSS grup (MiB) | Proses | CPU pada kunjungan kedua (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Faro | 24 | 507 [506–507] | 654 [615–817] | 27 ms | 29,1 [26,8–33,1] | 1 | 640 |
| PCManFM | 48 | 5818 [5367–5957] | 5979 [5473–6132] | 125 ms | 42,8 [41,3–43,1] | 7 | 5547 |
| Thunar | 48 | 1024 [1007–1074] | 1092 [1060–1176] | 23 ms | 78,9 [78,5–79,0] | 12 | 264 |
| Dolphin | 48 | 611 [606–664] | 1190 [1132–1416] | 25 ms | 132,3 [131,7–132,7] | 8 | 222 |
| rustyfiles | 16 | 572 [552–586] | 1417 [1363–1481] | 89 ms | 184,2 [183,6–198,6] | 4 | 341 |

Masing-masing menampilkan jumlah miniatur yang berbeda dengan ikon bawaan pabriknya, sehingga **baik waktu maupun memori bukan untuk pekerjaan yang sama**; karena itu yang dibandingkan adalah CPU per miniatur. Pada rustyfiles angka itu juga menanggung proses mulainya tanpa GPU yang dibagi ke hanya 16 foto. Kunjungan kedua membuka kembali profil yang sama dan hanya satu putaran.

## Menyalin dari jendela

Tiga putaran dengan `tests/bench_copia_ventana.py`, dengan urutan berselang-seling. Di ext4, di atas NVMe, dengan sumbernya ada di tembolok sistem. Di setiap pengelola berkas, sebuah folder disalin dengan **Ctrl + A**, **Ctrl + C**, **Ctrl + L** ke tujuan, dan **Ctrl + V**. **Terlihat** adalah sampai semua berkas ada dengan nama dan ukuran akhirnya. **Di disk** adalah sampai, selain itu, sebuah `sync` kembali. Faro melakukan `fsync` pada setiap berkas sebelum menerbitkannya; PCManFM, Thunar, dan Dolphin tidak, sehingga angka terlihat mereka meninggalkan data hanya di memori: **bandingkan kolom «Di disk»**. rustyfiles melakukan satu `fsync` per berkas menurut kodenya (`crates/rf-linux/src/ops.rs`).

| Pengelola berkas | 10.000 × 4 KiB: terlihat (s) | 10.000 × 4 KiB: di disk (s) | 150 × 22 MiB: terlihat (s) | 150 × 22 MiB: di disk (s) |
| --- | ---: | ---: | ---: | ---: |
| Faro | 3,8 [1,4–23,5] | 3,9 [1,4–23,5] | 36,2 [30,8–42,2] | 40,7 [31,4–70,0] |
| PCManFM | 0,3 [0,3–0,4] | 0,3 [0,3–0,4] | 0,7 [0,7–17,5] | 21,1 [16,9–38,9] |
| Thunar | 1,0 [1,0–1,3] | 1,1 [1,0–2,7] | 7,0 [2,0–9,8] | 30,7 [25,0–36,9] |
| Dolphin | 1,4 [1,4–1,7] | 1,4 [1,4–1,8] | 16,0 [15,3–18,7] | 32,7 [32,0–42,7] |
| rustyfiles | 6,7 [6,6–26,5] | 6,8 [6,6–26,5] | 36,2 [17,2–43,5] | 39,0 [17,2–51,2] |

Ini median dari hanya tiga putaran dan rentangnya sangat lebar. Dengan berkas besar, rentang Faro di disk tumpang tindih dengan rentang keempat lainnya, termasuk PCManFM; dengan berkas kecil, dengan rentang Thunar, Dolphin, dan rustyfiles. Itu tidak cukup untuk menetapkan urutan. Komputer memiliki beban 2,6 hingga 7,7. Nama dan ukuran semua berkas diperiksa, serta isi tiga berkas per penyalinan.

### Mesin penyalin dibandingkan `cp`

Rangkaian sebelumnya, tanpa jendela, dengan `tests/bench_copia.py` dan Faro 1.1.0 ditambah penyalinan dengan `fsync` berkelompok yang diterbitkan oleh 1.1.1 (SHA-256 `8dbfe752637f81632e7705e5a3da70a3eb0195b69164ba35a8bfb39bc9eca0ba`). Median dari tiga putaran. Jangan membandingkan waktunya dengan waktu di tabel sebelumnya.

Sebelum menerbitkan salinan, Faro memastikan setiap berkas tersimpan di disk dengan `fsync`. Hingga 1.1.0 ia melakukannya satu per satu; kini ia memulai penulisan dan memastikannya tersimpan dalam kelompok berisi 32. `cp` tidak memastikan apa pun, jadi yang sebanding adalah `cp` diikuti `sync`.

| Kasus, dengan mesin penyalin tanpa jendela | Faro | `cp` | `cp` + `sync` |
| --- | ---: | ---: | ---: |
| 10.000 berkas berukuran 4 KiB dalam satu folder | 1,6 s [1,6–1,8] | 0,15 s [0,14–0,22] | 0,21 s [0,18–0,24] |
| 150 berkas berukuran 22 MiB | 70,9 s [69,3–72,6] | 25,8 s [19,7–26,5] | 64,2 s [60,9–64,9] |
| Satu berkas berukuran 4 GiB | 68,3 s [67,6–76,5] | 70,2 s [52,2–88,0] | 85,1 s [71,6–101,3] |
| 20 folder berisi 1.000 berkas ke tong sampah | 0,05 s [0,03–0,06] | — | 0,06 s [0,05–0,07] dengan `gio trash` |

Pada berkas 4 GiB dan pada tong sampah, rentangnya tumpang tindih: tidak ada perbedaan yang terbukti. Peningkatan ini berlaku saat menyalin **folder**. Jika Anda memilih banyak berkas lepas, masing-masing diterbitkan secara terpisah dan menunggu `fsync`-nya sendiri.

## Penggunaan sehari-hari

Lima putaran dengan `tests/bench_uso.py`, di ext4, dalam tiga rangkaian pada hari yang sama: pengguliran, tab, dan pratinjau dalam satu rangkaian; pencarian dalam rangkaian lain, dan folder yang berubah dalam rangkaian lain lagi. Setiap waktu dihitung dari tombol, yang dikirim tanpa jeda yang secara bawaan ditambahkan xdotool, sampai perubahan di layar. Pada pencarian, semuanya menunggu 0,2 s antara pintasan dan teks, dan waktu tunggu itu sudah termasuk. Pada pencarian dan pada berkas baru, sampai bingkai pertama saat OCR membaca namanya. Durasi setiap bingkai tidak diukur.

| Pengujian | Faro | PCManFM | Thunar | Dolphin | rustyfiles |
| --- | ---: | ---: | ---: | ---: | ---: |
| **PgDn** pada 10.000 berkas (ms) | 8,5 [4,7–12,1] | 14,3 [4,2–28,5] | 13,9 [8,2–56,5] | 5,9 [4,2–9,9] | 21,0 [7,6–28,4] |
| Tab baru atas 10.000 berkas (ms) | 27 [22–38] | 184 [173–242] | 321 [307–407] | 130 [117–177] | 132 [96–150] ¹ |
| Memori dengan 1 tab (MiB) | 22,1 [20,9–22,3] | 49,7 [49,5–49,8] | 106,0 [106,0–106,5] | 113,6 [112,1–113,9] | 174,9 [158,5–196,3] |
| Memori dengan 6 tab (MiB) | 36,7 [35,6–36,9] | 67,9 [67,7–68,0] | 119,8 [119,3–119,8] | 131,4 [130,1–131,9] | 175,4 [158,8–197,0] ¹ |
| Pratinjau JPEG 12 MP dengan **Spasi** (ms) | 78 [78–85] | tidak ada ² | tidak ada ² | tidak ada ² | 280 [276–285] |
| Mencari di subfolder di antara 100.000 berkas (ms) | 230 [218–235] ³ | 803 [753–1030] ⁴ | 483 [463–516] | 1745 [1486–42649] ⁶ | 232 [230–240] |
| 5 s dengan 1.000 penggantian nama per detik: CPU (ms) | 602 [589–696] | 4887 [4870–4917] ⁵ | 1910 [1513–2234] | 518 [444–617] ⁵ | 273 [202–310] |
| Melihat berkas baru satu detik kemudian (ms) | 170 [162–224] | 25 [23–40] | 37 [35–46] | 746 [738–769] | 166 [162–170] |

1. rustyfiles membuka **Beranda** di tab baru, bukan folder saat ini: baik waktunya maupun memorinya dengan enam tab tidak dapat dibandingkan.
2. Di PCManFM dan Thunar, **Spasi** membuka berkas dengan aplikasi bawaan; di Dolphin ia mengaktifkan mode pemilihan.
3. **Faro menghentikan pencarian pada 100.000 entri** dan memberi tahu bahwa hasilnya sebagian. Pohon foldernya berisi 100.000 berkas dalam 100 folder, dan berkas yang dicari muncul sebelum batas itu. Yang lain tidak memberi tahu adanya batas apa pun.
4. PCManFM tidak memiliki bilah pencarian: alamat `search://` milik libfm diketik di bilah jalur, dan waktunya termasuk mengetiknya.
5. Satu detik setelah penggantian nama, PCManFM dan Dolphin masih menampilkan nama-nama sebelumnya. Pada satu putaran Thunar hanya sempat dilakukan 4.326 penggantian nama.
6. Dolphin membutuhkan lebih dari 40 s pada satu putaran di masing-masing dari dua rangkaian pencarian. Pada rangkaian yang lain, yang mediannya tidak ada di tabel, Faro membutuhkan 6,6 s dan PCManFM 7,1 s pada satu putaran. Tabel memakai rangkaian yang dikhususkan untuk pencarian saja. Beban saat putaran-putaran lambat itu selesai adalah 8,8 dan 11,2.

## Pustaka dan ukuran di disk

Pustaka bersama yang dimuat di proses jendela dengan ke-48 foto terbuka; pustaka milik proses pembantunya tidak dihitung. Pada ketiga pengelola berkas dari sistem, ukuran terpasang adalah yang dinyatakan `pacman` untuk paket yang disebutkan, dikonversi ke MB dan **tanpa dependensinya** (GTK, Qt, KDE), sehingga tidak mengukur biaya memasang masing-masing dari nol.

| Pengelola berkas | Pustaka | Berkas eksekusi | Terpasang |
| --- | ---: | ---: | --- |
| Faro | 55 | 4,3 MB | 4,3 MB: berkas eksekusi dengan `strip` |
| PCManFM | 84 | 0,27 MB | 6,3 MB: `pcmanfm`, `libfm`, dan `libfm-gtk3` |
| Thunar | 91 | 1,0 MB | 11,1 MB: `thunar` dan `tumbler` |
| Dolphin | 273 | 1,5 MB | 25,4 MB: `dolphin` dan `kio-extras` |
| rustyfiles | 64 | 103,9 MB | 37,5 MB AppImage-nya (37.497.336 bita); 104 MB setelah diekstrak |

![Faro dalam angka](../infografias/resumen.gif)

## Windows

Tidak ada angka Faro di Windows karena Faro tidak berjalan di Windows: ia ditulis untuk Linux x86-64 dan memanggil kernelnya secara langsung. Di bawah WSL2, yang terukur adalah Linux di dalam mesin virtual, yang tidak sebanding dengan pengelola berkas Windows. rustyfiles menerbitkan angkanya di Windows 11, yang memakai mesin penyalin lain; di sini yang diukur hanya versi Linux-nya.

## Batasan

- Foto sintetis tanpa miniatur EXIF. Dengan foto dari kamera, pengelola berkas lain bisa memakai miniatur yang tertanam.
- Tembolok sistem dalam keadaan hangat. Pembacaan disk dalam keadaan dingin tidak diukur.
- «Di disk» memakai `sync`, yang mengosongkan semua yang tertunda di komputer, bukan hanya salinan itu: ia ikut menanggung penulisan program lain. Pada satu putaran, Faro selesai menyalin pada 42,2 s dan `sync` baru kembali pada 70,0 s.
- Xvfb tanpa GPU maupun kompositor. Pada desktop Wayland, KWin atau kompositor lain ikut berperan.
- Selama rangkaian pengujian, ada proses lain yang aktif di komputer tersebut. Putaran-putaran berselang-seling urutannya; waktu absolut dapat berbeda dari satu rangkaian ke rangkaian lain.
- PCManFM-Qt tidak diukur: pustaka `libfm-qt` miliknya tidak dapat diunduh tanpa memperbarui seluruh sistem.
- Faro mendekode di prosesnya sendiri JPEG sekuensial hingga empat pindaian, dalam RGB atau abu-abu. JPEG progresif, CMYK, dan yang tidak lengkap tetap memakai glycin, secara terisolasi.

## Cara mengulanginya

Diperlukan Python 3, Pillow, Tesseract dengan bahasa Spanyol, Xvfb, xauth, xdotool, dbus-run-session, `gdbus`, `bubblewrap`, pengelola layanan pengguna systemd, dan pengelola berkas yang diuji.

```sh
make
# «--appimage-extract» menjalankan AppImage yang diunduh: lakukan di dalam bubblewrap dan tanpa jaringan.
# rf-in hanya berisi AppImage. Beginilah ia diekstrak untuk pengukuran ini.
mkdir -p rf-out
bwrap --ro-bind /usr /usr --symlink usr/lib /lib --symlink usr/lib /lib64 --symlink usr/bin /bin \
  --ro-bind "$PWD/rf-in" /in --bind "$PWD/rf-out" /out --chdir /out \
  --unshare-all --die-with-parent --proc /proc --dev /dev \
  /in/rustyfiles-linux-x86_64.AppImage --appimage-extract
apps="--app PCManFM=/usr/bin/pcmanfm --app Thunar=/usr/bin/thunar --app Dolphin=/usr/bin/dolphin \
  --app rustyfiles=$PWD/rf-out/squashfs-root/usr/bin/rustyfiles"
python3 -B tests/bench_dolphin.py build/faro $apps --tamanos 100,1000,10000,100000 --rondas 6
python3 -B tests/bench_imagenes.py build/faro $apps --rondas 5
python3 -B tests/bench_copia_ventana.py build/faro $apps --rondas 3
python3 -B tests/bench_uso.py build/faro $apps --rondas 5
python3 -B tests/bench_copia.py build/fs.o
```

`bench_copia_ventana.py`, `bench_uso.py`, dan `bench_copia.py` menulis di `~/.cache` dan memerlukan sekitar 10 GiB ruang kosong.

Tersedia juga profil untuk PCManFM-Qt (`--app PCManFM-Qt=/usr/bin/pcmanfm-qt`), yang belum diuji. Tangkapan layar memperlihatkan disk komputer di bilah samping: periksa sebelum membagikannya.

Infografik dihasilkan dari `tools/infografias/datos.json` dengan `make infografias`, yang memerlukan `rsvg-convert` dan `ffmpeg`. Angka-angkanya disalin dari median rangkaian pengujian dan kesimpulannya ditulis berdasarkan angka tersebut. `generar.py` menggambar SVG dan `animar.py` menganimasikannya: membuat batang tumbuh, menghitung naik angka-angka, dan membiarkan bingkai terakhir sama dengan SVG-nya.
