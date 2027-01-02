[English](desarrollo.en.md) · [中文](desarrollo.zh-CN.md) · [हिन्दी](desarrollo.hi.md) · [Español](desarrollo.md) · [العربية](desarrollo.ar.md) · [Français](desarrollo.fr.md) · [বাংলা](desarrollo.bn.md) · [Português](desarrollo.pt-BR.md) · [Русский](desarrollo.ru.md) · **Bahasa Indonesia**

# Pengembangan

Antarmuka GTK sebelumnya, integrasi dengan KDE, pengujian, pengukuran, dan peta kode. Untuk mengompilasi dan memasang Faro, lihat [README](../readme/README.id.md#kompilasi-dan-pemasangan).

## Kompatibilitas

Klien ringan menggambar kontrolnya sendiri. Memungkinkan penggunaan papan ketik, teks UTF-8, pemilihan dengan seret, dan papan klip teks. Tidak menyediakan pohon aksesibilitas AT-SPI dari widget GTK. Untuk pengguna pembaca layar dan untuk membandingkan kedua versi, antarmuka sebelumnya dipertahankan sebagai opsi terpisah. Ia berbagi favorit dan mesin operasi. Target normal kompilasi dan pemasangan hanya memerlukan pustaka klien ringan.

```sh
make gtk
./build/faro-gtk .
```

Varian sebelumnya memerlukan GTK 4.12 atau lebih baru dan `glib-compile-resources`. Pada beberapa direktori besar, kisinya bisa dimulai di tengah daftar. Tombol Home mengembalikannya ke awal. Pada klien ringan, baris pertama diperiksa sebelum tombol itu dikirim.

## Integrasi Faro dengan desktop KDE

Kedua layanan bersifat opsional. Keduanya memerlukan Python 3, PyGObject, dan, untuk pemilih berkas, GTK 3. Jembatan membuka folder lokal dengan Faro. Pemilih berkas adalah jendela GTK mandiri dengan palet Faro, kompatibel dengan portal desktop. Ia tidak menggunakan ulang antarmuka SDL milik pengelola berkas.

### Pemasangan per pengguna

1. Salin `integration/filemanager1/faro-filemanager.py` dan `portal/faro_chooser.py` ke `~/.local/lib/faro/`, dengan izin eksekusi.
2. Buat `~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service` berisi `[D-BUS Service]`, `Name=org.freedesktop.FileManager1`, dan `Exec=` diikuti jalur absolut ke skrip pertama.
3. Buat berkas lain `org.freedesktop.impl.portal.desktop.faro.service` berisi `Name=org.freedesktop.impl.portal.desktop.faro` dan jalur absolut ke skrip kedua. Salin `portal/faro.portal` ke `~/.local/share/xdg-desktop-portal/portals/`.
4. Di `~/.config/xdg-desktop-portal/kde-portals.conf`, pertahankan preferensi dari berkas sistem dan tambahkan di bawah `[preferred]` baris `org.freedesktop.impl.portal.FileChooser=faro;kde;`.
5. Muat ulang konfigurasi D-Bus dengan `busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig`, hentikan `plasma-dolphin.service` jika ia memiliki FileManager1, dan mulai ulang `xdg-desktop-portal.service`.

Untuk kembali ke perilaku KDE, hapus kedua berkas aktivasi pengguna dan baris FileChooser, akhiri proses yang terkait dengan kedua skrip, muat ulang D-Bus, dan mulai ulang portal. Pertahankan pengaturan pengguna lainnya.

Jembatan ShowItems membuka folder yang memuatnya tanpa memilih item tertentu. ShowItemProperties dan jalur jarak jauh belum diimplementasikan. Pemilih berkas belum ditambatkan ke jendela induk Wayland.

### Pengujian terisolasi

```sh
qa=$(mktemp -d)
mkdir -p "$qa"/{home,config,data,cache,state,runtime,files}
chmod 700 "$qa/runtime"
env HOME="$qa/home" XDG_CONFIG_HOME="$qa/config" XDG_DATA_HOME="$qa/data" XDG_CACHE_HOME="$qa/cache" XDG_STATE_HOME="$qa/state" XDG_RUNTIME_DIR="$qa/runtime" FARO_TEST_DIR="$qa/files" GDK_BACKEND=x11 GSETTINGS_BACKEND=memory NO_AT_BRIDGE=1 xvfb-run -a dbus-run-session -- python3 tests/portal_chooser.py
```

## Pengujian

`make test` memvalidasi ELF, penautannya tanpa GTK maupun Qt, peluncur, dan pengujian klien ringan. Memerlukan Python 3, Pillow, binutils, Xvfb, xauth, xdotool, setxkbmap, dbus-run-session, desktop-file-utils, gettext (`msgfmt`), dan dependensi kompilasi. Operasinya memakai profil dan berkas sementara. `make test-gtk` menguji antarmuka sebelumnya dengan dependensi tambahannya, termasuk PyGObject.

| Pengujian | Apa yang diamati |
| --- | --- |
| `tests/fs.py` | Tabrakan nama, pohon, tautan, berkas jarang (sparse), pembatalan, galat `fsync`, batas deskriptor, dan pemulihan tong sampah. Galat disk disimulasikan dengan `strace`; tanpanya kasus tersebut dilewati. |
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
| `tests/volumes.py` | Menu disk, izin pemasangan, pelepasan, pemeriksaan, dan persetujuan perbaikan dengan perangkat simulasi. |
| `tests/gallery.py` | Menu folder, saringan gambar, batas tingkat, penampil dan tong sampah di subfolder, Esc, Ctrl+G, berakhir saat bernavigasi, dan **Buka lokasi** dari galeri, pencarian, dan tautan. |
| `tests/viewer.py` dan `make test-visor` | Orientasi EXIF, zum ke arah penunjuk, penelusuran, GIF animasi, format terisolasi, tautan, tong sampah, penggantian nama, layar penuh, dan pratinjau. |
| `tests/open.py` | Asosiasi uji dalam sesi privat, jalur persis dan isi menurut SHA-256, termasuk spasi dan tanda persen literal. |

### Mengukur konsumsi dan respons

[Faro dibandingkan PCManFM, Thunar, Dolphin, dan rustyfiles](../rendimiento/comparativa.id.md) · [Perbandingan Faro 0.2.1 dan 0.2.2 dengan Dolphin](../rendimiento/historial.id.md#faro-dan-dolphin-di-komputer-yang-sama) · [Pengukuran Faro 0.2.1 dan migrasi](../rendimiento/historial.id.md#kinerja-faro--12-desember-2026).

Diperlukan Tesseract dengan bahasa Spanyol. `make bench` mengukur klien ringan. Untuk membandingkan dengan GTK dan dengan variannya tanpa GL/Vulkan, jalankan kedua kompilasi dan selang-selingkan urutan keenam putaran.

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

Untuk membandingkan dengan pengelola berkas lain, `tests/bench_dolphin.py` mengukur pembukaan folder dan `tests/bench_imagenes.py` mengukur miniatur 48 foto, dibandingkan Dolphin atau pengelola berkas yang Anda tentukan dengan `--app Nombre=ruta`. `make infografias` membuat ulang GIF di `docs/infografias` dari angka di `tools/infografias/datos.json`; memerlukan `rsvg-convert` dan `ffmpeg`.

`tests/bench_copia_ventana.py` mengukur penyalinan dari jendela setiap pengelola berkas, `tests/bench_uso.py` mengukur pengguliran, tab, pratinjau, pencarian, dan folder yang berubah, dan `tests/bench_copia.py` mengukur penyalinan dan tong sampah dibandingkan `cp` dan `gio`. `tests/bench_rustyfiles.py` membandingkan pembukaan dan penyalinan hanya dengan rustyfiles. Hasil dan cara mengulanginya ada di [perbandingan](../rendimiento/comparativa.id.md#cara-mengulanginya).

Setiap proses memakai profil baru di Xvfb, jendela 1170 × 744 yang sama, dan folder sementara berisi 100 dan 10.000 berkas. Penghitung waktu membedakan nama pertama yang terlihat dari saat terlihatnya dua nama pertama yang terurut dan jumlah total yang tepat. Kalibrasi dengan OCR dilakukan di luar selang waktu. Memori RSS dan PSS proporsional berasal dari `/proc/PID/smaps_rollup` milik proses jendela. Terhadap pengelola berkas lain, proses yang dijalankan masing-masing juga dijumlahkan, dan layanan yang biasanya sudah berjalan di desktop dijalankan sebelum penghitung waktu ([metode](../rendimiento/comparativa.id.md)). Pengujian membiarkan tembolok sistem utuh. Hasilnya bergantung pada pustaka bersama, ukuran jendela, dan beban komputer. Desktop Wayland dan penyimpanan dalam keadaan dingin dievaluasi terpisah.

## Kode

- [visits.asm](../../src/light/visits.asm) menyimpan peristiwa dan menghasilkan hitungan untuk [Kunjungan](../../src/light/activity.inc).
- [typeahead.inc](../../src/light/typeahead.inc) melompat ke kecocokan berikutnya pada nama yang sudah dinormalisasi.
- [shortcuts.asm](../../src/light/shortcuts.asm) membuat tautan tanpa mengganti berkas yang ada.
- [marquee.inc](../../src/light/marquee.inc) menghitung dan menggambar pilihan persegi panjang, dengan pengguliran saat mencapai tepi dan pembatalan dengan **Esc**.
- [workspaces.inc](../../src/light/workspaces.inc) mengoordinasikan tab dan panel dengan model dan tampilan setiap lokasi.
- [search.inc](../../src/light/search.inc) mendaftar subfolder dan memeriksa identitas setiap induk.
- [drop.inc](../../src/light/drop.inc), [drag_wl.asm](../../src/light/drag_wl.asm), [drag_x.asm](../../src/light/drag_x.asm), dan [clipboard.asm](../../src/light/clipboard.asm) bertukar berkas dengan desktop.
- [undo.asm](../../src/light/undo.asm) mengelola riwayat dan [transfer.asm](../../src/light/transfer.asm) menampilkan progres dan konflik.
- [appearance.asm](../../src/light/appearance.asm) menyimpan pengaturan penampilan.
- [i18n.asm](../../src/light/i18n.asm) memilih bahasa dan menerjemahkan setiap teks antarmuka dengan tabel yang dihasilkan [tools/i18n](../../tools/i18n/) dari [i18n/](../../i18n/).
- [main.asm](../../src/light/main.asm), [wayland.asm](../../src/light/wayland.asm), dan [window.inc](../../src/light/window.inc) mengelola jendela, pertukaran buffer, dan penyampaian peristiwa.
- [gallery.inc](../../src/light/gallery.inc) menampilkan galeri gambar beserta batas subfoldernya.
- [viewer.inc](../../src/light/viewer.inc) mengintegrasikan penampil ke dalam jendela. [visor/](../../visor/src/) membaca, menskalakan, dan menggambar gambar dalam Rust, serta mendekode miniatur JPEG, RAW, Targa, dan PNM.
- [paint.asm](../../src/light/paint.asm), [chrome.inc](../../src/light/chrome.inc), [pointer.inc](../../src/light/pointer.inc), dan [views.asm](../../src/light/views.asm) menggambar pengelola berkas dan mengelola fokus.
- [model.asm](../../src/light/model.asm) mendaftar dan memantau direktori, memproses saringan Unicode, dan mempertahankan pilihan berdasarkan identitas.
- [nav_light.inc](../../src/light/nav_light.inc), [commands.inc](../../src/light/commands.inc), [editor.asm](../../src/light/editor.asm), dan [menu.asm](../../src/light/menu.asm) mengimplementasikan navigasi, tindakan, penyuntingan, dan menu.
- [inspector.asm](../../src/light/inspector.asm) dan [preview.asm](../../src/light/preview.asm) menampilkan rincian, teks, dan miniatur.
- [actions.asm](../../src/light/actions.asm) menyiapkan operasi yang dijalankan oleh [mesin bersama](../../src/fs.asm).
- [sidebar.asm](../../src/light/sidebar.asm) dan [favorites.asm](../../src/light/favorites.asm) mengelola pintasan, disk, dan ruang yang tersedia.
- [disks.c](../../src/light/disks.c) mengoordinasikan [dialog](../../src/light/disk_dialog.c) dan [operasi disk](../../src/light/disk_ops.c). `GTask` meminta data dari UDisks2 dan memeriksa identitas perangkat serta mode pemasangan. Polkit menangani otorisasi.
- [assets/icons](../../assets/icons) dan [assets/ui](../../assets/ui) berisi ikon asli. Antarmuka GTK sebelumnya mempertahankan [deskripsi](../../assets/window.ui) dan [gaya](../../assets/faro.css)-nya.
