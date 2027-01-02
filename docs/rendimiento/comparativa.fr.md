[English](comparativa.en.md) · [中文](comparativa.zh-CN.md) · [हिन्दी](comparativa.hi.md) · [Español](comparativa.md) · [العربية](comparativa.ar.md) · **Français** · [বাংলা](comparativa.bn.md) · [Português](comparativa.pt-BR.md) · [Русский](comparativa.ru.md) · [Bahasa Indonesia](comparativa.id.md)

# Faro 1.0 face à d’autres explorateurs · 31 décembre 2026

Deux tests sur la même machine, avec des profils neufs et sur un serveur X virtuel (Xvfb) de 1440 × 960, sans compositeur. Les fenêtres mesurent 1170 × 744. Les chiffres sont des médianes ; entre crochets, le minimum et le maximum des séries.

![Ouvrir un dossier de 10 000 fichiers](../infografias/apertura.gif)

- Machine : CachyOS x86-64, noyau 6.18 LTS, SDL 3.4.20, Cairo 1.18.6, GdkPixbuf 2.44.8 avec glycin 2.2.6, FFmpeg 9.0.2 et bubblewrap 0.13.1.
- Faro 1.0 en développement, sur `8ee60c5` · SHA-256 `53e6e4b560ac96df74f49757b0259a9ee64a002c5d1a4a03967396e2116c45f2` · 4 891 392 octets.
- PCManFM 1.4.0 (GTK 3, LXDE) · `0626f3bbde791c0e4b331416108c8f5b1d79fc08bd8352ffe5713e0ee71e2fff`.
- Thunar 4.20.10 (GTK 3, Xfce) avec tumbler 4.20.2 · `e8bd3f33d23d08dc8b5898dfaccec48ae1d3989d42fd139af9ab3383b6b0a231`.
- Dolphin 26.08.3 avec kio-extras 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`.

## Comment on mesure

- **Groupe propre.** Chaque explorateur s’exécute dans son propre groupe de contrôle (`systemd-run --user --scope`) avec un bus D-Bus privé à l’intérieur. Le CPU et la mémoire incluent les processus qui se détachent de son arbre, comme les `kioworker` de Dolphin, qui restent rattachés à init, et les services que l’explorateur active : `tumblerd` et `xfconfd` dans Thunar, et les lecteurs `glycin` de GdkPixbuf, isolés avec `bwrap`, dans PCManFM et Thunar.
- **Services de session.** Avant le chronomètre, le bus démarre ce qu’un bureau a déjà en marche : les portails et le bus d’accessibilité. Leur démarrage et leur mémoire ne sont pas comptés ; le CPU qu’ils consomment ensuite pour servir l’explorateur, si.
- **Mémoire.** PSS : la mémoire propre plus la part qui lui revient de la mémoire partagée avec d’autres programmes. C’est la somme des processus vivants du groupe.
- **Profils.** Vue en icônes et miniatures des fichiers locaux sans limite de taille. PCManFM est livré avec une limite de 2 MiB, juste au-dessus de ces photos, et Thunar délègue à `tumbler`, dont on retire aussi la limite. La taille des icônes est celle d’origine de chacun. La configuration se trouve dans `tests/bench_apps.py`.

## Ouvrir un dossier

Six séries par ligne avec `tests/bench_dolphin.py`, en alternant l’ordre. Ce sont des dossiers de fichiers texte vides dans un tmpfs. **Visible** est le temps jusqu’à l’affichage des deux premiers noms et du total de fichiers ; **CPU** est le temps processeur consommé jusqu’à cette image. La RSS est celle du processus de la fenêtre, avec la mémoire partagée entière.

| Fichiers | Explorateur | Visible (ms) | CPU à l’ouverture (ms) | PSS du groupe (MiB) | RSS de la fenêtre (MiB) |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Faro 1.0 | 54 [47–69] | 43 [41–53] | 16,0 | 37,1 |
| 100 | PCManFM | 139 [102–207] | 158 [143–162] | 38,5 | 51,7 |
| 100 | Thunar | 206 [194–211] | 239 [234–266] | 70,5 | 52,8 |
| 100 | Dolphin | 392 [236–644] | 238 [208–263] | 88,6 | 115,2 |
| 10 000 | Faro 1.0 | 73 [57–104] | 66 [61–70] | 19,0 | 40,0 |
| 10 000 | PCManFM | 322 [300–366] | 372 [362–393] | 46,5 | 59,7 |
| 10 000 | Thunar | 510 [493–675] | 652 [627–679] | 102,2 | 84,4 |
| 10 000 | Dolphin | 420 [310–883] | 597 [592–672] | 98,5 | 125,0 |

La PSS a à peine varié d’une série à l’autre : moins de 0,5 MiB sur chaque ligne. Avec 10 000 fichiers, Faro a affiché le dossier 4,4 fois plus vite que PCManFM, le suivant, avec 18 % de son CPU et 41 % de sa mémoire. PCManFM et Thunar lancent des lecteurs `glycin` même si le dossier ne contient que du texte : ils chargent ainsi leurs icônes SVG.

**Au repos**, pendant 1,5 s après l’ouverture, Faro a consommé 1 ms de CPU dans 10 des 12 séries. PCManFM et Thunar ont consommé 0 ms dans toutes, et Dolphin 1 ms dans deux. Faro se réveille périodiquement même s’il n’y a pas de travail.

## Miniatures de photos

Cinq séries par explorateur avec `tests/bench_imagenes.py`, en alternant l’ordre, plus une série de chauffe qui n’est pas comptée. Le dossier contient 48 JPEG de 4000 × 3000 (92 MiB au total), avec du bruit pour qu’ils pèsent comme des photos et sans miniature EXIF. **Complet** est le dernier changement de la fenêtre avant deux secondes sans changement, les miniatures étant affichées. Les changements de 600 pixels ou moins, comme un curseur qui clignote, ne comptent pas.

![Miniatures de 48 photos](../infografias/miniaturas.gif)

| Explorateur | Affichées | Complet (ms) | CPU (ms) | CPU par miniature | PSS du groupe (MiB) | Processus |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Faro 1.0 | 24 | 507 [506–548] | 675 [639–690] | 28 ms | 26,5 [25,5–28,9] | 1 |
| PCManFM | 48 | 5946 [5786–6120] | 5986 [5875–6241] | 125 ms | 39,8 [39,1–40,3] | 7 |
| Thunar | 48 | 1195 [1141–1761] | 1232 [1176–1742] | 26 ms | 74,3 [71,9–75,0] | 12 |
| Dolphin | 48 | 1131 [1111–1402] | 1403 [1267–1488] | 29 ms | 118,7 [113,2–122,8] | 8 |

Avec leur taille d’icône d’origine, les autres affichent deux fois plus de miniatures que Faro ; dans Thunar, la dernière rangée est coupée par le bord. C’est pourquoi on compare le CPU par miniature. Thunar a consommé 2 ms de moins que Faro et Dolphin 1 ms de plus. PCManFM, qui décode chaque photo en entier avec `glycin`, a consommé 4,4 fois plus. Faro a occupé le moins de mémoire du groupe, en un seul processus, mais avec deux fois moins de miniatures affichées : cette comparaison ne se fait pas à nombre égal. Seul le processus principal de Thunar (25,2 MiB) a occupé un peu moins que Faro (26,5 MiB). Leurs processus :

- PCManFM : `pcmanfm` et des lecteurs `glycin` dans `bwrap`.
- Thunar : `thunar`, `tumblerd`, `xfconfd` et des lecteurs `glycin` dans `bwrap`.
- Dolphin : `dolphin` et sept `kioworker`.

Avec la méthode précédente, la version de Faro antérieure à ces changements (`8ee60c5`) consommait 90 ms par miniature, parce qu’elle remettait la photo entière à glycin.

**Seconde visite.** À la réouverture avec le même profil, Dolphin et Thunar ont lu les miniatures depuis leur cache sur disque : 351 et 373 ms de CPU. PCManFM a de nouveau consommé 6045 ms. Faro n’enregistre pas de miniatures sur disque et a consommé 708 ms.

![Faro en chiffres](../infografias/resumen.gif)

## Limites

- Photos synthétiques sans miniature EXIF. Avec des photos d’appareil, d’autres explorateurs peuvent utiliser la miniature intégrée.
- Caches du système chauds et fichiers dans un tmpfs : la lecture à froid d’un disque n’est pas mesurée.
- Xvfb sans GPU ni compositeur. Sur un bureau Wayland, KWin ou un autre compositeur intervient.
- Pendant la campagne, d’autres processus étaient actifs sur la machine, qui compte 20 fils d’exécution. Les séries alternent l’ordre des explorateurs ; les temps absolus peuvent varier d’une campagne à l’autre, et les chiffres ne sont comparables qu’au sein d’une même campagne.
- PCManFM-Qt n’a pas été mesuré : sa bibliothèque `libfm-qt` n’a pas pu être téléchargée sans mettre à jour tout le système.
- Faro 1.0 décode dans son propre processus les JPEG séquentiels comportant jusqu’à quatre balayages, en RGB ou en niveaux de gris. Les progressifs, les CMYK et les incomplets passent toujours par glycin, isolé.

## Comment le reproduire

Il faut Python 3, Pillow, Tesseract avec l’espagnol, Xvfb, xauth, xdotool, dbus-run-session, `gdbus`, un gestionnaire de services utilisateur de systemd et les explorateurs.

```sh
make
apps="--app Dolphin=/usr/bin/dolphin --app PCManFM=/usr/bin/pcmanfm --app Thunar=/usr/bin/thunar"
python3 -B tests/bench_dolphin.py build/faro $apps --rondas 6
python3 -B tests/bench_imagenes.py build/faro $apps --rondas 5
```

Il existe aussi un profil pour PCManFM-Qt (`--app PCManFM-Qt=/usr/bin/pcmanfm-qt`), pas encore testé. Les captures se trouvent dans `faro-bench-listado` et `faro-bench-imagenes`, à l’intérieur du répertoire temporaire du système, ou à l’endroit indiqué par `--capturas`. Elles montrent les disques de la machine dans le volet latéral : vérifiez-les avant de les partager.

Les infographies sont produites à partir de `tools/infografias/datos.json` avec `make infografias`, qui nécessite `rsvg-convert` et `ffmpeg`. Les chiffres sont copiés des médianes de la campagne et les conclusions sont rédigées à partir d’eux. `generar.py` dessine les SVG et `animar.py` les anime : il fait croître les barres, fait défiler les nombres et laisse la dernière image identique au SVG.
