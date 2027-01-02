[English](desarrollo.en.md) · [中文](desarrollo.zh-CN.md) · **हिन्दी** · [Español](desarrollo.md) · [العربية](desarrollo.ar.md) · [Français](desarrollo.fr.md) · [বাংলা](desarrollo.bn.md) · [Português](desarrollo.pt-BR.md) · [Русский](desarrollo.ru.md) · [Bahasa Indonesia](desarrollo.id.md)

# विकास

पिछला GTK इंटरफ़ेस, KDE के साथ एकीकरण, परीक्षण, माप और कोड का एक नक्शा। Faro को कंपाइल और इंस्टॉल करने के लिए [README](../readme/README.hi.md#कंपाइल-और-इंस्टॉल-करना) देखें।

## संगतता

हल्का क्लाइंट अपने नियंत्रण स्वयं बनाता है। यह कीबोर्ड, UTF-8 पाठ, खींचकर चयन और पाठ क्लिपबोर्ड के उपयोग की सुविधा देता है। यह GTK विजेट वाला AT-SPI सुगम्यता ट्री उपलब्ध नहीं कराता। स्क्रीन रीडर के उपयोगकर्ताओं के लिए और दोनों संस्करणों की तुलना के लिए पिछला इंटरफ़ेस एक अलग विकल्प के रूप में बनाए रखा गया है। वह पसंदीदा और कार्रवाई इंजन साझा करता है। कंपाइल और इंस्टॉल के सामान्य लक्ष्य को केवल हल्के क्लाइंट की लाइब्रेरी चाहिए।

```sh
make gtk
./build/faro-gtk .
```

पिछले संस्करण को GTK 4.12 या उससे नया और `glib-compile-resources` चाहिए। कुछ बड़ी निर्देशिकाओं में उसका ग्रिड सूची के बीच से शुरू हो सकता है। Home कुंजी उसे शुरुआत पर लौटाती है। हल्के क्लाइंट में वह कुंजी भेजने से पहले पहली पंक्ति जाँची जाती है।

## KDE डेस्कटॉप के साथ Faro का एकीकरण

दोनों सेवाएँ वैकल्पिक हैं। इन्हें Python 3, PyGObject और, चयनक के लिए, GTK 3 चाहिए। सेतु स्थानीय फ़ोल्डर Faro से खोलता है। फ़ाइल चयनक Faro के रंग-पटल वाली एक स्वतंत्र GTK विंडो है, जो डेस्कटॉप पोर्टल के साथ संगत है। यह फ़ाइल प्रबंधक के SDL इंटरफ़ेस का पुनः उपयोग नहीं करता।

### प्रति उपयोगकर्ता इंस्टॉलेशन

1. `integration/filemanager1/faro-filemanager.py` और `portal/faro_chooser.py` को निष्पादन अनुमति के साथ `~/.local/lib/faro/` में कॉपी करें।
2. `~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service` बनाएँ, जिसमें `[D-BUS Service]`, `Name=org.freedesktop.FileManager1` और `Exec=` के बाद पहली स्क्रिप्ट का निरपेक्ष पथ हो।
3. एक और फ़ाइल `org.freedesktop.impl.portal.desktop.faro.service` बनाएँ, जिसमें `Name=org.freedesktop.impl.portal.desktop.faro` और दूसरी स्क्रिप्ट का निरपेक्ष पथ हो। `portal/faro.portal` को `~/.local/share/xdg-desktop-portal/portals/` में कॉपी करें।
4. `~/.config/xdg-desktop-portal/kde-portals.conf` में सिस्टम फ़ाइल की प्राथमिकताएँ बनाए रखें और `[preferred]` के नीचे `org.freedesktop.impl.portal.FileChooser=faro;kde;` जोड़ें।
5. `busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig` से D-Bus कॉन्फ़िगरेशन फिर से लोड करें, यदि FileManager1 `plasma-dolphin.service` के पास है तो उसे रोकें और `xdg-desktop-portal.service` को पुनः आरंभ करें।

KDE के व्यवहार पर लौटने के लिए, उपयोगकर्ता की दोनों सक्रियण फ़ाइलें और FileChooser वाली पंक्ति हटाएँ, दोनों स्क्रिप्ट से जुड़ी प्रक्रियाएँ समाप्त करें, D-Bus को फिर से लोड करें और पोर्टल को पुनः आरंभ करें। उपयोगकर्ता की बाकी सेटिंग्स बनाए रखें।

ShowItems सेतु विशिष्ट आइटम को चुने बिना उसे रखने वाला फ़ोल्डर खोलता है। ShowItemProperties और दूरस्थ पथ लागू नहीं किए गए हैं। चयनक अभी तक Wayland की पैरेंट विंडो से एंकर नहीं होता।

### अलग-थलग परीक्षण

```sh
qa=$(mktemp -d)
mkdir -p "$qa"/{home,config,data,cache,state,runtime,files}
chmod 700 "$qa/runtime"
env HOME="$qa/home" XDG_CONFIG_HOME="$qa/config" XDG_DATA_HOME="$qa/data" XDG_CACHE_HOME="$qa/cache" XDG_STATE_HOME="$qa/state" XDG_RUNTIME_DIR="$qa/runtime" FARO_TEST_DIR="$qa/files" GDK_BACKEND=x11 GSETTINGS_BACKEND=memory NO_AT_BRIDGE=1 xvfb-run -a dbus-run-session -- python3 tests/portal_chooser.py
```

## परीक्षण

`make test` ELF, GTK या Qt के बिना उसकी लिंकिंग, लॉन्चर और हल्के क्लाइंट के परीक्षणों को सत्यापित करता है। इसके लिए Python 3, Pillow, binutils, Xvfb, xauth, xdotool, setxkbmap, dbus-run-session, desktop-file-utils, gettext (`msgfmt`) और कंपाइल की निर्भरताएँ चाहिए। कार्रवाइयाँ अस्थायी प्रोफ़ाइल और फ़ाइलों का उपयोग करती हैं। `make test-gtk` पिछले इंटरफ़ेस को उसकी अतिरिक्त निर्भरताओं, PyGObject सहित, के साथ परखता है।

| परीक्षण | क्या देखता है |
| --- | --- |
| `tests/fs.py` | टकराव, ट्री, लिंक, विरल फ़ाइलें, रद्द करना, `fsync` की त्रुटियाँ, डिस्क्रिप्टर की सीमा और रद्दी से पुनर्प्राप्ति। डिस्क की त्रुटियाँ `strace` से कृत्रिम रूप से पैदा की जाती हैं; उसके बिना ये मामले छोड़ दिए जाते हैं। |
| `tests/light_preview.py` | पिक्सेल, अनुपात, EXIF घुमाव, UTF-8, अमान्यकरण, कैश, थंबनेल कतार और बाहरी पढ़ने वाले के बिना फ़ॉर्मैट। |
| `tests/light_ui.py` | Xvfb में वास्तविक विंडो, 10,000 में से पहला आइटम, चयन, बाहरी बदलाव, इतिहास, पसंदीदा, कार्रवाइयाँ और फ़िल्टर। |
| `tests/workspaces.py` | टैब, पैनल, खींचना, टकराव, संपादन फ़ोकस, समवर्ती खोज और समान नाम वालों को खोलना। |
| `tests/visits.py` और `tests/activity.py` | स्थायित्व, क्षमता, रोक, मिटाना, समवर्ती पहुँच और रीलोड के मुकाबले वास्तविक विज़िट। |
| `tests/typeahead.py` | पहला अक्षर, उपसर्ग, स्पेनिश कीबोर्ड, संपादन, स्क्रॉल और पैनलों का पृथक्करण। |
| `tests/shortcuts.py` | पुनः आरंभ के बाद लिंक, डबल क्लिक और मध्य क्लिक, टकराव, विशेष नाम, फ़ोल्डर बदलना और मूल फ़ाइलों का बचे रहना। |
| `tests/marquee.py` | खींचते समय दिखता किनारा, कॉपी किया गया समूह, रद्द करना, व्हील और पैनलों का पृथक्करण। |
| `tests/undo.py` | पहचान, रसीदें, प्रतिस्थापन, वंशजों में बदलाव, पुनः प्रयास और इतिहास की सीमाएँ। |
| `tests/clipboard.py` और `tests/foreign_actions.py` | डेस्कटॉप MIME, 9,000 पथ, बाहरी सामग्री और दो प्रक्रियाओं के बीच स्थानांतरण। |
| `tests/appearance.py` | थीम, घनत्व, ज़ूम, क्षतिग्रस्त विन्यास, पुनः आरंभ और रद्द करना। |
| `tests/i18n.py` | टेम्पलेट निष्पादन-योग्य के पाठों से मेल खाता है; हर भाषा सभी का अनुवाद करती है, उन्हीं फ़ॉर्मैट चिह्नकों और कुंजी नामों के साथ, और `msgfmt --check` पास करती है। दसों भाषाओं में डेस्कटॉप प्रविष्टि। |
| `tests/language.py` | मेनू से भाषा बदलना, सहेजी गई प्रोफ़ाइल और पुनः आरंभ, स्पेनिश पर सटीक वापसी, लिंक और अज्ञात सामग्री को अस्वीकार करना, और `LANG` तथा `LANGUAGE` से चयन। |
| `tests/context.py` | आइटम और पृष्ठभूमि के मेनू से Code और Konsole, शाब्दिक पथ, बहु-चयन और अन्य ऐप शुरू किए बिना स्थानीय रद्दी। |
| `tests/volumes.py` | नकली ड्राइव के साथ डिस्क मेनू, माउंट अनुमतियाँ, अनमाउंट, जाँच और मरम्मत की सहमति। |
| `tests/gallery.py` | फ़ोल्डर मेनू, छवि फ़िल्टर, स्तरों की सीमा, उप-फ़ोल्डरों में दर्शक और रद्दी, Esc, Ctrl+G, नेविगेट करने पर समाप्ति और गैलरी, खोज तथा लिंक से **स्थान खोलें**। |
| `tests/viewer.py` और `make test-visor` | EXIF दिशा, पॉइंटर की ओर ज़ूम, आगे-पीछे जाना, एनिमेटेड GIF, अलग-थलग फ़ॉर्मैट, लिंक, रद्दी, नाम बदलना, पूर्ण स्क्रीन और पूर्वावलोकन। |
| `tests/open.py` | निजी सत्र में परीक्षण संबंध, सटीक पथ और SHA-256 से सामग्री, रिक्त स्थान और शाब्दिक प्रतिशत चिह्न सहित। |

### खपत और प्रतिक्रिया मापना

[PCManFM, Thunar, Dolphin और rustyfiles के मुकाबले Faro](../rendimiento/comparativa.hi.md) · [Dolphin के साथ Faro 0.2.1 और 0.2.2 की तुलना](../rendimiento/historial.hi.md#एक-ही-कंप्यूटर-पर-faro-और-dolphin) · [Faro 0.2.1 और माइग्रेशन के माप](../rendimiento/historial.hi.md#faro-का-प्रदर्शन--12-दिसंबर-2026)।

स्पेनिश भाषा वाला Tesseract चाहिए। `make bench` हल्के क्लाइंट को मापता है। GTK और उसके GL/Vulkan रहित संस्करण से तुलना के लिए दोनों कंपाइल चलाएँ और छह दौरों का क्रम बदलते रहें।

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

अन्य फ़ाइल प्रबंधकों से तुलना के लिए `tests/bench_dolphin.py` फ़ोल्डर खोलना मापता है और `tests/bench_imagenes.py` 48 फ़ोटो के थंबनेल, Dolphin के मुकाबले या उन फ़ाइल प्रबंधकों के मुकाबले जिन्हें आप `--app Nombre=ruta` से बताएँ। `make infografias` `tools/infografias/datos.json` के आँकड़ों से `docs/infografias` के GIF दोबारा बनाता है; इसे `rsvg-convert` और `ffmpeg` चाहिए।

`tests/bench_copia_ventana.py` हर फ़ाइल प्रबंधक की विंडो से कॉपी मापता है, `tests/bench_uso.py` स्क्रॉल, टैब, पूर्वावलोकन, खोज और बदलते हुए फ़ोल्डर को, और `tests/bench_copia.py` `cp` और `gio` के मुकाबले कॉपी और रद्दी को। `tests/bench_rustyfiles.py` केवल rustyfiles के साथ खोलने और कॉपी की तुलना करता है। परिणाम और उन्हें दोहराने का तरीका [तुलना](../rendimiento/comparativa.hi.md#इसे-कैसे-दोहराएँ) में है।

हर प्रक्रिया Xvfb में नई प्रोफ़ाइल, वही 1170 × 744 की विंडो और 100 तथा 10,000 फ़ाइलों वाले अस्थायी फ़ोल्डर उपयोग करती है। स्टॉपवॉच पहला नाम दिखने के क्षण को उस क्षण से अलग करती है जब क्रम में लगे पहले दो नाम और सटीक कुल संख्या दिखती है। OCR से अंशांकन इस अंतराल के बाहर होता है। RSS मेमोरी और आनुपातिक PSS विंडो वाली प्रक्रिया के `/proc/PID/smaps_rollup` से आते हैं। अन्य फ़ाइल प्रबंधकों के मुकाबले उनकी शुरू की गई प्रक्रियाएँ भी जोड़ी जाती हैं, और जो सेवाएँ डेस्कटॉप पर पहले से चल रही होतीं, उन्हें स्टॉपवॉच से पहले शुरू किया जाता है ([विधि](../rendimiento/comparativa.hi.md))। परीक्षण सिस्टम के कैश को नहीं छेड़ता। परिणाम साझा लाइब्रेरी, विंडो के आकार और कंप्यूटर पर भार पर निर्भर करते हैं। Wayland डेस्कटॉप और ठंडी अवस्था में स्टोरेज से पढ़ने का मूल्यांकन अलग से होता है।

## कोड

- [visits.asm](../../src/light/visits.asm) घटनाएँ सहेजता है और [विज़िट](../../src/light/activity.inc) की गिनती बनाता है।
- [typeahead.inc](../../src/light/typeahead.inc) पहले से सामान्यीकृत नामों पर अगले मिलान पर जाता है।
- [shortcuts.asm](../../src/light/shortcuts.asm) मौजूदा फ़ाइलों को बदले बिना लिंक बनाता है।
- [marquee.inc](../../src/light/marquee.inc) आयताकार चयन की गणना और चित्रण करता है, किनारों पर पहुँचने पर स्क्रॉल और **Esc** से रद्द करने के साथ।
- [workspaces.inc](../../src/light/workspaces.inc) टैब और पैनलों का हर स्थान के मॉडल और दृश्य के साथ समन्वय करता है।
- [search.inc](../../src/light/search.inc) उप-फ़ोल्डरों को सूचीबद्ध करता है और हर मूल फ़ोल्डर की पहचान जाँचता है।
- [drop.inc](../../src/light/drop.inc), [drag_wl.asm](../../src/light/drag_wl.asm), [drag_x.asm](../../src/light/drag_x.asm) और [clipboard.asm](../../src/light/clipboard.asm) डेस्कटॉप के साथ फ़ाइलों का आदान-प्रदान करते हैं।
- [undo.asm](../../src/light/undo.asm) इतिहास सँभालता है और [transfer.asm](../../src/light/transfer.asm) प्रगति तथा टकराव दिखाता है।
- [appearance.asm](../../src/light/appearance.asm) रूप-रंग की सेटिंग बनाए रखता है।
- [i18n.asm](../../src/light/i18n.asm) भाषा चुनता है और इंटरफ़ेस के हर पाठ का अनुवाद उन तालिकाओं से करता है जिन्हें [tools/i18n](../../tools/i18n/) [i18n/](../../i18n/) से बनाता है।
- [main.asm](../../src/light/main.asm), [wayland.asm](../../src/light/wayland.asm) और [window.inc](../../src/light/window.inc) विंडो, बफ़र अदला-बदली और घटनाओं की डिलीवरी सँभालते हैं।
- [gallery.inc](../../src/light/gallery.inc) उप-फ़ोल्डरों की सीमा के साथ छवि गैलरी दिखाता है।
- [viewer.inc](../../src/light/viewer.inc) दर्शक को विंडो में जोड़ता है। [visor/](../../visor/src/) Rust में छवियाँ पढ़ता, स्केल करता और चित्रित करता है, और JPEG, RAW, Targa तथा PNM के थंबनेल डिकोड करता है।
- [paint.asm](../../src/light/paint.asm), [chrome.inc](../../src/light/chrome.inc), [pointer.inc](../../src/light/pointer.inc) और [views.asm](../../src/light/views.asm) फ़ाइल प्रबंधक बनाते हैं और फ़ोकस सँभालते हैं।
- [model.asm](../../src/light/model.asm) निर्देशिका को सूचीबद्ध करता और उस पर नज़र रखता है, Unicode फ़िल्टर संसाधित करता है और पहचान के आधार पर चयन बनाए रखता है।
- [nav_light.inc](../../src/light/nav_light.inc), [commands.inc](../../src/light/commands.inc), [editor.asm](../../src/light/editor.asm) और [menu.asm](../../src/light/menu.asm) नेविगेशन, क्रियाएँ, संपादन और मेनू लागू करते हैं।
- [inspector.asm](../../src/light/inspector.asm) और [preview.asm](../../src/light/preview.asm) विवरण, पाठ और थंबनेल दिखाते हैं।
- [actions.asm](../../src/light/actions.asm) वे कार्रवाइयाँ तैयार करता है जिन्हें [साझा इंजन](../../src/fs.asm) चलाता है।
- [sidebar.asm](../../src/light/sidebar.asm) और [favorites.asm](../../src/light/favorites.asm) शॉर्टकट, डिस्क और उपलब्ध जगह सँभालते हैं।
- [disks.c](../../src/light/disks.c) [संवाद](../../src/light/disk_dialog.c) और [डिस्क कार्रवाइयों](../../src/light/disk_ops.c) का समन्वय करता है। `GTask` UDisks2 से पूछता है और डिवाइस की पहचान तथा माउंट मोड जाँचता है। अनुमति Polkit सँभालता है।
- [assets/icons](../../assets/icons) और [assets/ui](../../assets/ui) में मूल आइकन हैं। पिछला GTK इंटरफ़ेस अपना [विवरण](../../assets/window.ui) और [शैली](../../assets/faro.css) बनाए रखता है।
