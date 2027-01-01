[English](rendimiento.en.md) · [中文](rendimiento.zh-CN.md) · [हिन्दी](rendimiento.hi.md) · [Español](rendimiento.md) · [العربية](rendimiento.ar.md) · [Français](rendimiento.fr.md) · [বাংলা](rendimiento.bn.md) · [Português](rendimiento.pt-BR.md) · [Русский](rendimiento.ru.md) · **Bahasa Indonesia**

# Kinerja Faro · 12 Desember 2026

Pengukuran Faro 0.2.1 terhadap variannya sendiri. Angka Faro 1.0 dan perbandingannya dengan pengelola berkas lain ada di [comparativa.id.md](comparativa.id.md).

## Faro 0.2.1 dengan tab dan panel ganda

Dengan 10.000 berkas, Faro 0.2.1 memakai **18,91 MiB memori proporsional (PSS)**. Fitur-fitur baru menambahkan 0,28 MiB dibandingkan versi ringan sebelumnya pada pengujian tersebut. Variasi antarputaran kedua klien SDL3 saling tumpang tindih. Waktunya tidak memungkinkan untuk memastikan bahwa salah satunya lebih cepat daripada yang lain. Kedua varian GTK memakan waktu lebih lama dan menempati memori lebih banyak pada delapan putaran dengan 10.000 berkas.

Median dari 64 eksekusi di Xvfb, delapan per baris. Kami menyelang-nyelingkan urutan keempat klien pada setiap ukuran folder. Mulai dan masuk mencakup penghitung jumlah berkas yang tepat di layar. Waktu dalam milidetik dan memori dalam MiB.

| Berkas | Varian | Mulai | Masuk | Saring | RSS | PSS |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.1 | 58,03 | 8,18 | 4,31 | 34,41 | 15,96 |
| 100 | SDL3 `b6679d8` | 56,45 | 10,58 | 4,30 | 34,25 | 15,86 |
| 100 | GTK 4 dengan Cairo | 207,51 | 34,61 | 14,57 | 177,70 | 130,44 |
| 100 | GTK 4 tanpa GL maupun Vulkan | 138,46 | 35,17 | 21,33 | 59,78 | 35,14 |
| 10.000 | Faro 0.2.1 | 54,27 | 24,30 | 4,40 | 37,35 | 18,91 |
| 10.000 | SDL3 `b6679d8` | 58,98 | 26,40 | 4,36 | 37,03 | 18,63 |
| 10.000 | GTK 4 dengan Cairo | 287,25 | 105,76 | 40,61 | 197,27 | 149,95 |
| 10.000 | GTK 4 tanpa GL maupun Vulkan | 226,19 | 111,69 | 40,20 | 78,79 | 54,34 |

Yang diukur adalah proses utama dalam jendela 1170 × 744 dengan berkas kosong di tmpfs dan tembolok sistem yang hangat. Bandingkan baris dari rangkaian yang sama. Beban komputer dan pembagian halaman memori bersama berubah antarpengujian. SHA-256 Faro 0.2.1 adalah `df5e72db6f6e49999698ff71ec7b4e7067b830d6d927aa87275d8d3277313f8b`.

### Dua folder berisi 10.000 berkas

Dalam lima siklus di proses yang sama, kedua panel yang terlihat memakai median **26,46 MiB PSS** dan 44,59 MiB RSS. Dalam lima selang diam berdurasi dua detik, tidak tercatat satu pun tick CPU. Saat tampilan ditutup, pemantau folder kembali dari enam menjadi empat dan jumlah deskriptor tetap tiga belas. Memori proporsional menjadi stabil di sekitar 26,5 MiB pada tiga siklus terakhir dan tetap di atas 16,15 MiB milik tab kontrol pada awalnya. Saat keluar, proses dibebaskan.

### Pertukaran berkas

Penyalinan melalui papan klip diperiksa dalam kedua arah dengan Dolphin 26.08.3 di KWin virtual. Seret-dan-lepas dalam kedua arah diuji di Sway pada Wayland dan di X11. Pengujian ini memeriksa interoperabilitas. Pengujian ini tidak mengukur kinerja Dolphin maupun sesi KDE pribadi.

---

## Migrasi pertama ke SDL3, revisi `b6679d8`

