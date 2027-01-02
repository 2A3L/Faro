[English](README.en.md) · [中文](README.zh-CN.md) · [हिन्दी](README.hi.md) · [Español](../../README.md) · [العربية](README.ar.md) · **Français** · [বাংলা](README.bn.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · [Bahasa Indonesia](README.id.md)

# Faro 1.1.1

Explorateur de fichiers pour Linux x86-64, écrit en assembleur NASM, avec la gestion des disques en C et une visionneuse d’images en Rust dans le même exécutable. Il ouvre un dossier de 10 000 fichiers en environ 60 ms et occupe quelque 20 MiB de mémoire. Il propose des onglets, un double volet, une galerie d’images avec les sous-dossiers, une visionneuse intégrée, la recherche dans les sous-dossiers et l’annulation.

L’interface, le « client léger », utilise SDL3 pour la fenêtre et les entrées, Cairo pour le dessin et Pango pour le texte. Elle fonctionne sous Wayland natif, par mémoire partagée, et sous X11 avec une surface CPU. GIO se charge des associations de fichiers, des volumes et de la corbeille.

![Faro en chiffres : exécutable de 4,3 Mo, ouvre 10 000 fichiers en 59 ms, lit plus de 20 formats d’image et charge 55 bibliothèques, contre 64 pour rustyfiles, 84 pour PCManFM, 91 pour Thunar et 273 pour Dolphin](../infografias/resumen.gif)

**Contenu :** [Pourquoi Faro](#pourquoi-faro) · [Ce que vous pouvez faire](#ce-que-vous-pouvez-faire) · [Formats](#formats) · [Consommation mesurée](#consommation-mesurée) · [Compiler et installer](#compiler-et-installer) · [Documentation](#documentation)

## Pourquoi Faro

- **Il ouvre les dossiers vite et consomme peu de mémoire.** Avec 10 000 fichiers, il a affiché le contenu en 59 ms, 4,9 fois plus vite que PCManFM, le suivant des cinq explorateurs mesurés, et a occupé 21 MiB, moins de la moitié de PCManFM. Les chiffres sont [plus bas](#consommation-mesurée).
- **Il crée des miniatures avec peu de mémoire.** Chaque miniature d’une photo de 12 mégapixels coûte 27 ms de CPU, un peu plus que dans Thunar (23 ms) et Dolphin (25 ms) ; PCManFM dépense 125 ms et rustyfiles, sans GPU, 89 ms. Avec ses 24 miniatures à l’écran, Faro occupe 29 MiB dans un seul processus ; les autres, avec 16 ou 48, de 43 à 184 MiB. Les JPEG sont décodés directement en taille réduite, sans passer par la photo entière.
- **Les images se voient dans l’explorateur.** Il a une visionneuse et une [galerie](../guia/guia.fr.md#galerie-dimages) qui réunit aussi les photos des sous-dossiers. Vous pouvez supprimer, copier ou renommer sans les quitter. Il lit plus de 20 formats d’image, RAW d’appareil photo compris. Consultez le [tableau des formats](#formats).
- **Il isole les lecteurs des formats les plus risqués.** PDF, vidéo, SVG, AVIF, HEIC, JPEG XL, PSD et JPEG 2000 s’ouvrent avec `ffmpeg` ou `pdftoppm` dans `bubblewrap`, un environnement isolé du reste du système. Ils n’y ont pas de réseau, ne reçoivent que le fichier et travaillent avec des limites de mémoire, de CPU et de temps. Le reste est lu par du code Rust avec des plafonds de taille.
- **Il n’écrase pas vos fichiers.** Une copie ne remplace jamais un fichier qui existe déjà. L’annulation vérifie que l’élément est toujours le même avant d’y toucher. La corbeille demande confirmation. Consultez [Protection des données](../guia/guia.fr.md#protection-des-données-et-limites).
- **C’est un seul exécutable de 4,3 Mo** qui n’a besoin ni de GTK, ni de Qt, ni des bibliothèques de KDE. Une fois ouvert, il a chargé 55 bibliothèques partagées, contre 64 pour rustyfiles, 84 pour PCManFM, 91 pour Thunar et 273 pour Dolphin.
- **Rien ne sort de votre ordinateur.** Il ne contient ni code réseau, ni télémétrie, ni comptes. L’historique des [visites](../guia/guia.fr.md#visites) est enregistré dans votre dossier personnel et vous pouvez le suspendre ou l’effacer.

**Limitations.** Il ne fonctionne que sous Linux x86-64. Il n’expose pas ses éléments d’interface aux lecteurs d’écran (AT-SPI) ; pour eux, une [interface GTK](../desarrollo/desarrollo.fr.md#compatibilité) séparée est conservée. Il ne parcourt ni les ressources réseau (SMB, SFTP) ni l’intérieur des fichiers compressés. Il n’enregistre pas de miniatures sur le disque. **Ouvrir un terminal ici** utilise Konsole.

## Ce que vous pouvez faire

- Naviguer avec des onglets (jusqu’à huit) et diviser chacun en deux volets pour copier entre dossiers. Consultez [Travailler avec deux dossiers](../guia/guia.fr.md#travailler-avec-deux-dossiers).
- Voir les photos dans la [visionneuse](../guia/guia.fr.md#voir-les-images), avec zoom, rotation et plein écran, ou toutes ensemble dans la [galerie](../guia/guia.fr.md#galerie-dimages), avec une limite de sous-dossiers.
- Filtrer le dossier ou [rechercher dans les sous-dossiers](../guia/guia.fr.md#rechercher-et-personnaliser) sans distinguer les majuscules ni les accents, et sauter à un fichier en tapant son initiale.
- Copier, déplacer, renommer et mettre à la corbeille, avec progression, annulation en cours et [annulation après coup](../guia/guia.fr.md#transferts-et-annulation). Échanger des fichiers avec d’autres applications par glisser-déposer et presse-papiers.
- Consulter où vous passez votre temps dans [Visites](../guia/guia.fr.md#visites) et [Récents](../guia/guia.fr.md#visites), enregistrer des [raccourcis](../guia/guia.fr.md#raccourcis) et des favoris, et [monter, démonter et réparer les disques](../guia/guia.fr.md#disques) depuis **Ordinateur**.
- Choisir le thème clair ou sombre, quatre couleurs d’accent, trois densités et cinq tailles d’icônes. Tout se commande aussi au [clavier](../guia/guia.fr.md#clavier-et-souris).
- Utiliser Faro dans l’une des dix [langues](../guia/guia.fr.md#langues) les plus parlées du monde. Il démarre dans la langue du système, que l’on peut changer depuis le menu.

## Formats

| Format | Dans la visionneuse de Faro | Miniature dans le dossier |
| --- | --- | --- |
| JPEG | Rust | Rust, décodée directement en taille réduite (de 1/2 à 1/8) |
| PNG, WebP | Rust, y compris WebP animé | GdkPixbuf, WebP statique seulement |
| GIF animé, BMP, TIFF, ICO | Rust | FFmpeg isolé |
| QOI, DDS (DXT1, DXT3 et DXT5), HDR, OpenEXR | Rust. HDR et OpenEXR sont écrêtés à la plage visible, en sRGB | FFmpeg isolé |
| PNM : PBM, PGM, PPM et PAM | Rust | FFmpeg isolé ; les `.pnm`, Rust |
| Targa | Rust | Rust |
| RAW d’appareil photo : DNG, CR2, CR3, NEF, ARW, RAF, ORF, RW2, PEF et 17 extensions de plus | L’aperçu JPEG qu’enregistre l’appareil, lu en Rust. Faro ne développe pas les données brutes du capteur | Le plus petit aperçu qui remplit la case, lu en Rust |
| SVG, SVGZ | librsvg dans FFmpeg isolé, à 2048 px, avec les polices du système | De même, à 256 px |
| AVIF, HEIC, HEIF, JPEG XL, PSD, JPEG 2000 | FFmpeg isolé | FFmpeg isolé |
| PDF | Application du système | Première page, avec `pdftoppm` isolé |
| Vidéo : MP4, MOV, M4V, 3GP, MKV, WebM, AVI, OGV, MPEG, MTS, M2TS, FLV et WMV | Application du système | Première image, avec FFmpeg isolé |
| Texte | Application du système | Extrait de 12 lignes dans **Détails** |

« Isolé » signifie dans `bubblewrap`, sans réseau et avec des limites de ressources. Si un fichier dépasse les limites de taille de la [visionneuse](../guia/guia.fr.md#voir-les-images) ou des [miniatures](../guia/guia.fr.md#protection-des-données-et-limites), si aucune isolation n’est disponible ou s’il manque le lecteur, l’icône du type de fichier est affichée. La visionneuse ne modifie pas les images.

## Consommation mesurée

![Ouvrir un dossier de 10 000 fichiers : Faro met 59 ms, PCManFM 291 ms, Dolphin 299 ms, rustyfiles 318 ms et Thunar 488 ms](../infografias/apertura.gif)

Faro 1.1.1, PCManFM 1.4.0, Thunar 4.20.10, Dolphin 26.08.3 et rustyfiles 1.3.5 ont été mesurés sur la même machine le 2 janvier 2027, en une seule campagne, sur un serveur X virtuel (Xvfb) sans GPU, avec des profils neufs et une fenêtre de 1170 × 744. L’absence de GPU pénalise rustyfiles. Les chiffres sont des médianes de six séries pour l’ouverture des dossiers et de cinq pour les miniatures. Chaque explorateur s’exécute dans son propre groupe de processus, et tout ce qui démarre pour lui est compté, comme les `kioworker` de Dolphin ou le `tumblerd` de Thunar.

Faro ne gagne pas sur tout : **en copiant depuis la fenêtre, il a eu la plus mauvaise médiane des cinq avec les gros fichiers** et n’a devancé que rustyfiles avec 10 000 petits (Faro assure chaque fichier sur le disque ; PCManFM, Thunar et Dolphin, non). Ce sont des médianes de trois séries avec des plages qui se chevauchent, y compris avec PCManFM pour les gros fichiers. La méthode, les plages et les autres tests sont dans [docs/rendimiento/comparativa.fr.md](../rendimiento/comparativa.fr.md).

![Miniatures de 48 photos : CPU par miniature, Thunar 23 ms, Dolphin 25 ms, Faro 27 ms, rustyfiles 89 ms et PCManFM 125 ms ; Faro occupe 29,1 MiB dans un processus](../infografias/miniaturas.gif)

## Compiler et installer

Sur CachyOS et Arch, il faut NASM, Make, GCC, Rust ≥ 1.85 avec Cargo, pkgconf, SDL3 ≥ 3.2, wayland-client ≥ 1.24, libX11, Cairo, Pango, GLib/GIO ≥ 2.72, SQLite ≥ 3.38 et GdkPixbuf. La commande `rsvg-convert` de librsvg convertit les icônes en PNG à la compilation. L’exécutable embarque les ressources. La première compilation télécharge les bibliothèques Rust fixées dans `visor/Cargo.lock`. Python génère les catalogues de langues et exécute les tests. Pour déposer dans des sous-dossiers et agir sur les descendants d’une recherche, on utilise `openat2`. Si le noyau ne permet pas la résolution restreinte, l’opération est refusée.

```sh
make -j
./build/faro .
make install
```

Le menu des disques utilise UDisks2 et l’agent d’autorisation Polkit du bureau. La vérification et la réparation de NTFS nécessitent les outils `ntfs-3g`.
Pour les miniatures et la visionneuse des formats isolés, il faut `bubblewrap` et `ffmpeg` avec librsvg ; pour les PDF, `pdftoppm` de Poppler. Sans eux, ces fichiers s’affichent avec leur icône et la visionneuse avertit qu’elle ne peut pas les ouvrir.

L’installation par utilisateur remplace l’exécutable `~/.local/bin/faro` et met à jour l’entrée de menu et son icône. Elle ne modifie ni l’application par défaut ni le fichier des favoris. Si des fenêtres étaient ouvertes, lancez-en une autre pour utiliser le nouvel exécutable. `make uninstall` retire les trois fichiers installés et conserve les favoris.

Pour que les autres applications KDE ouvrent les dossiers avec Faro et utilisent son sélecteur de fichiers, consultez l’[intégration à KDE](../desarrollo/desarrollo.fr.md#intégration-de-faro-au-bureau-kde).

## Documentation

- [Guide d’utilisation](../guia/guia.fr.md) : ouvrir, voir des images, onglets et volets, raccourcis clavier, langues et protection des données.
- [Développement](../desarrollo/desarrollo.fr.md) : l’interface GTK, l’intégration à KDE, les tests, comment mesurer et un plan du code.
- [Faro face à PCManFM, Thunar, Dolphin et rustyfiles](../rendimiento/comparativa.fr.md) : versions, méthode, chiffres avec leur étendue, limites de la comparaison et comment la reproduire.
- [Mesures antérieures](../rendimiento/historial.fr.md) : Faro 0.2.x face à Dolphin, face à la variante GTK de Faro et pendant la migration vers SDL3.
- [Changements](../changelog/CHANGELOG.fr.md) : ce qu’apporte chaque version.
- [Infographies](../infografias/) : les GIF de ce document. `make infografias` les régénère avec [tools/infografias](../../tools/infografias/) à partir de `datos.json`.
- Dans Faro, **F1** ouvre le guide des raccourcis, avec une page pour la visionneuse et la galerie.
