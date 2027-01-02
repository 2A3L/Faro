[English](comparativa.en.md) · [中文](comparativa.zh-CN.md) · [हिन्दी](comparativa.hi.md) · [Español](comparativa.md) · [العربية](comparativa.ar.md) · **Français** · [বাংলা](comparativa.bn.md) · [Português](comparativa.pt-BR.md) · [Русский](comparativa.ru.md) · [Bahasa Indonesia](comparativa.id.md)

# Faro 1.1.1 face à PCManFM, Thunar, Dolphin et rustyfiles · 2 janvier 2027

Les cinq explorateurs, sur la même machine, le même jour et avec la même méthode (chaque test indique ses campagnes) : des profils neufs et un serveur X virtuel (Xvfb) de 1440 × 960, sans compositeur ni GPU, avec des fenêtres de 1170 × 744. Les chiffres sont des médianes ; entre crochets, le minimum et le maximum des séries.

![Ouvrir un dossier de 10 000 fichiers](../infografias/apertura.gif)

- Machine : CachyOS x86-64, 20 fils d’exécution, noyau 6.18 LTS, SDL 3.4.20, Cairo 1.18.6, GdkPixbuf 2.44.8 avec glycin 2.2.6, FFmpeg 9.0.2 et bubblewrap 0.13.1. Disques : un SSD NVMe en ext4 et tmpfs.
- Faro 1.1.1 · SHA-256 `b0e1b8702aff18ca63ca9046d75778b4537c5d594480e5a55e4cf70e6d0e2f7a` · 5 348 496 octets. C’est la compilation locale de `make`, avec les symboles de débogage ; la version publiée est compilée à partir du même code source et livrée sans symboles (`strip`) : environ 4,3 Mo.
- PCManFM 1.4.0 (GTK 3, LXDE) · `0626f3bbde791c0e4b331416108c8f5b1d79fc08bd8352ffe5713e0ee71e2fff`.
- Thunar 4.20.10 (GTK 3, Xfce) avec tumbler 4.20.2 · `e8bd3f33d23d08dc8b5898dfaccec48ae1d3989d42fd139af9ab3383b6b0a231`.
- Dolphin 26.08.3 avec kio-extras 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`.
- [rustyfiles](https://github.com/gelenmedya/rustyfiles) 1.3.5 pour Linux x86-64 · AppImage `fd18258de50565f97e1404b0da839b9158c31ed64d4e78282a43f6ff250cd618` · exécutable qu’elle contient `a5cfbad26b84cf33f56e0c11a903888db4f16d08ac8c184e2a3d8e521849a7ed`.

## Là où Faro ne gagne pas

- **Copier depuis la fenêtre.** Dans les médianes de trois séries, avec des plages qui se chevauchent beaucoup, Faro a été le plus lent des cinq avec 150 fichiers de 22 MiB jusqu’à ce qu’ils soient sur le disque (40,7 s), et avec 10 000 petits fichiers il n’a devancé que rustyfiles. Faro assure chaque fichier avec `fsync` ; PCManFM, Thunar et Dolphin, non.
- **CPU par miniature.** Thunar (23 ms) et Dolphin (25 ms) ont consommé moins que Faro (27 ms).
- **Seconde visite des photos.** Faro n’enregistre pas de miniatures sur disque : 640 ms de CPU, contre 222 pour Dolphin, 264 pour Thunar et 341 pour rustyfiles.
- **Rechercher dans les sous-dossiers.** Ce test ne départage pas Faro et rustyfiles (230 et 232 ms, avec des plages qui se chevauchent) : environ 207 ms correspondent à l’attente et aux touches, et Faro parcourt déjà l’arborescence pendant cette attente. Dans une autre campagne du même jour, rustyfiles a été devant (231 contre 249 ms). De plus, Faro arrête la recherche à 100 000 entrées.
- **Dossier qui change.** rustyfiles et Dolphin ont consommé moins de CPU pendant les renommages, même si Dolphin n’affichait pas encore les nouveaux noms. PCManFM et Thunar ont affiché plus tôt un nouveau fichier.
- **Pg suiv.** Dolphin a répondu avant Faro (5,9 contre 8,5 ms de médiane, avec des plages qui se chevauchent).

## Comment on mesure

- **Groupe propre.** Chaque explorateur s’exécute dans son propre groupe de contrôle (`systemd-run --user --scope`) avec un bus D-Bus privé à l’intérieur. Le CPU et la mémoire incluent les processus qui se détachent de son arbre, comme les `kioworker` de Dolphin, et les services qu’il active : `tumblerd` et `xfconfd` dans Thunar, et les lecteurs `glycin` dans PCManFM et Thunar.
- **rustyfiles** est un binaire téléchargé : il n’a été exécuté que dans `bubblewrap`, sans réseau et sans bus D-Bus à sa portée. À l’intérieur, il voit `/usr` et `/etc` en lecture seule, son AppImage extraite, le dossier temporaire du test et le socket de Xvfb. Ses chiffres de mémoire incluent les deux processus de `bubblewrap`. Sans GPU, il dessine avec llvmpipe, qui lui coûte du temps, du CPU et de la mémoire : **ses chiffres ne valent pas pour un bureau avec GPU**.
- **Services de session.** Avant le chronomètre, le bus démarre ce qu’un bureau a déjà en marche : les portails et le bus d’accessibilité. Leur démarrage et leur mémoire ne sont pas comptés ; le CPU qu’ils consomment ensuite pour servir l’explorateur, si.
- **Mémoire.** PSS : la mémoire propre plus la part qui lui revient de la mémoire partagée. C’est la somme des processus vivants du groupe.
- **Profils.** Vue en icônes et miniatures des fichiers locaux sans limite de taille ; la taille des icônes est celle d’origine. Pour l’usage quotidien, on a désactivé dans le profil de Dolphin l’écran d’accueil de Plasma, qui s’ouvrait par-dessus la recherche ; dans les autres tests, il n’est pas apparu. La configuration se trouve dans `tests/bench_apps.py`.

## Ouvrir un dossier

Six séries par cellule avec `tests/bench_dolphin.py`, en alternant l’ordre. Ce sont des dossiers de fichiers texte vides dans un tmpfs. **Visible** est le temps jusqu’à l’affichage des deux premiers noms et du total de fichiers ; **CPU** est le temps processeur consommé jusqu’à cette image. La RSS est celle du processus de la fenêtre.

| Fichiers | Explorateur | Visible (ms) | CPU à l’ouverture (ms) | PSS du groupe (MiB) | RSS de la fenêtre (MiB) |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Faro | 49 [46–54] | 43 [39–46] | 18,4 | 37,3 |
| 100 | PCManFM | 107 [93–282] | 144 [122–161] | 41,0 | 51,5 |
| 100 | Thunar | 192 [170–295] | 221 [190–243] | 74,2 | 52,6 |
| 100 | Dolphin | 251 [214–612] | 222 [189–248] | 97,7 | 115,3 |
| 100 | rustyfiles | 326 [309–1363] | 436 [400–541] | 194,0 | 242,8 |
| 1 000 | Faro | 52 [49–161] | 47 [44–62] | 18,2 | 37,6 |
| 1 000 | PCManFM | 113 [99–1077] | 158 [142–179] | 41,7 | 52,5 |
| 1 000 | Thunar | 208 [175–380] | 260 [223–295] | 76,2 | 55,7 |
| 1 000 | Dolphin | 253 [226–712] | 252 [230–262] | 98,6 | 116,3 |
| 1 000 | rustyfiles | 363 [308–5048] | 457 [404–473] | 191,4 | 241,2 |
| 10 000 | Faro | 59 [48–410] | 60 [53–74] | 20,8 | 40,3 |
| 10 000 | PCManFM | 291 [284–329] | 343 [334–372] | 48,1 | 59,5 |
| 10 000 | Thunar | 488 [468–1107] | 609 [579–630] | 105,4 | 84,3 |
| 10 000 | Dolphin | 299 [287–3375] | 562 [554–594] | 108,2 | 125,3 |
| 10 000 | rustyfiles | 318 [305–1392] | 430 [414–516] | 195,1 | 245,1 |
| 100 000 | Faro | 134 [125–248] | 155 [142–169] | 47,0 | 66,2 |
| 100 000 | PCManFM | 2197 [2116–2470] | 2226 [2170–2355] | 121,6 | 132,7 |
| 100 000 | Thunar | 3777 [3640–4486] | 4196 [4150–4322] | 384,6 | 363,4 |
| 100 000 | Dolphin | 928 [881–3928] | 3756 [3691–3818] | 197,1 | 214,6 |
| 100 000 | rustyfiles | 331 [309–1114] | 542 [502–704] | 214,5 | 264,7 |

Les maximums isolés de **Visible** sont des séries ponctuelles très lentes ; la médiane les écarte. Avec 10 000 fichiers, Faro a affiché le dossier 4,9 fois plus vite que PCManFM, le suivant, avec 17 % de son CPU et 43 % de sa mémoire.

**Au repos**, pendant 1,5 s après l’ouverture, Faro a consommé au plus 1 ms de CPU. PCManFM et Dolphin, 0 ou 1 ms ; Thunar, 0 ms sauf une série à 33 ms ; rustyfiles, de 1 à 4 ms dans toutes.

## Miniatures de photos

Cinq séries par explorateur avec `tests/bench_imagenes.py`, en alternant l’ordre, plus une série de chauffe qui n’est pas comptée. Le dossier contient 48 JPEG de 4000 × 3000 (92 MiB), avec du bruit pour qu’ils pèsent comme des photos et sans miniature EXIF. **Complet** est le dernier changement de la fenêtre avant deux secondes sans changement. Le CPU est celui de toute la session jusque-là, démarrage inclus.

![Miniatures de 48 photos](../infografias/miniaturas.gif)

| Explorateur | Affichées | Complet (ms) | CPU (ms) | CPU par miniature | PSS du groupe (MiB) | Processus | CPU à la seconde visite (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Faro | 24 | 507 [506–507] | 654 [615–817] | 27 ms | 29,1 [26,8–33,1] | 1 | 640 |
| PCManFM | 48 | 5818 [5367–5957] | 5979 [5473–6132] | 125 ms | 42,8 [41,3–43,1] | 7 | 5547 |
| Thunar | 48 | 1024 [1007–1074] | 1092 [1060–1176] | 23 ms | 78,9 [78,5–79,0] | 12 | 264 |
| Dolphin | 48 | 611 [606–664] | 1190 [1132–1416] | 25 ms | 132,3 [131,7–132,7] | 8 | 222 |
| rustyfiles | 16 | 572 [552–586] | 1417 [1363–1481] | 89 ms | 184,2 [183,6–198,6] | 4 | 341 |

Chacun affiche un nombre différent de miniatures avec sa taille d’icône d’origine, si bien que **ni le temps ni la mémoire ne correspondent à un travail égal** ; c’est pourquoi on compare le CPU par miniature. Chez rustyfiles, ce chiffre supporte en plus son démarrage sans GPU réparti sur seulement 16 photos. La seconde visite rouvre le même profil et ne comporte qu’une série.

## Copier depuis la fenêtre

Trois séries avec `tests/bench_copia_ventana.py`, en alternant l’ordre. En ext4, sur le NVMe, avec la source dans le cache du système. Dans chaque explorateur, on copie un dossier avec **Ctrl + A**, **Ctrl + C**, **Ctrl + L** vers la destination et **Ctrl + V**. **Visible** va jusqu’à ce que tous les fichiers soient là avec leur nom et leur taille finals. **Sur disque** va jusqu’à ce qu’en plus un `sync` revienne. Faro fait un `fsync` de chaque fichier avant de le publier ; PCManFM, Thunar et Dolphin, non, si bien que leur chiffre visible laisse des données seulement en mémoire : **comparez la colonne « Sur disque »**. rustyfiles fait un `fsync` par fichier d’après son code (`crates/rf-linux/src/ops.rs`).

| Explorateur | 10 000 × 4 KiB : visible (s) | 10 000 × 4 KiB : sur disque (s) | 150 × 22 MiB : visible (s) | 150 × 22 MiB : sur disque (s) |
| --- | ---: | ---: | ---: | ---: |
| Faro | 3,8 [1,4–23,5] | 3,9 [1,4–23,5] | 36,2 [30,8–42,2] | 40,7 [31,4–70,0] |
| PCManFM | 0,3 [0,3–0,4] | 0,3 [0,3–0,4] | 0,7 [0,7–17,5] | 21,1 [16,9–38,9] |
| Thunar | 1,0 [1,0–1,3] | 1,1 [1,0–2,7] | 7,0 [2,0–9,8] | 30,7 [25,0–36,9] |
| Dolphin | 1,4 [1,4–1,7] | 1,4 [1,4–1,8] | 16,0 [15,3–18,7] | 32,7 [32,0–42,7] |
| rustyfiles | 6,7 [6,6–26,5] | 6,8 [6,6–26,5] | 36,2 [17,2–43,5] | 39,0 [17,2–51,2] |

Ce sont des médianes de seulement trois séries et les plages sont très larges. Avec les gros fichiers, celle de Faro sur disque chevauche celles des quatre autres, PCManFM compris ; avec les petits, celles de Thunar, Dolphin et rustyfiles. Elles ne suffisent pas à établir un classement. La machine avait une charge de 2,6 à 7,7. On a vérifié les noms et les tailles de tous les fichiers, et le contenu de trois par copie.

### Le moteur de copie face à `cp`

Campagne antérieure, sans fenêtre, avec `tests/bench_copia.py` et Faro 1.1.0 plus la copie avec des `fsync` groupés que publie la 1.1.1 (SHA-256 `8dbfe752637f81632e7705e5a3da70a3eb0195b69164ba35a8bfb39bc9eca0ba`). Médianes de trois séries. Ne comparez pas ses temps avec ceux du tableau précédent.

Avant de publier une copie, Faro assure chaque fichier sur le disque avec `fsync`. Jusqu’à la 1.1.0, il le faisait un par un ; désormais, il lance l’écriture et les assure par groupes de 32. `cp` n’assure rien, le comparable est donc `cp` suivi de `sync`.

| Cas, avec le moteur de copie sans fenêtre | Faro | `cp` | `cp` + `sync` |
| --- | ---: | ---: | ---: |
| 10 000 fichiers de 4 KiB dans un dossier | 1,6 s [1,6–1,8] | 0,15 s [0,14–0,22] | 0,21 s [0,18–0,24] |
| 150 fichiers de 22 MiB | 70,9 s [69,3–72,6] | 25,8 s [19,7–26,5] | 64,2 s [60,9–64,9] |
| Un fichier de 4 GiB | 68,3 s [67,6–76,5] | 70,2 s [52,2–88,0] | 85,1 s [71,6–101,3] |
| 20 dossiers de 1 000 fichiers à la corbeille | 0,05 s [0,03–0,06] | — | 0,06 s [0,05–0,07] avec `gio trash` |

Pour le fichier de 4 GiB et pour la corbeille, les plages se chevauchent : aucune différence n’est démontrée. L’amélioration vaut pour la copie de **dossiers**. Si vous sélectionnez beaucoup de fichiers isolés, chacun est publié séparément et attend son propre `fsync`.

## Usage quotidien

Cinq séries avec `tests/bench_uso.py`, en ext4, en trois campagnes le même jour : défilement, onglets et aperçu dans l’une ; la recherche dans une autre, et le dossier qui change dans une autre. Chaque temps va de la touche, envoyée sans la pause que xdotool ajoute par défaut, jusqu’au changement à l’écran. Pour la recherche, tous attendent 0,2 s entre le raccourci et le texte, et cette attente est incluse. Pour la recherche et pour le nouveau fichier, jusqu’à la première image dans laquelle l’OCR lit le nom. La durée de chaque image n’est pas mesurée.

| Test | Faro | PCManFM | Thunar | Dolphin | rustyfiles |
| --- | ---: | ---: | ---: | ---: | ---: |
| **Pg suiv** dans 10 000 fichiers (ms) | 8,5 [4,7–12,1] | 14,3 [4,2–28,5] | 13,9 [8,2–56,5] | 5,9 [4,2–9,9] | 21,0 [7,6–28,4] |
| Nouvel onglet sur 10 000 fichiers (ms) | 27 [22–38] | 184 [173–242] | 321 [307–407] | 130 [117–177] | 132 [96–150] ¹ |
| Mémoire avec 1 onglet (MiB) | 22,1 [20,9–22,3] | 49,7 [49,5–49,8] | 106,0 [106,0–106,5] | 113,6 [112,1–113,9] | 174,9 [158,5–196,3] |
| Mémoire avec 6 onglets (MiB) | 36,7 [35,6–36,9] | 67,9 [67,7–68,0] | 119,8 [119,3–119,8] | 131,4 [130,1–131,9] | 175,4 [158,8–197,0] ¹ |
| Aperçu d’un JPEG de 12 MP avec **Espace** (ms) | 78 [78–85] | n’en a pas ² | n’en a pas ² | n’en a pas ² | 280 [276–285] |
| Rechercher dans les sous-dossiers parmi 100 000 fichiers (ms) | 230 [218–235] ³ | 803 [753–1030] ⁴ | 483 [463–516] | 1745 [1486–42649] ⁶ | 232 [230–240] |
| 5 s avec 1 000 renommages par seconde : CPU (ms) | 602 [589–696] | 4887 [4870–4917] ⁵ | 1910 [1513–2234] | 518 [444–617] ⁵ | 273 [202–310] |
| Voir un nouveau fichier une seconde plus tard (ms) | 170 [162–224] | 25 [23–40] | 37 [35–46] | 746 [738–769] | 166 [162–170] |

1. rustyfiles ouvre **Dossier personnel** dans le nouvel onglet, et non le dossier courant : ni son temps ni sa mémoire avec six onglets ne sont comparables.
2. Dans PCManFM et Thunar, **Espace** ouvre le fichier avec l’application par défaut ; dans Dolphin, il active le mode de sélection.
3. **Faro arrête la recherche à 100 000 entrées** et signale que les résultats sont partiels. L’arborescence contient 100 000 fichiers dans 100 dossiers, et le fichier cherché est apparu avant la limite. Les autres n’ont signalé aucune limite.
4. PCManFM n’a pas de barre de recherche : on a saisi l’adresse `search://` de libfm dans la barre de chemin, et son temps inclut sa saisie.
5. Une seconde après les renommages, PCManFM et Dolphin affichaient encore les anciens noms. Dans une série de Thunar, on n’a eu le temps de faire que 4 326 renommages.
6. Dolphin a mis plus de 40 s dans une série de chacune des deux campagnes de recherche. Dans l’autre campagne, dont les médianes ne sont pas dans le tableau, Faro a mis 6,6 s et PCManFM 7,1 s dans une série. Le tableau utilise la campagne consacrée uniquement à la recherche. La charge à la fin des séries lentes était de 8,8 et 11,2.

