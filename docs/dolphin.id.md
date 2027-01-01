[English](dolphin.en.md) · [中文](dolphin.zh-CN.md) · [हिन्दी](dolphin.hi.md) · [Español](dolphin.md) · [العربية](dolphin.ar.md) · [Français](dolphin.fr.md) · [বাংলা](dolphin.bn.md) · [Português](dolphin.pt-BR.md) · [Русский](dolphin.ru.md) · **Bahasa Indonesia**

# Faro dan Dolphin di komputer yang sama

## Faro 0.2.2 dan Dolphin 26.08.3

Median tanggal 12 Desember 2026. Dengan 10.000 berkas, Faro 0.2.2 memakai **59,22 MiB memori proporsional lebih sedikit** daripada Dolphin, penurunan sebesar 78,6%. PSS Faro berkisar antara 16,08 dan 16,19 MiB, dan PSS Dolphin antara 75,29 dan 75,42 MiB.

| Berkas | Aplikasi | PSS (MiB) | RSS (MiB) | CPU awal (ms) | CPU saat diam | Terlihat (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.2 | 13,20 | 34,36 | 30 | 0% | 46,02 |
| 100 | Dolphin | 65,47 | 116,88 | 170 | 0% | 224,48 |
| 10.000 | Faro 0.2.2 | 16,14 | 37,36 | 40 | 0% | 44,84 |
| 10.000 | Dolphin | 75,36 | 126,62 | 525 | 0% | 294,17 |

SHA-256 Faro 0.2.2 adalah `b720806d681dc800d9ac067109d27b0379764256486fb068a5485c7712dfa624`. Berkas eksekusi Dolphin yang sama digunakan pada kedua rangkaian.

## Sebelum perubahan · Faro 0.2.1 dan Dolphin 26.08.3

Median tanggal 12 Desember 2026. Dengan 10.000 berkas, selisih antarmedian adalah **58,19 MiB PSS** untuk keunggulan Faro, 78,5% lebih sedikit. Keempat proses Faro menempati antara 15,28 dan 16,03 MiB memori proporsional, dan keempat proses Dolphin antara 73,88 dan 75,44 MiB.

| Berkas | Aplikasi | PSS (MiB) | RSS (MiB) | CPU awal (ms) | CPU saat diam | Terlihat (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.1 | 13,05 | 34,36 | 30 | 0% | 52,12 |
| 100 | Dolphin | 64,11 | 116,27 | 180 | 0% | 241,75 |
| 10.000 | Faro 0.2.1 | 15,97 | 37,20 | 45 | 0% | 49,69 |
| 10.000 | Dolphin | 74,16 | 126,37 | 525 | 0% | 304,08 |

Hash SHA-256 berkas eksekusi yang diukur

- Faro 0.2.1, revisi `d427749` · `df5e72db6f6e49999698ff71ec7b4e7067b830d6d927aa87275d8d3277313f8b`
- Dolphin 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`

## Metode

Kami memakai CachyOS x86-64 dan Dolphin 26.08.3. Setiap rangkaian berisi 16 proses baru, empat per aplikasi dan ukuran folder. Putaran-putaran membalik baik urutan ukuran maupun urutan aplikasi pada setiap ukuran. Selain itu ada empat proses kalibrasi per rangkaian. Profilnya bersifat sementara dan sesi D-Bus diisolasi. Jendela berukuran 1170 × 744 piksel dimulai dalam tampilan ikon di atas Xvfb 1440 × 960, tanpa kompositor. Kedua aplikasi membaca folder yang sama berisi 100 atau 10.000 berkas teks kosong di tmpfs, yang dibuat dalam urutan terbalik. Tembolok sistem dijaga tetap hangat.

- **Terlihat** mengukur dari sebelum proses dijalankan sampai nama ALFA.txt dan BETA.txt serta penghitung total muncul bersamaan. Kalibrasi menemukan atau memeriksa potongan gambar dengan OCR di luar penghitung waktu. Selama putaran, piksel dibandingkan kira-kira setiap 2 ms. Yang diperiksa adalah posisi dan ukuran, PID pemilik jendela, SHA-256 dari `/proc/PID/exe`, pustaka grafis, dan kebertahanan isi.
- **CPU awal** menjumlahkan waktu pengguna dan kernel dari semua utas proses sampai bingkai yang sama tersebut. Nilainya dapat melebihi waktu jam karena adanya pekerjaan paralel. Diukur di `/proc/PID/stat` dengan resolusi 10 ms per penghitung.
- **CPU saat diam** memakai selisih antarpenghitung setelah menunggu 0,8 detik dan selama sekitar 1,5 detik. 100% setara dengan satu inti. Nol berarti tidak teramati kenaikan pada resolusi tersebut.
- **PSS** membagi memori bersama di antara proses-proses. **RSS** menghitungnya utuh untuk setiap proses. Keduanya berasal dari tiga pembacaan `/proc/PID/smaps_rollup` yang berjarak 0,5 detik. Diambil median tiap proses, lalu median antarputaran.

Angka-angka tersebut mencakup proses jendela. Layanan pendukung, GPU, KWin, konfigurasi pribadi, pembacaan disk dalam keadaan dingin, miniatur nyata, dan operasi jaringan berada di luar cakupan. Halaman memori bersama dan beban dari program lain dapat mengubah hasil. Bandingkan kedua aplikasi dalam rangkaian yang sama.

## Cara mengulanginya

Diperlukan Python 3, Pillow, Tesseract dengan bahasa Spanyol, Xvfb, xauth, xdotool, dbus-run-session, pengelola layanan pengguna systemd, dan aplikasi yang diuji.

```sh
python3 -B tests/bench_dolphin.py build/faro --app Dolphin=/usr/bin/dolphin --rondas 4
```

Tanpa `--app`, perbandingan dilakukan dengan Dolphin. Dapat menerima beberapa `--app Nombre=ruta`; tersedia profil sendiri untuk Dolphin, PCManFM-Qt, PCManFM, dan Thunar (`tests/bench_apps.py`). Tangkapan layar kalibrasi disimpan di `faro-bench-listado`, di dalam direktori sementara sistem.

Perangkat pengukuran yang sekarang tidak mengukur dengan cara yang sama seperti rangkaian di atas, sehingga angka-angkanya tidak dapat dibandingkan dengan rangkaian tersebut:

- Setiap proses berjalan di grup kontrolnya sendiri, dengan bus D-Bus privat di dalamnya. CPU adalah milik seluruh grup, termasuk layanan yang diaktifkan aplikasi: `kioworker` milik Dolphin, `tumblerd` dan `xfconfd` milik Thunar, dan lain-lain.
- Sebelum penghitung waktu dimulai, bus tersebut menjalankan apa yang sudah aktif di sebuah desktop: portal-portal (`xdg-desktop-portal`, portal dokumen, dan portal izin) serta bus aksesibilitas. Proses mulai dan memorinya tidak dihitung; CPU yang mereka pakai sesudahnya untuk melayani aplikasi tetap dihitung.
- Selain PSS dan RSS proses jendela, `pss_grupo_MiB` menjumlahkan PSS dari sisa grup. `comm` mencantumkan proses yang diukur dan `servicios_sesion` mencantumkan layanan yang dikurangkan.
- Kedua nama dan jumlah total ditemukan dengan OCR di titik mana pun pada jendela, tanpa posisi tetap untuk tiap aplikasi.