Pada pengujian dengan 10.000 berkas, klien SDL3 memakai **15,18 MiB memori proporsional** dibandingkan 143,05 MiB pada klien GTK 4 dengan Cairo. Kontrol tambahan berupa GTK dengan GL dan Vulkan dinonaktifkan memakai 52,91 MiB. Selisih tersebut bertahan di keenam putaran terhadap kedua varian.

## Hasil di X11 terisolasi

Median dari enam proses baru per baris. Setiap putaran mengubah urutan ketiga klien. Ada 36 eksekusi yang valid, di samping kalibrasi. Waktu dalam milidetik dan memori dalam MiB.

| Berkas | Varian | Mulai | Masuk | Saring | RSS | PSS |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | SDL3 | 46,72 | 8,50 | 4,33 | 34,20 | 14,16 |
| 100 | GTK 4 dengan Cairo | 150,28 | 27,78 | 11,75 | 177,74 | 126,78 |
| 100 | GTK 4 tanpa GL maupun Vulkan | 107,01 | 29,25 | 10,55 | 59,95 | 34,36 |
| 10.000 | SDL3 | 46,69 | 20,02 | 4,26 | 36,95 | 15,18 |
| 10.000 | GTK 4 dengan Cairo | 220,99 | 82,00 | 40,81 | 197,28 | 143,05 |
| 10.000 | GTK 4 tanpa GL maupun Vulkan | 178,44 | 91,39 | 40,81 | 79,21 | 52,91 |

Dengan 10.000 entri, keenam pengukuran klien ringan menghasilkan antara 43,02 dan 51,50 ms saat mulai, 18,14 dan 25,67 ms saat masuk, serta 3,78 dan 4,83 ms saat menyaring. RSS-nya berkisar antara 36,84 dan 37,11 MiB, dan PSS antara 15,12 dan 18,75 MiB. Memori proporsional membagi halaman bersama di antara proses-proses dan dapat berubah bila ada aplikasi lain yang terbuka.

## Cara mengulangi perbandingan

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

- CachyOS x86-64, SDL 3.4.20, GTK 4.24.1. Xvfb 1440 × 960 pada 24 bit dan jendela 1170 × 744. Setiap proses membuka profil sementara yang bersih. Berkas uji dalam keadaan kosong di sebuah tmpfs dan tembolok sistem dipertahankan.
- Mulai dan masuk berakhir ketika dua nama pertama yang terurut dan jumlah total yang tepat terlihat di layar. Acuannya dikalibrasi dengan OCR di luar penghitung waktu. Penyaringan berakhir ketika terlihat satu hasil saja beserta penghitungnya. Skrip juga melaporkan kapan nama pertama muncul.
- Setiap data memori memakai tiga sampel proses utama yang diambil dalam keadaan diam. Layanan pendukung, desktop secara keseluruhan, pustaka gambar nyata, dan penyimpanan dalam keadaan dingin berada di luar perbandingan ini.
- Pengujian fungsional 10.000 berkas juga memeriksa label pertama yang terlihat sebelum fokus dipindahkan, saat menekan Home, dan saat kembali dari folder lain. Sebuah folder kontrol dengan satu berkas menjadi acuannya.

## Wayland

Di kompositor wlroots terisolasi di atas Xvfb dengan Pixman, klien Wayland natif membuka folder, mengubah ukuran, bernavigasi dengan papan ketik, dan menutup dengan tombol jendela pada 100% dan 150%. Setelah bernavigasi di folder berisi satu berkas, teramati PSS masing-masing 14,25 dan 21,39 MiB. Peta memori proses tidak memuat GTK, Qt, libdecor, GL, LLVM, maupun Vulkan. Pemeriksaan ini tidak mengukur waktu di KWin maupun konsumsi sebuah galeri gambar.

## Berkas eksekusi yang diperiksa

| Klien | SHA-256 berkas eksekusi |
| --- | --- |
| SDL3 hasil migrasi, revisi `b6679d8` | `102a9e68683f95de823699b6d6f9c0dc5ba516ff5ec34654fd58afd89e4cda67` |
| GTK sebelumnya, revisi `dd30b9a` | `e2adbc5c5b6ca51d69c10a88d00babe744384544a2685694bad2c0836b2d7a85` |

Hash tersebut mengidentifikasi biner yang diukur. Kompilasi di jalur lain atau dengan alat lain dapat menyertakan simbol debug yang berbeda.