## Bibliothèques et taille sur disque

Bibliothèques partagées chargées dans le processus de la fenêtre avec les 48 photos ouvertes ; celles de ses auxiliaires ne comptent pas. Pour les trois explorateurs du système, la taille installée est celle que déclare `pacman` pour les paquets indiqués, convertie en Mo et **sans leurs dépendances** (GTK, Qt, KDE) ; elle ne mesure donc pas ce que coûte l’installation de chacun à partir de zéro.

| Explorateur | Bibliothèques | Exécutable | Installé |
| --- | ---: | ---: | --- |
| Faro | 55 | 4,3 Mo | 4,3 Mo : l’exécutable avec `strip` |
| PCManFM | 84 | 0,27 Mo | 6,3 Mo : `pcmanfm`, `libfm` et `libfm-gtk3` |
| Thunar | 91 | 1,0 Mo | 11,1 Mo : `thunar` et `tumbler` |
| Dolphin | 273 | 1,5 Mo | 25,4 Mo : `dolphin` et `kio-extras` |
| rustyfiles | 64 | 103,9 Mo | 37,5 Mo l’AppImage (37 497 336 octets) ; 104 Mo extraite |

![Faro en chiffres](../infografias/resumen.gif)

## Windows

Il n’y a pas de chiffres de Faro sous Windows, car Faro ne fonctionne pas sous Windows : il est écrit pour Linux x86-64 et appelle directement son noyau. Sous WSL2, on mesurerait Linux dans une machine virtuelle, ce qui n’est pas comparable avec les explorateurs de Windows. rustyfiles publie ses chiffres sous Windows 11, qui utilise un autre moteur de copie ; ici, on n’a mesuré que sa version Linux.

