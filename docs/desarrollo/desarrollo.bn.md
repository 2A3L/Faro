[English](desarrollo.en.md) · [中文](desarrollo.zh-CN.md) · [हिन्दी](desarrollo.hi.md) · [Español](desarrollo.md) · [العربية](desarrollo.ar.md) · [Français](desarrollo.fr.md) · **বাংলা** · [Português](desarrollo.pt-BR.md) · [Русский](desarrollo.ru.md) · [Bahasa Indonesia](desarrollo.id.md)

# ডেভেলপমেন্ট

আগের GTK ইন্টারফেস, KDE-র সঙ্গে ইন্টিগ্রেশন, পরীক্ষা, পরিমাপ এবং কোডের একটি মানচিত্র। Faro কম্পাইল ও ইনস্টল করতে [README](../readme/README.bn.md#কম্পাইল-ও-ইনস্টল) দেখুন।

## সামঞ্জস্য

হালকা ক্লায়েন্ট নিজের কন্ট্রোল নিজেই আঁকে। এটি কীবোর্ড, UTF-8 টেক্সট, টেনে নির্বাচন ও টেক্সট ক্লিপবোর্ড ব্যবহার করতে দেয়। এটি GTK উইজেটের AT-SPI অ্যাক্সেসিবিলিটি ট্রি সরবরাহ করে না। স্ক্রিন রিডার ব্যবহারকারীদের জন্য এবং দুটি সংস্করণ তুলনা করার জন্য আগের ইন্টারফেসটি আলাদা বিকল্প হিসেবে রাখা হয়েছে। এটি পছন্দসই ও অপারেশন ইঞ্জিন ভাগ করে নেয়। কম্পাইল ও ইনস্টলের সাধারণ টার্গেটে শুধু হালকা ক্লায়েন্টের লাইব্রেরিগুলো লাগে।

```sh
make gtk
./build/faro-gtk .
```

আগের সংস্করণটির জন্য GTK 4.12 বা তার পরের সংস্করণ এবং `glib-compile-resources` লাগে। কিছু বড় ডিরেক্টরিতে এর গ্রিড তালিকার মাঝখান থেকে শুরু হতে পারে। Home কী এটিকে শুরুতে ফিরিয়ে আনে। হালকা ক্লায়েন্টে সেই কী পাঠানোর আগে প্রথম সারি যাচাই করা হয়।

## KDE ডেস্কটপের সঙ্গে Faro-র ইন্টিগ্রেশন

দুটি পরিষেবাই ঐচ্ছিক। এগুলোর জন্য Python 3, PyGObject এবং, বাছাইকারীর জন্য, GTK 3 লাগে। সেতুটি স্থানীয় ফোল্ডার Faro দিয়ে খোলে। ফাইল বাছাইকারীটি Faro-র রঙের প্যালেটসহ একটি স্বতন্ত্র GTK উইন্ডো, যা ডেস্কটপ পোর্টালের সঙ্গে সামঞ্জস্যপূর্ণ। এটি ফাইল ম্যানেজারের SDL ইন্টারফেস পুনরায় ব্যবহার করে না।

### ব্যবহারকারীভিত্তিক ইনস্টলেশন

1. `integration/filemanager1/faro-filemanager.py` ও `portal/faro_chooser.py` এক্সিকিউশন অনুমতিসহ `~/.local/lib/faro/`-এ কপি করুন।
2. `~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service` তৈরি করুন, যাতে থাকবে `[D-BUS Service]`, `Name=org.freedesktop.FileManager1` এবং `Exec=`-এর পরে প্রথম স্ক্রিপ্টের অ্যাবসলিউট পাথ।
3. আরেকটি ফাইল `org.freedesktop.impl.portal.desktop.faro.service` তৈরি করুন, যাতে থাকবে `Name=org.freedesktop.impl.portal.desktop.faro` এবং দ্বিতীয় স্ক্রিপ্টের অ্যাবসলিউট পাথ। `portal/faro.portal` কপি করুন `~/.local/share/xdg-desktop-portal/portals/`-এ।
4. `~/.config/xdg-desktop-portal/kde-portals.conf`-এ সিস্টেম ফাইলের পছন্দগুলো রেখে দিন এবং `[preferred]`-এর নিচে `org.freedesktop.impl.portal.FileChooser=faro;kde;` যোগ করুন।
5. `busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig` দিয়ে D-Bus কনফিগারেশন পুনরায় লোড করুন, `plasma-dolphin.service`-এর দখলে FileManager1 থাকলে সেটি বন্ধ করুন এবং `xdg-desktop-portal.service` পুনরায় চালু করুন।

KDE-র আচরণে ফিরে যেতে, ব্যবহারকারীর দুটি অ্যাক্টিভেশন ফাইল ও FileChooser লাইনটি সরিয়ে দিন, দুটি স্ক্রিপ্টের সঙ্গে যুক্ত প্রসেসগুলো শেষ করুন, D-Bus পুনরায় লোড করুন এবং পোর্টাল পুনরায় চালু করুন। ব্যবহারকারীর বাকি সেটিংস বজায় রাখুন।

ShowItems সেতুটি নির্দিষ্ট আইটেমটি নির্বাচন না করেই সেটি যে ফোল্ডারে আছে তা খোলে। ShowItemProperties এবং রিমোট পাথ বাস্তবায়িত হয়নি। বাছাইকারীটি এখনও Wayland-এর প্যারেন্ট উইন্ডোর সঙ্গে নোঙর করে না।

### বিচ্ছিন্ন পরীক্ষা

```sh
qa=$(mktemp -d)
mkdir -p "$qa"/{home,config,data,cache,state,runtime,files}
chmod 700 "$qa/runtime"
env HOME="$qa/home" XDG_CONFIG_HOME="$qa/config" XDG_DATA_HOME="$qa/data" XDG_CACHE_HOME="$qa/cache" XDG_STATE_HOME="$qa/state" XDG_RUNTIME_DIR="$qa/runtime" FARO_TEST_DIR="$qa/files" GDK_BACKEND=x11 GSETTINGS_BACKEND=memory NO_AT_BRIDGE=1 xvfb-run -a dbus-run-session -- python3 tests/portal_chooser.py
```

## পরীক্ষা

`make test` ELF, GTK বা Qt ছাড়া তার লিংকিং, লঞ্চার এবং হালকা ক্লায়েন্টের পরীক্ষাগুলো যাচাই করে। এর জন্য Python 3, Pillow, binutils, Xvfb, xauth, xdotool, setxkbmap, dbus-run-session, desktop-file-utils, gettext (`msgfmt`) এবং কম্পাইলের ডিপেন্ডেন্সিগুলো লাগে। অপারেশনগুলো অস্থায়ী প্রোফাইল ও ফাইল ব্যবহার করে। `make test-gtk` আগের ইন্টারফেসটি তার অতিরিক্ত ডিপেন্ডেন্সিসহ, PyGObject-সহ, পরীক্ষা করে।

| পরীক্ষা | কী পর্যবেক্ষণ করে |
| --- | --- |
| `tests/fs.py` | সংঘাত, ট্রি, লিংক, স্পার্স ফাইল, বাতিল, `fsync`-এর ত্রুটি, ডেসক্রিপ্টরের সীমা ও ট্র্যাশ থেকে পুনরুদ্ধার। ডিস্কের ত্রুটিগুলো `strace` দিয়ে সিমুলেট করা হয়; এটি না থাকলে ওই ক্ষেত্রগুলো বাদ দেওয়া হয়। |
| `tests/light_preview.py` | পিক্সেল, অনুপাত, EXIF ঘূর্ণন, UTF-8, অবৈধকরণ, ক্যাশ, থাম্বনেইল সারি এবং বাহ্যিক রিডার ছাড়া ফরম্যাট। |
| `tests/light_ui.py` | Xvfb-এ আসল উইন্ডো, 10,000-এর প্রথম আইটেম, নির্বাচন, বাহ্যিক পরিবর্তন, ইতিহাস, পছন্দসই, অপারেশন ও ফিল্টার। |
| `tests/workspaces.py` | ট্যাব, প্যানেল, টেনে আনা, সংঘাত, সম্পাদনার ফোকাস, সমান্তরাল অনুসন্ধান ও একই নামের আইটেম খোলা। |
| `tests/visits.py` ও `tests/activity.py` | স্থায়িত্ব, ধারণক্ষমতা, বিরতি, মোছা, সমান্তরাল অ্যাক্সেস এবং রিলোডের বিপরীতে আসল ভিজিট। |
| `tests/typeahead.py` | আদ্যক্ষর, উপসর্গ, স্প্যানিশ কীবোর্ড, সম্পাদনা, স্ক্রল ও প্যানেলের পৃথকীকরণ। |
| `tests/shortcuts.py` | পুনরায় চালুর পর লিংক, ডাবল ক্লিক ও মাঝের ক্লিক, সংঘাত, বিশেষ নাম, ফোল্ডার বদল ও মূল ফাইল সংরক্ষণ। |
| `tests/marquee.py` | টানার সময় দৃশ্যমান প্রান্ত, কপি করা সেট, বাতিল, হুইল ও প্যানেলের পৃথকীকরণ। |
| `tests/undo.py` | পরিচয়, রসিদ, প্রতিস্থাপন, অধস্তনে পরিবর্তন, পুনঃচেষ্টা ও ইতিহাসের সীমা। |
| `tests/clipboard.py` ও `tests/foreign_actions.py` | ডেস্কটপ MIME, 9,000টি পাথ, বাইরের বিষয়বস্তু ও দুটি প্রসেসের মধ্যে ট্রান্সফার। |
| `tests/appearance.py` | থিম, ঘনত্ব, জুম, ক্ষতিগ্রস্ত কনফিগারেশন, পুনরায় চালু ও বাতিল। |
| `tests/i18n.py` | টেমপ্লেট এক্সিকিউটেবলের লেখাগুলোর সঙ্গে মেলে; প্রতিটি ভাষা সবগুলো অনুবাদ করে, একই ফরম্যাট মার্কার ও কী-র নামসহ, এবং `msgfmt --check` পাস করে। দশটি ভাষায় ডেস্কটপ এন্ট্রি। |
| `tests/language.py` | মেনু থেকে ভাষা বদল, সংরক্ষিত প্রোফাইল ও পুনরায় চালু, হুবহু স্প্যানিশে ফেরা, লিংক ও অজানা বিষয়বস্তু প্রত্যাখ্যান, এবং `LANG` ও `LANGUAGE` দিয়ে নির্বাচন। |
| `tests/context.py` | আইটেমের ও পটভূমির মেনু থেকে Code ও Konsole, আক্ষরিক পাথ, একাধিক নির্বাচন এবং অন্য অ্যাপ্লিকেশন চালু না করে স্থানীয় ট্র্যাশ। |
| `tests/volumes.py` | সিমুলেটেড ডিভাইস দিয়ে ডিস্ক মেনু, মাউন্ট অনুমতি, আনমাউন্ট, পরীক্ষা ও মেরামতের সম্মতি যাচাই। |
| `tests/gallery.py` | ফোল্ডার মেনু, ছবির ফিল্টার, স্তরের ঊর্ধ্বসীমা, সাবফোল্ডারে ভিউয়ার ও ট্র্যাশ, Esc, Ctrl+G, নেভিগেট করলে সমাপ্তি এবং গ্যালারি, অনুসন্ধান ও লিংক থেকে **অবস্থান খুলুন**। |
| `tests/viewer.py` ও `make test-visor` | EXIF অভিমুখ, পয়েন্টারের দিকে জুম, ব্রাউজ, অ্যানিমেটেড GIF, বিচ্ছিন্ন ফরম্যাট, লিংক, ট্র্যাশ, নাম বদল, পূর্ণ পর্দা ও প্রিভিউ। |
| `tests/open.py` | একটি ব্যক্তিগত সেশনে পরীক্ষামূলক অ্যাসোসিয়েশন, হুবহু পাথ ও SHA-256 দিয়ে বিষয়বস্তু, আক্ষরিক স্পেস ও শতকরা চিহ্নসহ। |

### রিসোর্স ব্যবহার ও সাড়া মাপা

[PCManFM, Thunar, Dolphin ও rustyfiles-এর বিপরীতে Faro](../rendimiento/comparativa.bn.md) · [Dolphin-এর সঙ্গে Faro 0.2.1 ও 0.2.2-এর তুলনা](../rendimiento/historial.bn.md#একই-কম্পিউটারে-faro-ও-dolphin) · [Faro 0.2.1 ও স্থানান্তরের পরিমাপ](../rendimiento/historial.bn.md#faro-র-পারফরম্যান্স--12-ডিসেম্বর-2026)।

স্প্যানিশসহ Tesseract প্রয়োজন। `make bench` হালকা ক্লায়েন্ট মাপে। GTK এবং তার GL/Vulkan-বিহীন সংস্করণের সঙ্গে তুলনা করতে দুটি কম্পাইলই চালান এবং ছয় রাউন্ডের ক্রম অদলবদল করুন।

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

অন্য ফাইল ম্যানেজারের সঙ্গে তুলনা করতে, `tests/bench_dolphin.py` ফোল্ডার খোলা মাপে এবং `tests/bench_imagenes.py` 48টি ছবির থাম্বনেইল মাপে, Dolphin-এর বিপরীতে অথবা `--app Nombre=ruta` দিয়ে আপনার উল্লেখ করা ফাইল ম্যানেজারগুলোর বিপরীতে। `make infografias` `tools/infografias/datos.json`-এর সংখ্যাগুলো থেকে `docs/infografias`-এর GIF আবার তৈরি করে; এর জন্য `rsvg-convert` ও `ffmpeg` লাগে।

`tests/bench_copia_ventana.py` প্রতিটি ফাইল ম্যানেজারের উইন্ডো থেকে কপি করা মাপে, `tests/bench_uso.py` স্ক্রল, ট্যাব, প্রিভিউ, অনুসন্ধান ও পরিবর্তনশীল একটি ফোল্ডার মাপে, এবং `tests/bench_copia.py` `cp` ও `gio`-র বিপরীতে কপি ও ট্র্যাশ মাপে। `tests/bench_rustyfiles.py` শুধু rustyfiles-এর সঙ্গে খোলা ও কপির তুলনা করে। ফলাফল ও কীভাবে সেগুলো পুনরায় চালাতে হয় তা [তুলনা](../rendimiento/comparativa.bn.md#কীভাবে-পুনরায়-চালাবেন)-তে আছে।

প্রতিটি প্রসেস Xvfb-এ একটি নতুন প্রোফাইল, একই 1170 × 744 উইন্ডো এবং 100 ও 10,000 ফাইলের অস্থায়ী ফোল্ডার ব্যবহার করে। টাইমার প্রথম দৃশ্যমান নামকে সেই মুহূর্ত থেকে আলাদা করে যখন সাজানো প্রথম দুটি নাম ও সঠিক মোট সংখ্যা দেখা যায়। OCR-এর ক্যালিব্রেশন সময়ব্যাপ্তির বাইরে ঘটে। RSS মেমরি ও আনুপাতিক PSS আসে উইন্ডো প্রসেসের `/proc/PID/smaps_rollup` থেকে। অন্য ফাইল ম্যানেজারের বিপরীতে প্রত্যেকটি যেসব প্রসেস চালু করে সেগুলোও যোগ করা হয়, এবং ডেস্কটপে যেসব পরিষেবা আগেই চলমান থাকত সেগুলো টাইমার শুরুর আগে চালু করা হয় ([পদ্ধতি](../rendimiento/comparativa.bn.md))। পরীক্ষাটি সিস্টেমের ক্যাশ অক্ষত রাখে। ফলাফল শেয়ার করা লাইব্রেরি, উইন্ডোর আকার ও কম্পিউটারের লোডের ওপর নির্ভর করে। Wayland ডেস্কটপ ও ঠান্ডা অবস্থায় স্টোরেজ থেকে পড়া আলাদাভাবে মূল্যায়ন করা হয়।

## কোড

- [visits.asm](../../src/light/visits.asm) ইভেন্টগুলো সংরক্ষণ করে এবং [ভিজিট](../../src/light/activity.inc)-এর গণনা তৈরি করে।
- [typeahead.inc](../../src/light/typeahead.inc) আগেই স্বাভাবিকীকৃত নামগুলোর ওপর দিয়ে পরবর্তী মিলে লাফ দেয়।
- [shortcuts.asm](../../src/light/shortcuts.asm) বিদ্যমান ফাইল প্রতিস্থাপন না করে লিংকগুলো তৈরি করে।
- [marquee.inc](../../src/light/marquee.inc) আয়তাকার নির্বাচন হিসাব ও আঁকে, প্রান্তে পৌঁছালে স্ক্রল ও **Esc** দিয়ে বাতিলসহ।
- [workspaces.inc](../../src/light/workspaces.inc) প্রতিটি অবস্থানের মডেল ও ভিউসহ ট্যাব ও প্যানেলগুলো সমন্বয় করে।
- [search.inc](../../src/light/search.inc) সাবফোল্ডারগুলো তালিকাভুক্ত করে এবং প্রতিটি প্যারেন্টের পরিচয় যাচাই করে।
- [drop.inc](../../src/light/drop.inc), [drag_wl.asm](../../src/light/drag_wl.asm), [drag_x.asm](../../src/light/drag_x.asm) ও [clipboard.asm](../../src/light/clipboard.asm) ডেস্কটপের সঙ্গে ফাইল আদান-প্রদান করে।
- [undo.asm](../../src/light/undo.asm) ইতিহাস পরিচালনা করে এবং [transfer.asm](../../src/light/transfer.asm) অগ্রগতি ও সংঘাত উপস্থাপন করে।
- [appearance.asm](../../src/light/appearance.asm) চেহারার সেটিংস সংরক্ষণ করে।
- [i18n.asm](../../src/light/i18n.asm) ভাষা বেছে নেয় এবং [i18n/](../../i18n/) থেকে [tools/i18n](../../tools/i18n/)-এর তৈরি টেবিল দিয়ে ইন্টারফেসের প্রতিটি লেখা অনুবাদ করে।
- [main.asm](../../src/light/main.asm), [wayland.asm](../../src/light/wayland.asm) ও [window.inc](../../src/light/window.inc) উইন্ডো, বাফার বিনিময় ও ইভেন্ট সরবরাহ পরিচালনা করে।
- [gallery.inc](../../src/light/gallery.inc) সাবফোল্ডারের ঊর্ধ্বসীমাসহ ছবির গ্যালারি উপস্থাপন করে।
- [viewer.inc](../../src/light/viewer.inc) ভিউয়ারকে উইন্ডোতে সংযুক্ত করে। [visor/](../../visor/src/) Rust-এ ছবি পড়ে, স্কেল করে ও আঁকে, এবং JPEG, RAW, Targa ও PNM-এর থাম্বনেইল ডিকোড করে।
- [paint.asm](../../src/light/paint.asm), [chrome.inc](../../src/light/chrome.inc), [pointer.inc](../../src/light/pointer.inc) ও [views.asm](../../src/light/views.asm) ফাইল ম্যানেজার আঁকে এবং ফোকাস পরিচালনা করে।
- [model.asm](../../src/light/model.asm) ডিরেক্টরি তালিকাভুক্ত ও নজরে রাখে, Unicode ফিল্টার প্রক্রিয়া করে এবং পরিচয় অনুযায়ী নির্বাচন বজায় রাখে।
- [nav_light.inc](../../src/light/nav_light.inc), [commands.inc](../../src/light/commands.inc), [editor.asm](../../src/light/editor.asm) ও [menu.asm](../../src/light/menu.asm) নেভিগেশন, কাজ, সম্পাদনা ও মেনু বাস্তবায়ন করে।
- [inspector.asm](../../src/light/inspector.asm) ও [preview.asm](../../src/light/preview.asm) বিবরণ, টেক্সট ও থাম্বনেইল দেখায়।
- [actions.asm](../../src/light/actions.asm) [সাধারণ ইঞ্জিন](../../src/fs.asm) যে অপারেশনগুলো চালায় সেগুলো প্রস্তুত করে।
- [sidebar.asm](../../src/light/sidebar.asm) ও [favorites.asm](../../src/light/favorites.asm) পাশের প্যানেলের এন্ট্রিগুলো, ডিস্ক ও উপলব্ধ জায়গা পরিচালনা করে।
- [disks.c](../../src/light/disks.c) [ডায়ালগ](../../src/light/disk_dialog.c) ও [ডিস্কের কাজগুলো](../../src/light/disk_ops.c) সমন্বয় করে। `GTask` UDisks2 থেকে তথ্য নেয় এবং ডিভাইসের পরিচয় ও মাউন্ট মোড যাচাই করে। অনুমোদন সামলায় Polkit।
- [assets/icons](../../assets/icons) ও [assets/ui](../../assets/ui)-এ মূল আইকনগুলো আছে। আগের GTK ইন্টারফেস তার [বর্ণনা](../../assets/window.ui) ও [স্টাইল](../../assets/faro.css) রাখে।
