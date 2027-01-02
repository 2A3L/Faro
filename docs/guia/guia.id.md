[English](guia.en.md) · [中文](guia.zh-CN.md) · [हिन्दी](guia.hi.md) · [Español](guia.md) · [العربية](guia.ar.md) · [Français](guia.fr.md) · [বাংলা](guia.bn.md) · [Português](guia.pt-BR.md) · [Русский](guia.ru.md) · **Bahasa Indonesia**

# Panduan penggunaan

Cara menggunakan Faro: membuka berkas, melihat gambar, bekerja dengan tab dan panel, pintasan, bahasa, dan cara ia melindungi data Anda. Untuk memasangnya, lihat [README](../readme/README.id.md).

**Isi:** [Membuka](#membuka) · [Melihat gambar](#melihat-gambar) · [Galeri gambar](#galeri-gambar) · [Kunjungan](#kunjungan) · [Memilih dengan mengetik](#memilih-dengan-mengetik) · [Pintasan](#pintasan) · [Disk](#disk) · [Memilih dengan tetikus](#memilih-dengan-tetikus) · [Bekerja dengan dua folder](#bekerja-dengan-dua-folder) · [Papan ketik dan tetikus](#papan-ketik-dan-tetikus) · [Mencari dan menyesuaikan](#mencari-dan-menyesuaikan) · [Bahasa](#bahasa) · [Transfer dan urungkan](#transfer-dan-urungkan) · [Perlindungan data dan batasan](#perlindungan-data-dan-batasan)

## Membuka

Cari **Faro** di menu aplikasi. Buka folder dengan klik ganda atau pilih sebuah item lalu tekan **Enter**. Gambar dibuka di [penampil Faro](#melihat-gambar). Berkas lainnya diserahkan ke aplikasi yang terkait dengan jenisnya di desktop. Tombol kanan pada sebuah item membuka tindakannya. Di galeri, pada hasil pencarian di subfolder, dan pada tautan simbolis, **Buka lokasi** menuju folder yang memuat berkas tersebut, atau folder tujuannya jika berupa tautan, dan membiarkannya terpilih. **Buka dengan Code** mengirim berkas dan folder terpilih ke `code`. Untuk satu folder, **Buka terminal di sini** menjalankan Konsole di dalamnya. Saat menekan tombol kanan pada latar belakang, kedua opsi memakai folder panel saat ini. Di sana Anda juga bisa menampilkan berkas tersembunyi dan menyegarkan tampilan.

Anda juga bisa menjalankan Faro dari terminal. Tanpa argumen, ia membuka folder pribadi Anda. Jika menerima sebuah berkas, ia menampilkan folder yang memuatnya.

```sh
faro
faro ~/Descargas
```

## Melihat gambar

Pilih sebuah gambar dan tekan **Spasi** untuk melihatnya pada sebuah kartu di atas folder. **Enter** atau klik ganda membukanya di penampil, yang menempati jendela Faro. Tombol panah, PgUp, dan PgDn menelusuri gambar sesuai urutan dan saringan folder. Home dan End menuju yang pertama dan terakhir. **Esc** kembali ke folder dengan gambar yang dilihat terpilih. Pada kartu, **Spasi** juga menutupnya. Membuka dan menutup kartu tanpa menelusuri mempertahankan pilihan yang Anda miliki. Untuk menandai berkas tanpa membuka kartu, gunakan **Ctrl + Spasi**.

Di penampil, roda memperbesar ke arah penunjuk dan menyeret akan menggeser gambar yang diperbesar. **0** memaskan gambar ke jendela, **1** menampilkannya dalam ukuran asli, serta **+** dan **−** mengubah zum. **R** memutar ke kanan dan **Shift + R** ke kiri. Putaran hanya memengaruhi layar. **F** atau **F11** mengalihkan layar penuh dan **Esc** keluar darinya sebelum menutup. Area transparan terlihat di atas pola papan catur.

Tindakan berkas diterapkan pada gambar yang terlihat, juga jika Anda memilih beberapa. **Delete** meminta konfirmasi dan beralih ke yang berikutnya. Jika Anda mengganti namanya, penampil tetap menampilkan foto yang sama. **Ctrl + C**, **Ctrl + X**, **F2**, dan **Ctrl + Z** berfungsi sama seperti di folder. Tombol kanan membuka menu berkas. **Buka dengan aplikasi lain** menyerahkannya ke aplikasi bawaan desktop.

Penampil membuka format-format pada [tabel](../readme/README.id.md#format). Dua utas membaca di latar belakang dan juga menyiapkan gambar sebelumnya dan berikutnya pada skala jendela. Hanya gambar saat ini yang mempertahankan resolusi penuhnya. Yang sudah dilihat disimpan dalam ukuran pas jendela, dengan batas 128 MiB, dan memori dibebaskan saat penampil ditutup. Pembacaan serentak berbagi anggaran 1 GiB. Batasnya 256 MiB per berkas, 100 megapiksel, dan 32.767 piksel per sisi. Animasi menerima hingga 192 MiB dan 4.096 bingkai. Penampil tidak mengikuti tautan simbolis. **Enter** pada gambar yang ditautkan memakai aplikasi sistem.

## Galeri gambar

Untuk melihat sekaligus gambar dari sebuah folder dan subfoldernya, tekan tombol kanan pada folder dan pilih **Lihat gambar**. Faro masuk ke dalamnya dan hanya menampilkan gambar yang bisa dibuka penampil, sebagai ikon dan dengan jalur relatifnya. Folder, berkas lain, dan tautan simbolis tidak disertakan. Untuk folder saat ini gunakan tombol **Gambar**, tombol ketiga dari tombol tampilan di kanan atas, di samping **Ikon** dan **Daftar**, atau **Ctrl + 3**, **Ctrl + G**, atau **Lihat gambar** di menu latar belakang. **Ctrl + G** juga berfungsi untuk keluar. **Ikon** dan **Daftar** (**Ctrl + 1** dan **Ctrl + 2**) keluar dari galeri. Bagian bawah menunjukkan jumlah gambar.

Setiap galeri dimulai dengan **Semua** subfolder. Kontrol **Subfolder** pada bilah menetapkan berapa tingkat yang ditelusuri: **Tidak ada** hanya menampilkan folder itu, **1 tingkat** menambahkan subfolder langsungnya, dan seterusnya. Gunakan **−** dan **+** atau **Alt + −** dan **Alt + +**. Dari **Semua**, **−** beralih ke tingkat tepat di atas gambar yang paling dalam. Ketika batas sudah tidak lagi mengecualikan folder mana pun, kontrol kembali ke **Semua**. Batas yang lebih kecil juga mengurangi pembacaan. Jika ruang kurang, kontrol hanya menampilkan angkanya, dan pada bilah yang paling sempit ia meniadakan label dan **×**.

Dengan urutan menurut **Nama**, galeri berjalan folder demi folder: pertama gambar dari folder itu, lalu gambar tiap subfolder, menurut urutan abjad. Setiap gambar dari subfolder menampilkan foldernya pada satu baris dan nama berkas di bawahnya. Jika tidak muat, folder mempertahankan bagian akhirnya dan nama mempertahankan awal serta ekstensinya. **Spasi**, **Enter**, dan penampil menelusuri gambar galeri sesuai urutannya, dan tindakan berkas berfungsi sama seperti di folder. **Ctrl + F** menyaring menurut jalur yang terlihat. **Ctrl + roda** memperbesar miniatur. **Esc** lebih dulu menghilangkan pemberitahuan atau pilihan, baru kemudian keluar dari galeri. **Ctrl + G** dan **×** pada kontrol juga keluar. Saat keluar, tampilan sebelumnya dipulihkan, sebagai ikon atau daftar, yang juga diwarisi oleh tab yang dibuka dari galeri. Setiap tab memiliki galerinya sendiri, dan berpindah folder mengakhirinya. Halaman **Gambar** pada panduan (**F1**) merangkum pintasan penampil dan galeri.

Untuk membuat folder atau berkas, keluarlah dulu dari galeri: di dalamnya mereka hanya akan terlihat jika berupa gambar. **Tempel** tetap berfungsi. Galeri diperbarui ketika sebuah gambar dibuat, dipindahkan, dihapus, atau selesai ditulis. Berlaku batas yang sama dengan pencarian di subfolder: tidak mengikuti tautan, dan setiap pembacaan menerima hingga 100.000 entri dan 8.192 subfolder.

## Kunjungan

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

## Memilih dengan mengetik

Di tampilan berkas, tekan sebuah huruf awal untuk memilih kecocokan berikutnya, tanpa menyaring daftar. Misalnya, jika Anda sudah memilih **Album**, tekan **A** untuk beralih ke **Arsip**. Ulangi huruf itu untuk menelusuri kecocokan secara melingkar. Ketik beberapa huruf dengan jeda kurang dari satu detik untuk mencari awalan. Perbandingan mengabaikan huruf besar-kecil dan tanda aksen. Tanpa kecocokan, pilihan dipertahankan. Tekan **Enter** untuk membuka. Di bidang teks Anda bisa terus mengetik seperti biasa.

## Pintasan

Di **Tempat → Pintasan** dikumpulkan tautan yang dibuat di Faro. Pilih sebuah folder atau beberapa item, tekan tombol kanan, dan pilih **Tambah ke Pintasan**. Untuk membuka folder di tab lain, Anda juga bisa memakai klik tengah.

Tautan disimpan di `$XDG_DATA_HOME/faro/Accesos directos`, biasanya `~/.local/share/faro/Accesos directos`. Berkasnya tidak perlu disalin. Jika dua nama sama, Faro menambahkan angka pada tautan baru. **F2** mengganti nama pintasan dan **Delete** memungkinkan Anda mengirimnya ke tong sampah. Aslinya dipertahankan. Jika Anda memindahkan aslinya, hapus pintasan lama dan tambahkan lagi di lokasi barunya. **Buka lokasi** pada sebuah pintasan menampilkan aslinya di foldernya. Bintang Favorit tetap menyematkan folder satu per satu di panel samping.

## Disk

Di **Komputer**, klik untuk memasang dan membuka drive yang tersedia. Untuk memilih cara akses, klik kanan disk lokal atau fokuskan disk lalu tekan **Shift + F10**.

- **Pasang** membuka dialog dengan **Baca** terpilih. Pilih juga **Tulis** untuk membuat, mengubah, atau menghapus berkas. Tekan **Konfirmasi** dan izinkan operasi jika diminta oleh sistem.
- **Lepas** meminta konfirmasi. Tutup dahulu berkas yang sedang Anda gunakan di drive.
- **Perbaiki** memeriksa drive. Jika terpasang, Anda dapat memilih **Lepas dan periksa**. Jika izin diperlukan, tekan **Periksa**. Jika tidak ada kesalahan, Faro akan memberi tahu dan tidak menawarkan perbaikan.

Jika pemasangan dengan akses tulis gagal, Faro membuka **Perbaiki**. Anda dapat mencoba **Hanya baca** untuk menyalin berkas jika tersedia. Perbaikan tidak pernah dimulai otomatis. Buat cadangan, periksa drive yang dipilih, centang kotak risiko, lalu tekan **Perbaiki**.

Pilihan bergantung pada format dan alat yang terpasang. Untuk NTFS, perbaikan dasar di Linux dapat memulai ulang jurnal. Bagian **Di Windows** menjelaskan pemeriksaan lengkap dengan `chkdsk X: /f`, dengan `X` sebagai huruf drive tersebut di Windows.

## Memilih dengan tetikus

Seret dari latar belakang atau dari ruang kosong antaritem untuk menggambar persegi panjang. Dalam daftar, Anda juga bisa memulai di sebelah kanan nama. Tahan **Ctrl** untuk menambah ke pilihan atau memulai di atas ikon. Dekatkan penunjuk ke tepi atas atau bawah untuk menggulir tampilan. **Esc** memulihkan pilihan sebelumnya. Jika ingin menyalin dengan menyeret, mulailah di atas ikon atau nama berkas.

## Bekerja dengan dua folder

Gunakan **Tab baru** di samping **Baru** untuk menggandakan lokasi aktif. Pada jendela kecil, tombol itu disingkat menjadi **Tab** atau menjadi ikon tab dengan tanda plus.

1. Buka folder sumber dan tekan **F3** untuk membagi tab. Di panel kedua gunakan **Ctrl + L** untuk menuju tujuan.
2. Dengan **F6** kembali ke sumber. Pilih berkas dan seret ke panel lain. Anda juga bisa memakai **Ctrl + C**, **F6**, dan **Ctrl + V**.
3. Jika sebuah nama sudah terpakai, pilih **Batal**, **Lewati**, atau **Simpan keduanya**. Opsi ketiga membuat nama yang belum terpakai seperti `foto (salinan 2).jpg`. Berkas yang sudah ada di tujuan dipertahankan.
4. **Ctrl + Z** mengurungkan item terakhir yang selesai. **F3** menutup pembagian dan membiarkan panel yang berfokus tetap terlihat.

Garis berwarna menandai panel aktif. Setiap tab mempertahankan folder, saringan, pilihan, mode tampilan, riwayat, dan posisi gulirnya. Anda bisa membuka hingga delapan tab, masing-masing dengan satu atau dua panel. Klik tengah pada folder membukanya di tab lain. Pada tab, klik tengah menutupnya.

## Papan ketik dan tetikus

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

**Ctrl + F** menyaring folder yang terlihat. **Ctrl + Shift + F** menelusuri subfolder di latar belakang, hingga 100.000 entri; jika ada lebih banyak, ia memberi tahu bahwa hasilnya sebagian. Keduanya mengabaikan huruf besar-kecil dan tanda aksen. Misalnya, `fotografia` menemukan `Fotografía`. Kueri dengan `/` mencari di jalur relatif. Hasilnya menampilkan jalur itu untuk membedakan nama yang berulang. Tekan **Tab** atau **↓** untuk beralih ke berkas dan **Esc** untuk keluar dari pencarian.

Pencarian rekursif tidak mengikuti tautan dan membatasi setiap penelusuran hingga 100.000 entri, 8.192 subfolder, 32 tingkat, dan perkiraan sekitar 48 MiB indeks. Jika pembacaan tidak lengkap, sebuah pemberitahuan ditampilkan. Biayanya bergantung pada ukuran setiap pohon yang dibuka. **F5** memperbarui hasil.

Di **Opsi lainnya → Penampilan**, pilih tema terang atau gelap, aksen mint, biru, lila, atau koral, tiga kerapatan, dan lima ukuran ikon. Gunakan tombol panah untuk mencobanya, **Enter** untuk menyimpan, dan **Esc** untuk membatalkan. Preferensi disimpan di `$XDG_CONFIG_HOME/faro/appearance.v1`, biasanya `~/.config/faro/appearance.v1`. Pengaturan zum cepat disimpan seketika.

## Bahasa

Faro berbicara dalam bahasa Inggris, Tionghoa Sederhana, Hindi, Spanyol, Arab, Prancis, Bengali, Portugis Brasil, Rusia, dan Indonesia, sepuluh bahasa yang paling banyak dituturkan menurut Ethnologue (2025). Saat pertama dijalankan, bahasa sistem yang dipakai: `LC_ALL`, `LC_MESSAGES`, atau `LANG`, dan daftar preferensi `LANGUAGE`. Dengan locale `C` atau `POSIX`, bahasanya tetap Spanyol, bahasa aslinya. Jika sistem meminta bahasa yang tidak dimiliki Faro, ia memakai bahasa Inggris.

Untuk menggantinya, buka **Opsi lainnya → Bahasa**. Setiap bahasa tampil dengan namanya sendiri. Perubahan diterapkan seketika dan disimpan di `~/.config/faro/language.v1`. Berkas itu diutamakan di atas lingkungan pada peluncuran berikutnya; jika Anda menghapusnya, Faro kembali mengikuti sistem.

- Terjemahan ada di [i18n/](../../i18n/), dalam format PO. `make pot` mengekstrak 517 teks antarmuka dari berkas eksekusi ke `i18n/faro.pot`. Saat kompilasi, [catalogo.py](../../tools/i18n/catalogo.py) mengubah berkas `.po` menjadi tabel di dalam berkas eksekusi itu sendiri: tidak ada berkas yang perlu dipasang dan tidak ada gettext saat berjalan. Jika sebuah terjemahan tidak ada, teks dalam bahasa Spanyol yang ditampilkan.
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
- Sebuah salinan baru muncul di tujuannya ketika semua datanya sudah ada di disk. Saat menyalin folder, data dipastikan tersimpan dalam kelompok berisi 32 berkas dan penyalinan bisa dibatalkan di antara satu berkas dan berikutnya; jika sebuah kelompok gagal, tidak ada yang diterbitkan. Jika Anda menyalin banyak berkas lepas, masing-masing dipastikan tersimpan secara terpisah dan memakan waktu lebih lama daripada menyalin folder yang memuatnya.
- Pemindahan dan penggantian nama terbatas pada sistem berkas yang sama. Antarvolume, Anda bisa menyalin dan memverifikasi hasilnya sebelum memutuskan apa yang akan dilakukan pada aslinya.
- Sebuah batch berhenti pada galat pertama dan mempertahankan operasi yang sudah selesai. Esc meminta pembatalan. Tidak menyela penerbitan yang sudah selesai.
- Tong sampah memerlukan konfirmasi dan menjadikan **Batal** sebagai jawaban bawaan. Jika tidak ada tong sampah yang tersedia, Faro mempertahankan aslinya dan menunjukkan galatnya.
- Salinan mempertahankan data dan izin dasar berkas biasa. Tidak mereplikasi ACL, atribut diperluas, atau hubungan tautan keras. Pohon yang sedang disunting secara bersamaan bukan merupakan snapshot.
- Miniatur dihitung di latar belakang, dengan batas 24 MiB per berkas, 36 megapiksel, dan 16.384 piksel per sisi. Dari sebuah RAW hanya 32 MiB pertama yang dibaca. Tembolok miniatur dan cuplikan memiliki anggaran 8 MiB. Pada kisi yang sangat besar, resolusi miniatur disesuaikan. Memori dekode sementara dihitung terpisah. Cuplikan teks dibatasi 12 baris dan 1.024 bita. Panel tidak mengikuti tautan dan tidak membuka berkas khusus.
- Saat membuka atau mengubah sebuah entri, Faro mencocokkan identitasnya di disk dengan pilihan yang terlihat. Saat membuat, memindahkan, menyalin, atau mengganti nama, ia juga memeriksa folder tujuan. Jika sebuah folder diganti selama dialog berlangsung, operasi dibatalkan. Penyalinan atau pemotongan yang gagal membuang papan klip internal sebelumnya.

### Miniatur dan pratinjau

Dari RAW kamera dipakai pratinjau tersemat, berorientasi seperti fotonya. Pembaca terisolasi hanya dijalankan bila diperlukan, menerima sebuah deskriptor berkas, bekerja tanpa jaringan, dan memiliki batas sumber daya. Video berukuran lebih dari 64 GiB dan PDF lebih dari 64 MiB dilewati. Pembaca yang dipakai tiap format, dan apa yang ditampilkan di luar batas, tercantum di [tabel format](../readme/README.id.md#format).