## Limites

- Photos synthétiques sans miniature EXIF. Avec des photos d’appareil, d’autres explorateurs peuvent utiliser la miniature intégrée.
- Caches du système chauds. La lecture à froid d’un disque n’est pas mesurée.
- « Sur disque » utilise `sync`, qui vide tout ce qui est en attente sur la machine, pas seulement la copie : il supporte l’écriture d’autres programmes. Dans une série, Faro a fini de copier à 42,2 s et `sync` n’est revenu qu’à 70,0 s.
- Xvfb sans GPU ni compositeur. Sur un bureau Wayland, KWin ou un autre compositeur intervient.
- Pendant la campagne, d’autres processus étaient actifs sur la machine. Les séries alternent l’ordre ; les temps absolus peuvent varier d’une campagne à l’autre.
- PCManFM-Qt n’a pas été mesuré : sa bibliothèque `libfm-qt` n’a pas pu être téléchargée sans mettre à jour tout le système.
- Faro décode dans son propre processus les JPEG séquentiels comportant jusqu’à quatre balayages, en RGB ou en niveaux de gris. Les progressifs, les CMYK et les incomplets passent toujours par glycin, isolé.

## Comment le reproduire

Il faut Python 3, Pillow, Tesseract avec l’espagnol, Xvfb, xauth, xdotool, dbus-run-session, `gdbus`, `bubblewrap`, un gestionnaire de services utilisateur de systemd et les explorateurs.

```sh
make
# « --appimage-extract » exécute l’AppImage téléchargée : faites-le dans bubblewrap et sans réseau.
# rf-in contient uniquement l’AppImage. C’est ainsi qu’elle a été extraite pour cette mesure.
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

`bench_copia_ventana.py`, `bench_uso.py` et `bench_copia.py` écrivent dans `~/.cache` et ont besoin d’environ 10 GiB libres.

Il existe aussi un profil pour PCManFM-Qt (`--app PCManFM-Qt=/usr/bin/pcmanfm-qt`), pas encore testé. Les captures montrent les disques de la machine dans le volet latéral : vérifiez-les avant de les partager.

Les infographies sont produites à partir de `tools/infografias/datos.json` avec `make infografias`, qui nécessite `rsvg-convert` et `ffmpeg`. Les chiffres sont copiés des médianes de la campagne et les conclusions sont rédigées à partir d’eux. `generar.py` dessine les SVG et `animar.py` les anime : il fait croître les barres, fait défiler les nombres et laisse la dernière image identique au SVG.
