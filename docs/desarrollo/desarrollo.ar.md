[English](desarrollo.en.md) · [中文](desarrollo.zh-CN.md) · [हिन्दी](desarrollo.hi.md) · [Español](desarrollo.md) · **العربية** · [Français](desarrollo.fr.md) · [বাংলা](desarrollo.bn.md) · [Português](desarrollo.pt-BR.md) · [Русский](desarrollo.ru.md) · [Bahasa Indonesia](desarrollo.id.md)

# التطوير

واجهة GTK السابقة، والتكامل مع KDE، والاختبارات، والقياسات، وخريطة للشفرة. لبناء Faro وتثبيته، راجع [README](../readme/README.ar.md#البناء-والتثبيت).

## التوافق

يرسم العميل الخفيف عناصر التحكم الخاصة به. ويتيح استخدام لوحة المفاتيح، ونص UTF-8، والتحديد بالسحب، وحافظة النص. لا يوفّر شجرة إمكانية الوصول AT-SPI الخاصة بعناصر GTK. لمستخدمي قارئات الشاشة ولمقارنة النسختين تُبقى الواجهة السابقة خيارًا منفصلًا. وهي تشترك في المفضلة ومحرك العمليات. لا يحتاج هدف البناء والتثبيت المعتاد إلا إلى مكتبات العميل الخفيف.

```sh
make gtk
./build/faro-gtk .
```

تتطلب النسخة السابقة GTK 4.12 أو أحدث و`glib-compile-resources`. في بعض الأدلة الكبيرة قد تبدأ شبكتها من منتصف القائمة. يعيدها المفتاح Home إلى البداية. في العميل الخفيف يُتحقق من الصف الأول قبل إرسال ذلك المفتاح.

## تكامل Faro مع سطح المكتب KDE

الخدمتان كلتاهما اختياريتان. تتطلبان Python 3 وPyGObject، ويتطلب المنتقي أيضًا GTK 3. يفتح الجسر المجلدات المحلية بواسطة Faro. منتقي الملفات نافذة GTK مستقلة بلوحة ألوان Faro، متوافقة مع بوابة سطح المكتب. ولا يعيد استخدام واجهة SDL الخاصة بمدير الملفات.

### التثبيت لكل مستخدم

1. انسخ `integration/filemanager1/faro-filemanager.py` و`portal/faro_chooser.py` إلى `~/.local/lib/faro/`، مع إذن التنفيذ.
2. أنشئ `~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service` بالمحتوى `[D-BUS Service]` و`Name=org.freedesktop.FileManager1` و`Exec=` متبوعًا بالمسار المطلق للسكربت الأول.
3. أنشئ ملفًا آخر `org.freedesktop.impl.portal.desktop.faro.service` بالمحتوى `Name=org.freedesktop.impl.portal.desktop.faro` والمسار المطلق للسكربت الثاني. انسخ `portal/faro.portal` إلى `~/.local/share/xdg-desktop-portal/portals/`.
4. في `~/.config/xdg-desktop-portal/kde-portals.conf`، أبقِ تفضيلات ملف النظام وأضف تحت `[preferred]` السطر `org.freedesktop.impl.portal.FileChooser=faro;kde;`.
5. أعد تحميل إعدادات D-Bus بالأمر `busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig`، وأوقف `plasma-dolphin.service` إذا كان يملك FileManager1، وأعد تشغيل `xdg-desktop-portal.service`.

للعودة إلى سلوك KDE، أزل ملفَّي التفعيل الخاصين بالمستخدم وسطر FileChooser، وأنهِ العمليات المرتبطة بالسكربتين، وأعد تحميل D-Bus وأعد تشغيل البوابة. أبقِ بقية إعدادات المستخدم.

يفتح جسر ShowItems المجلد الحاوي دون تحديد العنصر المعيّن. لم يُنفَّذ ShowItemProperties ولا المسارات البعيدة. لا يرتبط المنتقي بعدُ بالنافذة الأم في Wayland.

### اختبار معزول

```sh
qa=$(mktemp -d)
mkdir -p "$qa"/{home,config,data,cache,state,runtime,files}
chmod 700 "$qa/runtime"
env HOME="$qa/home" XDG_CONFIG_HOME="$qa/config" XDG_DATA_HOME="$qa/data" XDG_CACHE_HOME="$qa/cache" XDG_STATE_HOME="$qa/state" XDG_RUNTIME_DIR="$qa/runtime" FARO_TEST_DIR="$qa/files" GDK_BACKEND=x11 GSETTINGS_BACKEND=memory NO_AT_BRIDGE=1 xvfb-run -a dbus-run-session -- python3 tests/portal_chooser.py
```

## الاختبارات

يتحقق `make test` من ملف ELF، ومن ربطه دون GTK ولا Qt، ومن المشغّل، ومن اختبارات العميل الخفيف. يتطلب Python 3 وPillow وbinutils وXvfb وxauth وxdotool وsetxkbmap وdbus-run-session وdesktop-file-utils وgettext ‏(`msgfmt`) واعتماديات البناء. تستخدم العمليات ملفات تعريف وملفات مؤقتة. ويختبر `make test-gtk` الواجهة السابقة باعتمادياتها الإضافية، ومنها PyGObject.

| الاختبار | ما الذي يراقبه |
| --- | --- |
| `tests/fs.py` | التصادمات، والأشجار، والوصلات، والملفات المتناثرة، والإلغاء، وأخطاء `fsync`، وحد واصفات الملفات، والاستعادة من سلة المهملات. تُحاكى أخطاء القرص باستخدام `strace`؛ ومن دونه تُتخطى تلك الحالات. |
| `tests/light_preview.py` | البكسلات، والنِّسب، وتدوير EXIF، وUTF-8، والإبطال، وذاكرة التخزين المؤقت، وطابور المصغّرات، والتنسيقات دون قارئ خارجي. |
| `tests/light_ui.py` | نوافذ حقيقية في Xvfb، وأول عنصر من 10,000، والتحديد، والتغييرات الخارجية، والسجل، والمفضلة، والعمليات، والمرشّحات. |
| `tests/workspaces.py` | التبويبات، واللوحات، والسحب، والتصادمات، وتركيز التحرير، والبحث المتزامن، وفتح الأسماء المتطابقة. |
| `tests/visits.py` و`tests/activity.py` | الاستمرارية، والسعة، والإيقاف المؤقت، والمسح، والوصول المتزامن، والزيارات الحقيقية مقابل إعادات التحميل. |
| `tests/typeahead.py` | الحرف الأول، والبادئات، ولوحة المفاتيح الإسبانية، والتحرير، والتمرير، وفصل اللوحات. |
| `tests/shortcuts.py` | الوصلات بعد إعادة التشغيل، والنقر المزدوج والأوسط، والتصادمات، والأسماء الخاصة، وتغييرات المجلد، وحفظ الأصول. |
| `tests/marquee.py` | ظهور الإطار عند السحب، والمجموعة المنسوخة، والإلغاء، والعجلة، وعزل اللوحات. |
| `tests/undo.py` | الهويات، والإيصالات، والاستبدالات، والتغييرات في العناصر المتفرعة، وإعادة المحاولة، وحدود السجل. |
| `tests/clipboard.py` و`tests/foreign_actions.py` | أنواع MIME لسطح المكتب، و9,000 مسار، ومحتوى من مصدر خارجي، والنقل بين عمليتين. |
| `tests/appearance.py` | السمات، والكثافة، والتكبير، والإعدادات التالفة، وإعادة التشغيل، والإلغاء. |
| `tests/i18n.py` | القالب يطابق نصوص الملف التنفيذي؛ وكل لغة تترجمها كلها، بعلامات التنسيق وأسماء المفاتيح نفسها، وتجتاز `msgfmt --check`. ومدخلة سطح المكتب باللغات العشر. |
| `tests/language.py` | تغيير اللغة من القائمة، وملف التعريف المحفوظ وإعادة التشغيل، والعودة التامة إلى الإسبانية، ورفض الوصلات والمحتويات المجهولة، والاختيار بحسب `LANG` و`LANGUAGE`. |
| `tests/context.py` | Code وKonsole من قائمة عنصر ومن قائمة الخلفية، والمسارات الحرفية، والتحديد المتعدد، وسلة المهملات المحلية دون تشغيل تطبيقات أخرى. |
| `tests/volumes.py` | قائمة الأقراص، وأذونات التركيب، وإلغاء التركيب، والتحقق، وموافقة الإصلاح باستخدام أجهزة محاكاة. |
| `tests/gallery.py` | قائمة المجلد، ومرشّح الصور، وسقف المستويات، والعارض وسلة المهملات في المجلدات الفرعية، وEsc، وCtrl+G، والانتهاء عند التنقل، و**فتح الموقع** من المعرض ومن البحث ومن وصلة. |
| `tests/viewer.py` و`make test-visor` | اتجاه EXIF، والتكبير باتجاه المؤشر، والتنقل، وGIF المتحرك، والتنسيقات المعزولة، والوصلات، وسلة المهملات، وإعادة التسمية، وملء الشاشة، والمعاينة. |
| `tests/open.py` | ارتباط تجريبي في جلسة خاصة، والمسارات الدقيقة والمحتوى عبر SHA-256، بما في ذلك المسافات وعلامات النسبة المئوية الحرفية. |

### قياس الاستهلاك والاستجابة

‏[Faro مقابل PCManFM وThunar وDolphin وrustyfiles](../rendimiento/comparativa.ar.md) · [مقارنة Faro 0.2.1 و0.2.2 مع Dolphin](../rendimiento/historial.ar.md#faro-وdolphin-على-الجهاز-نفسه) · [قياسات Faro 0.2.1 وعملية الترحيل](../rendimiento/historial.ar.md#أداء-faro--12-ديسمبر-2026).

يلزم Tesseract مع اللغة الإسبانية. يقيس `make bench` العميل الخفيف. للمقارنة مع GTK ومع نسخته دون GL/Vulkan، شغّل كلتا النسختين المبنيتين وبدّل ترتيب الجولات الست.

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

للمقارنة مع مديري ملفات آخرين، يقيس `tests/bench_dolphin.py` فتح المجلدات و`tests/bench_imagenes.py` مصغّرات 48 صورة، مقابل Dolphin أو مديري الملفات الذين تحددها بالخيار ‎`--app Nombre=ruta`. يعيد `make infografias` توليد ملفات GIF في `docs/infografias` من أرقام `tools/infografias/datos.json`؛ ويحتاج إلى `rsvg-convert` و`ffmpeg`.

يقيس `tests/bench_copia_ventana.py` النسخ من نافذة كل مدير ملفات، ويقيس `tests/bench_uso.py` التمرير، والتبويبات، والمعاينة، والبحث، ومجلدًا يتغير، ويقيس `tests/bench_copia.py` النسخ وسلة المهملات مقابل `cp` و`gio`. ويقارن `tests/bench_rustyfiles.py` الفتح والنسخ مع rustyfiles وحده. النتائج وطريقة إعادتها موجودة في [المقارنة](../rendimiento/comparativa.ar.md#كيفية-إعادة-القياس).

تستخدم كل عملية ملف تعريف جديدًا في Xvfb، ونافذة 1170 × 744 نفسها، ومجلدات مؤقتة فيها 100 و10,000 ملف. يميّز المؤقّت بين ظهور أول اسم واللحظة التي يظهر فيها أول اسمين مرتبين والعدد الإجمالي الدقيق. تجري معايرة OCR خارج الفترة المقيسة. تأتي ذاكرة RSS والذاكرة التناسبية PSS من ‎`/proc/PID/smaps_rollup` لعملية النافذة. وعند المقارنة مع مديري ملفات آخرين تُضاف أيضًا العمليات التي يشغّلها كل منها، وتُشغَّل قبل المؤقّت الخدمات التي يكون سطح المكتب قد شغّلها سلفًا ([الطريقة](../rendimiento/comparativa.ar.md)). يترك الاختبار ذاكرات النظام المؤقتة كما هي. تعتمد النتائج على المكتبات المشتركة وحجم النافذة وحِمل الجهاز. ويُقيَّم سطح مكتب Wayland والتخزين البارد كلٌّ على حدة.

## الشفرة

- يخزّن [visits.asm](../../src/light/visits.asm) الأحداث ويولّد أعداد [الزيارات](../../src/light/activity.inc).
- يقفز [typeahead.inc](../../src/light/typeahead.inc) إلى المطابقة التالية على الأسماء المُوحَّدة سلفًا.
- ينشئ [shortcuts.asm](../../src/light/shortcuts.asm) الوصلات دون استبدال ملفات موجودة.
- يحسب [marquee.inc](../../src/light/marquee.inc) التحديد المستطيل ويرسمه، مع التمرير عند بلوغ الحواف والإلغاء بالمفتاح **Esc**.
- ينسّق [workspaces.inc](../../src/light/workspaces.inc) التبويبات واللوحات مع نموذج كل موقع وعرضه.
- يعدّد [search.inc](../../src/light/search.inc) المجلدات الفرعية ويتحقق من هوية كل مجلد أب.
- تتبادل [drop.inc](../../src/light/drop.inc) و[drag_wl.asm](../../src/light/drag_wl.asm) و[drag_x.asm](../../src/light/drag_x.asm) و[clipboard.asm](../../src/light/clipboard.asm) الملفات مع سطح المكتب.
- يدير [undo.asm](../../src/light/undo.asm) السجل، ويعرض [transfer.asm](../../src/light/transfer.asm) التقدم والتعارضات.
- يحفظ [appearance.asm](../../src/light/appearance.asm) إعدادات المظهر.
- يختار [i18n.asm](../../src/light/i18n.asm) اللغة ويترجم كل نص في الواجهة بالجداول التي يولّدها [tools/i18n](../../tools/i18n/) من [i18n/](../../i18n/)‎.
- تدير [main.asm](../../src/light/main.asm) و[wayland.asm](../../src/light/wayland.asm) و[window.inc](../../src/light/window.inc) النافذة، وتبادل المخازن المؤقتة، وتسليم الأحداث.
- يعرض [gallery.inc](../../src/light/gallery.inc) معرض الصور مع سقف مجلداته الفرعية.
- يدمج [viewer.inc](../../src/light/viewer.inc) العارض في النافذة. وتقرأ [visor/](../../visor/src/)‎ الصور وتغيّر مقياسها وترسمها بلغة Rust، وتفك شفرة مصغّرات JPEG وRAW وTarga وPNM.
- ترسم [paint.asm](../../src/light/paint.asm) و[chrome.inc](../../src/light/chrome.inc) و[pointer.inc](../../src/light/pointer.inc) و[views.asm](../../src/light/views.asm) مدير الملفات وتدير التركيز.
- يعدّد [model.asm](../../src/light/model.asm) الدليل ويراقبه، ويعالج مرشّحات Unicode، ويحافظ على التحديد بحسب الهوية.
- تنفّذ [nav_light.inc](../../src/light/nav_light.inc) و[commands.inc](../../src/light/commands.inc) و[editor.asm](../../src/light/editor.asm) و[menu.asm](../../src/light/menu.asm) التنقل والإجراءات والتحرير والقوائم.
- تعرض [inspector.asm](../../src/light/inspector.asm) و[preview.asm](../../src/light/preview.asm) التفاصيل والنص والمصغّرات.
- يجهّز [actions.asm](../../src/light/actions.asm) العمليات التي ينفّذها [المحرك المشترك](../../src/fs.asm).
- يدير [sidebar.asm](../../src/light/sidebar.asm) و[favorites.asm](../../src/light/favorites.asm) الاختصارات والأقراص والمساحة المتاحة.
- ينسّق [disks.c](../../src/light/disks.c) بين [مربع الحوار](../../src/light/disk_dialog.c) و[عمليات القرص](../../src/light/disk_ops.c). يستعلم `GTask` عن UDisks2 ويتحقق من هوية الجهاز ووضع التركيب. ويدير Polkit الأذونات.
- يحتوي [assets/icons](../../assets/icons) و[assets/ui](../../assets/ui) على الأيقونات الأصلية. وتحتفظ واجهة GTK السابقة بـ[وصفها](../../assets/window.ui) و[أنماطها](../../assets/faro.css).

</div>
