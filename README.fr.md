[English](README.en.md) · [中文](README.zh-CN.md) · [हिन्दी](README.hi.md) · [Español](README.md) · [العربية](README.ar.md) · **Français** · [বাংলা](README.bn.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · [Bahasa Indonesia](README.id.md)

# Faro 1.0.1

Explorateur de fichiers pour Linux x86-64, écrit en assembleur NASM, avec une visionneuse d’images en Rust dans le même exécutable. Il ouvre un dossier de 10 000 fichiers en environ 70 ms et occupe quelque 20 MiB de mémoire. Il propose des onglets, un double volet, une galerie d’images avec les sous-dossiers, une visionneuse intégrée, la recherche dans les sous-dossiers et l’annulation.

L’interface, le « client léger », utilise SDL3 pour la fenêtre et les entrées, Cairo pour le dessin et Pango pour le texte. Elle fonctionne sous Wayland natif, par mémoire partagée, et sous X11 avec une surface CPU. GIO se charge des associations de fichiers, des volumes et de la corbeille.

![Faro en chiffres : exécutable de 4,9 Mo, ouvre 10 000 fichiers en 73 ms, lit plus de 20 formats d’image et charge 55 bibliothèques, contre 84 pour PCManFM, 91 pour Thunar et 273 pour Dolphin](docs/infografias/resumen.gif)

**Contenu :** [Pourquoi Faro](#pourquoi-faro) · [Ce que vous pouvez faire](#ce-que-vous-pouvez-faire) · [Formats](#formats) · [Consommation mesurée](#consommation-mesurée) · [Ouvrir](#ouvrir) · [Clavier et souris](#clavier-et-souris) · [Rechercher et personnaliser](#rechercher-et-personnaliser) · [Langues](#langues) · [Transferts et annulation](#transferts-et-annulation) · [Protection des données](#protection-des-données-et-limites) · [Compiler et installer](#compiler-et-installer) · [Tests](#tests) · [Documentation](#documentation) · [Code](#code)

## Pourquoi Faro

- **Il ouvre les dossiers vite et consomme peu de mémoire.** Avec 10 000 fichiers, il a affiché le contenu en 73 ms, 4,4 fois plus vite que PCManFM, le suivant des quatre explorateurs mesurés, et a occupé 19 MiB, moins de la moitié de PCManFM. Les chiffres sont [plus bas](#consommation-mesurée).
- **Il crée des miniatures sans gaspillage.** Chaque miniature d’une photo de 12 mégapixels coûte 28 ms de CPU, à peu près comme Thunar (26 ms) et Dolphin (29 ms) ; PCManFM dépense 125 ms. Avec ses 24 miniatures à l’écran, Faro occupe 26,5 MiB dans un seul processus ; les autres, avec 48, de 40 à 119 MiB. Les JPEG sont décodés directement en taille réduite, sans passer par la photo entière.
- **Les images se voient dans l’explorateur.** Il a une visionneuse et une [galerie](#galerie-dimages) qui réunit aussi les photos des sous-dossiers. Vous pouvez supprimer, copier ou renommer sans les quitter. Il lit plus de 20 formats d’image, RAW d’appareil photo compris. Consultez le [tableau des formats](#formats).
- **Il isole les lecteurs des formats les plus risqués.** PDF, vidéo, SVG, AVIF, HEIC, JPEG XL, PSD et JPEG 2000 s’ouvrent avec `ffmpeg` ou `pdftoppm` dans `bubblewrap`, un environnement isolé du reste du système. Ils n’y ont pas de réseau, ne reçoivent que le fichier et travaillent avec des limites de mémoire, de CPU et de temps. Le reste est lu par du code Rust avec des plafonds de taille.
- **Il n’écrase pas vos fichiers.** Une copie ne remplace jamais un fichier qui existe déjà. L’annulation vérifie que l’élément est toujours le même avant d’y toucher. La corbeille demande confirmation. Consultez [Protection des données](#protection-des-données-et-limites).
- **C’est un seul exécutable de 4,9 Mo** qui n’a besoin ni de GTK, ni de Qt, ni des bibliothèques de KDE. Une fois ouvert, il a chargé 55 bibliothèques partagées, contre 84 pour PCManFM, 91 pour Thunar et 273 pour Dolphin.
- **Rien ne sort de votre ordinateur.** Il ne contient ni code réseau, ni télémétrie, ni comptes. L’historique des [visites](#visites) est enregistré dans votre dossier personnel et vous pouvez le suspendre ou l’effacer.

**Limitations.** Il ne fonctionne que sous Linux x86-64. Il n’expose pas ses éléments d’interface aux lecteurs d’écran (AT-SPI) ; pour eux, une [interface GTK](#compatibilité) séparée est conservée. Il ne parcourt ni les ressources réseau (SMB, SFTP) ni l’intérieur des fichiers compressés. Il n’enregistre pas de miniatures sur le disque. **Ouvrir un terminal ici** utilise Konsole.

## Ce que vous pouvez faire

- Naviguer avec des onglets (jusqu’à huit) et diviser chacun en deux volets pour copier entre dossiers. Consultez [Travailler avec deux dossiers](#travailler-avec-deux-dossiers).
- Voir les photos dans la [visionneuse](#voir-les-images), avec zoom, rotation et plein écran, ou toutes ensemble dans la [galerie](#galerie-dimages), avec une limite de sous-dossiers.
- Filtrer le dossier ou [rechercher dans les sous-dossiers](#rechercher-et-personnaliser) sans distinguer les majuscules ni les accents, et sauter à un fichier en tapant son initiale.
- Copier, déplacer, renommer et mettre à la corbeille, avec progression, annulation en cours et [annulation après coup](#transferts-et-annulation). Échanger des fichiers avec d’autres applications par glisser-déposer et presse-papiers.
- Consulter où vous passez votre temps dans [Visites](#visites) et [Récents](#visites), enregistrer des [raccourcis](#raccourcis) et des favoris, et monter des disques depuis **Ordinateur**.
- Choisir le thème clair ou sombre, quatre couleurs d’accent, trois densités et cinq tailles d’icônes. Tout se commande aussi au [clavier](#clavier-et-souris).
- Utiliser Faro dans l’une des dix [langues](#langues) les plus parlées du monde. Il démarre dans la langue du système, que l’on peut changer depuis le menu.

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

« Isolé » signifie dans `bubblewrap`, sans réseau et avec des limites de ressources. La visionneuse accepte des fichiers jusqu’à 256 MiB et 100 mégapixels. Les miniatures, jusqu’à 24 MiB et 36 mégapixels ; des RAW, seuls les 32 premiers MiB sont lus. Hors de ces limites, sans isolation disponible ou sans le lecteur installé, l’icône du type de fichier est affichée. La visionneuse ne modifie pas les images.

## Consommation mesurée

![Ouvrir un dossier de 10 000 fichiers : Faro met 73 ms, PCManFM 322 ms, Dolphin 420 ms et Thunar 510 ms](docs/infografias/apertura.gif)

Faro 1.0, PCManFM 1.4.0, Thunar 4.20.10 et Dolphin 26.08.3 ont été mesurés sur la même machine le 31 décembre 2026, sur un serveur X virtuel (Xvfb), avec des profils neufs et une fenêtre de 1170 × 744. Les chiffres sont des médianes de six séries pour l’ouverture des dossiers et de cinq pour les miniatures. Chaque explorateur s’exécute dans son propre groupe de processus, et tout ce qui démarre pour lui est compté, comme les `kioworker` de Dolphin ou le `tumblerd` de Thunar. La méthode complète et l’étendue de chaque série sont dans [docs/comparativa.fr.md](docs/comparativa.fr.md).

**Ouvrir un dossier.** On mesure le temps jusqu’à l’affichage des deux premiers noms et du total de fichiers, ainsi que le CPU dépensé jusqu’à ce moment. La mémoire est la PSS de tous ses processus : la mémoire propre plus la part qui lui revient de la mémoire partagée avec d’autres programmes.

| Fichiers | Mesure | Faro | PCManFM | Thunar | Dolphin |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Visible | 54 ms | 139 ms | 206 ms | 392 ms |
| 100 | CPU à l’ouverture | 43 ms | 158 ms | 239 ms | 238 ms |
| 100 | Mémoire | 16,0 MiB | 38,5 MiB | 70,5 MiB | 88,6 MiB |
| 10 000 | Visible | 73 ms | 322 ms | 510 ms | 420 ms |
| 10 000 | CPU à l’ouverture | 66 ms | 372 ms | 652 ms | 597 ms |
| 10 000 | Mémoire | 19,0 MiB | 46,5 MiB | 102,2 MiB | 98,5 MiB |

Au repos, Faro a dépensé 1 ms de CPU toutes les 1,5 s ; les autres, presque toujours 0.

![Miniatures de 48 photos : Faro dépense 28 ms de CPU par miniature, avec 24 à l’écran, 26,5 MiB et un processus ; Thunar 26 ms avec 74,3 MiB ; Dolphin 29 ms avec 118,7 MiB ; PCManFM 125 ms avec 39,8 MiB](docs/infografias/miniaturas.gif)

**Miniatures de 48 photos JPEG de 12 mégapixels**, sans cache préalable. Chaque explorateur affiche celles qui tiennent avec sa taille d’icône d’origine, on compare donc le CPU par miniature. La mémoire n’est pas mesurée à nombre égal : Faro en avait 24 à l’écran et les autres 48.

| Mesure | Faro | PCManFM | Thunar | Dolphin |
| --- | ---: | ---: | ---: | ---: |
| Miniatures à l’écran | 24 | 48 | 48 | 48 |
| CPU total | 0,68 s | 5,99 s | 1,23 s | 1,40 s |
| CPU par miniature | 28 ms | 125 ms | 26 ms | 29 ms |
| Mémoire de tous ses processus | 26,5 MiB | 39,8 MiB | 74,3 MiB | 118,7 MiB |
| Processus | 1 | 7 | 12 | 8 |

Dolphin et Thunar enregistrent les miniatures sur le disque : au retour dans le dossier avec le même profil, ils ont dépensé 0,35 et 0,37 s de CPU. PCManFM a de nouveau dépensé 6 s. Faro n’écrit pas de miniatures sur le disque : il les conserve en mémoire, avec un plafond de 8 MiB, tant qu’il reste ouvert, et au retour il a dépensé 0,71 s. Les chiffres dépendent de la machine, de la charge et des bibliothèques installées.

## Ouvrir

Cherchez **Faro** dans le menu des applications. Ouvrez un dossier par un double-clic ou sélectionnez un élément et appuyez sur **Entrée**. Les images s’ouvrent dans la [visionneuse de Faro](#voir-les-images). Les autres fichiers sont confiés à l’application associée à leur type dans le bureau. Le bouton droit sur un élément ouvre ses actions. Dans la galerie, dans les résultats d’une recherche dans les sous-dossiers et sur un lien symbolique, **Ouvrir l’emplacement** va au dossier qui contient le fichier, ou à celui de sa destination s’il s’agit d’un lien, et le laisse sélectionné. **Ouvrir avec Code** envoie les fichiers et dossiers sélectionnés à `code`. Pour un seul dossier, **Ouvrir un terminal ici** y lance Konsole. Si vous cliquez avec le bouton droit sur le fond, les deux options utilisent le dossier courant du volet. Vous pouvez aussi y afficher les fichiers cachés et actualiser la vue.

Vous pouvez aussi lancer Faro depuis un terminal. Sans arguments, il ouvre votre dossier personnel. S’il reçoit un fichier, il affiche le dossier qui le contient.

```sh
faro
faro ~/Descargas
```

### Voir les images

Sélectionnez une image et appuyez sur **Espace** pour la voir dans une carte au-dessus du dossier. **Entrée** ou un double-clic l’ouvrent dans la visionneuse, qui occupe la fenêtre de Faro. Les flèches, Pg préc et Pg suiv parcourent les images dans l’ordre et avec le filtre du dossier. Origine et Fin vont à la première et à la dernière. **Esc** revient au dossier avec l’image vue sélectionnée. Dans la carte, **Espace** la ferme aussi. Ouvrir et fermer la carte sans parcourir conserve la sélection que vous aviez. Pour sélectionner un fichier sans ouvrir la carte, utilisez **Ctrl + Espace**.

Dans la visionneuse, la molette zoome vers le pointeur et le glissement déplace l’image agrandie. **0** ajuste l’image à la fenêtre, **1** l’affiche en taille réelle et **+** et **−** changent le zoom. **R** tourne vers la droite et **Maj + R** vers la gauche. La rotation n’affecte que l’écran. **F** ou **F11** basculent le plein écran et **Esc** le quitte avant de fermer. Les zones transparentes s’affichent sur un damier.

Les actions sur les fichiers s’appliquent à l’image visible, même si vous en aviez plusieurs sélectionnées. **Suppr** demande confirmation et passe à la suivante. Si vous changez le nom, la visionneuse continue d’afficher la même photo. **Ctrl + C**, **Ctrl + X**, **F2** et **Ctrl + Z** fonctionnent comme dans le dossier. Le bouton droit ouvre le menu du fichier. **Ouvrir avec une autre application** la confie à l’application par défaut du bureau.

La visionneuse ouvre les formats du [tableau](#formats). Deux fils d’exécution lisent en arrière-plan et préparent aussi l’image précédente et la suivante à l’échelle de la fenêtre. Seule l’image courante conserve sa pleine résolution. Les images déjà vues sont conservées ajustées à la fenêtre, avec un plafond de 128 MiB, et la mémoire est libérée à la fermeture de la visionneuse. Les lectures simultanées partagent un budget de 1 GiB. La limite est de 256 MiB par fichier, 100 mégapixels et 32 767 pixels par côté. Les animations acceptent jusqu’à 192 MiB et 4 096 images. La visionneuse ne suit pas les liens symboliques. **Entrée** sur une image liée utilise l’application du système.

### Galerie d’images

Pour voir ensemble les images d’un dossier et de ses sous-dossiers, cliquez avec le bouton droit sur le dossier et choisissez **Voir les images**. Faro y entre et n’affiche que les images que la visionneuse peut ouvrir, en icônes et avec leur chemin relatif. Les dossiers, les autres fichiers et les liens symboliques sont exclus. Pour le dossier courant, utilisez le bouton **Images**, le troisième des boutons de vue en haut à droite, à côté d’**Icônes** et de **Liste**, ou bien **Ctrl + 3**, **Ctrl + G** ou **Voir les images** dans le menu du fond. **Ctrl + G** sert aussi à en sortir. **Icônes** et **Liste** (**Ctrl + 1** et **Ctrl + 2**) quittent la galerie. Le pied de fenêtre indique combien il y a d’images.

Chaque galerie commence avec **Tous** les sous-dossiers. Le réglage **Sous-dossiers** de la barre détermine le nombre de niveaux parcourus : **Aucun** n’affiche que le dossier, **1 niveau** ajoute ses sous-dossiers directs, et ainsi de suite. Utilisez **−** et **+** ou **Alt + −** et **Alt + +**. Depuis **Tous**, **−** passe au niveau immédiatement au-dessus de l’image la plus profonde. Quand la limite n’exclut plus aucun dossier, le réglage revient à **Tous**. Une limite plus basse réduit aussi la lecture. Si la place manque, le réglage n’affiche que le chiffre, et dans la barre la plus étroite il se passe du libellé et du **×**.

Avec le tri par **Nom**, la galerie va dossier par dossier : d’abord les images du dossier, puis celles de chaque sous-dossier, par ordre alphabétique. Chaque image d’un sous-dossier affiche son dossier sur une ligne et le nom du fichier en dessous. S’ils ne tiennent pas, le dossier conserve sa partie finale et le nom son début et son extension. **Espace**, **Entrée** et la visionneuse parcourent les images de la galerie dans leur ordre, et les actions sur les fichiers fonctionnent comme dans un dossier. **Ctrl + F** filtre sur le chemin visible. **Ctrl + molette** agrandit les miniatures. **Esc** retire d’abord l’avis ou la sélection, puis quitte la galerie. **Ctrl + G** et le **×** du réglage la quittent aussi. En sortant, on retrouve la vue précédente, en icônes ou en liste, dont héritent aussi les onglets ouverts depuis la galerie. Chaque onglet a sa galerie, et changer de dossier y met fin. La page **Images** du guide (**F1**) résume les raccourcis de la visionneuse et de la galerie.

Pour créer des dossiers ou des fichiers, quittez d’abord la galerie : à l’intérieur, on ne les verrait que s’il s’agissait d’images. **Coller**, en revanche, fonctionne. La galerie s’actualise quand une image est créée, déplacée, supprimée ou finit d’être écrite. La même limite que pour la recherche dans les sous-dossiers s’applique : elle ne suit pas les liens, et chaque lecture accepte jusqu’à 100 000 entrées et 8 192 sous-dossiers.

### Visites

Appuyez sur **Ctrl + J** ou choisissez **Visites** dans le volet latéral. Avec les flèches gauche et droite ou **Tab**, vous alternez entre quatre vues.

- **7 derniers jours** regroupe par dossier les visites des 168 dernières heures.
- **Par dossier** compte toutes les visites enregistrées, sans limite d’ancienneté.
- **Historique** affiche chaque entrée avec son chemin et son heure locale, de la plus récente à la plus ancienne.
- **Emplacements → Corbeille** ouvre dans Faro le dossier local `$XDG_DATA_HOME/Trash/files` (normalement `~/.local/share/Trash/files`). Il ne réunit pas les corbeilles d’autres disques et ne restaure pas automatiquement à l’emplacement d’origine.
- **Récents** s’ouvre aussi depuis **Emplacements → Récents**, sous **Raccourcis**. Il affiche chaque dossier une seule fois, par ordre de dernière visite. Il partage la limite, la suspension et l’effacement avec Visites.

Cliquez sur une ligne ou sélectionnez-la avec les flèches et appuyez sur **Entrée** pour aller à ce dossier. Vous pouvez aussi utiliser la molette, la barre de défilement, Origine, Fin, Pg préc et Pg suiv. **F5** relit l’historique. **Esc** ferme la boîte de dialogue.

Faro compte une visite quand il a fini d’ouvrir un dossier, y compris celui de départ. Revenir en arrière ou avancer et ouvrir un autre dossier dans un nouvel onglet comptent. Recharger la vue, changer d’onglet, dupliquer le volet, filtrer, trier et recevoir des changements du disque conservent le décompte. Les chemins différents sont comptabilisés séparément. Le registre se limite aux navigations de Faro et commence à l’utilisation de cette version.

Le bouton **Limite** ou **Ctrl + L** dans Visites permet de saisir un nombre de 1 à 1 000 000. La valeur initiale est de **50 000 entrées**. Une fois la limite atteinte, chaque nouvelle visite chasse la plus ancienne. Si sa réduction supprime des entrées, une confirmation est demandée. L’augmenter ensuite ne récupère pas les entrées écartées. Avec de très grands historiques, la consultation et l’élagage peuvent prendre du temps.

**Suspendre** ou **P** arrête l’enregistrement et conserve les entrées précédentes. **Reprendre** le réactive. **Effacer l’historique** ou **Suppr** demande confirmation et conserve les réglages. Les fenêtres partagent la configuration. La base SQLite locale contient des chemins et des dates, sans chiffrement propre, dans `$XDG_STATE_HOME/faro/visits.sqlite3` ou `~/.local/state/faro/visits.sqlite3`. Fermer ou désinstaller Faro conserve ces données.

### Sélectionner en tapant

Dans la vue des fichiers, tapez une initiale pour sélectionner la correspondance suivante, sans filtrer la liste. Par exemple, si vous avez déjà sélectionné **Album**, appuyez sur **A** pour passer à **Archives**. Répétez la lettre pour parcourir les correspondances de façon circulaire. Tapez plusieurs lettres à moins d’une seconde d’intervalle pour chercher un préfixe. La comparaison ignore les majuscules et les accents. Sans correspondance, la sélection est conservée. Appuyez sur **Entrée** pour ouvrir. Dans les champs de texte, vous pouvez continuer à écrire normalement.

### Raccourcis

**Emplacements → Raccourcis** réunit les liens créés dans Faro. Sélectionnez un dossier ou plusieurs éléments, cliquez avec le bouton droit et choisissez **Ajouter aux raccourcis**. Pour ouvrir un dossier dans un autre onglet, vous pouvez aussi utiliser le clic central.

Les liens sont enregistrés dans `$XDG_DATA_HOME/faro/Accesos directos`, normalement `~/.local/share/faro/Accesos directos`. Il n’est pas nécessaire de copier les fichiers. Si deux noms coïncident, Faro ajoute un numéro au nouveau lien. **F2** change le nom du raccourci et **Suppr** permet de le mettre à la corbeille. L’original est conservé. Si vous déplacez l’original, retirez l’ancien raccourci et ajoutez-le de nouveau à son nouvel emplacement. **Ouvrir l’emplacement** sur un raccourci montre l’original dans son dossier. L’étoile des Favoris continue d’épingler des dossiers individuels dans le volet latéral.

### Disques

Dans **Ordinateur**, les volumes disponibles non montés apparaissent avec l’état **Non monté**. Cliquez sur l’un d’eux pour le monter et l’ouvrir. Si le système refuse l’opération, Faro affiche l’erreur.

### Sélection à la souris

Faites glisser depuis le fond ou depuis l’espace libre entre les éléments pour dessiner un rectangle. En liste, vous pouvez aussi commencer à droite des noms. Maintenez **Ctrl** pour ajouter à la sélection ou commencer sur une icône. Approchez le pointeur du bord supérieur ou inférieur pour faire défiler la vue. **Esc** rétablit la sélection précédente. Si vous voulez copier par glissement, commencez sur l’icône ou le nom du fichier.

### Travailler avec deux dossiers

Utilisez **Nouvel onglet** à côté de **Créer** pour dupliquer l’emplacement actif. Dans les petites fenêtres, le bouton s’abrège en **Onglet** ou en l’icône d’onglet avec un signe plus.

1. Ouvrez le dossier source et appuyez sur **F3** pour diviser l’onglet. Dans le second volet, utilisez **Ctrl + L** pour aller à la destination.
2. Avec **F6**, revenez à la source. Sélectionnez les fichiers et faites-les glisser vers l’autre volet. Vous pouvez aussi utiliser **Ctrl + C**, **F6** et **Ctrl + V**.
3. Si un nom est déjà pris, choisissez **Annuler**, **Ignorer** ou **Garder les deux**. La troisième option crée un nom libre comme `foto (copie 2).jpg`. Le fichier qui se trouvait déjà dans la destination est conservé.
4. **Ctrl + Z** annule le dernier élément terminé. **F3** ferme la division et laisse visible le volet qui a le focus.

La ligne de couleur identifie le volet actif. Chaque onglet conserve ses dossiers, filtres, sélections, mode d’affichage, historique et défilement. Vous pouvez ouvrir jusqu’à huit onglets, chacun avec un ou deux volets. Le clic central sur un dossier l’ouvre dans un autre onglet. Sur un onglet, il le ferme.

### Clavier et souris

| Action | Raccourci |
| --- | --- |
| Dupliquer l’emplacement dans un nouvel onglet | Ctrl + T |
| Changer d’onglet | Ctrl + Tab ou Ctrl + Maj + Tab |
| Fermer l’onglet, ou la fenêtre si c’est le dernier | Ctrl + W |
| Diviser ou réunir la vue | F3 |
| Activer l’autre volet | F6 ou clic sur le volet |
| Modifier le chemin, y compris les chemins relatifs et `~/` | Ctrl + L |
| Parcourir les éléments d’interface visibles dans les deux sens | Tab ou Maj + Tab |
| Déplacer la sélection dans le dossier | Flèches, Origine, Fin, Pg préc et Pg suiv |
| Passer du filtre à ses résultats | Tab ou ↓ |
| Voir les décomptes, l’historique et la configuration des visites | Ctrl + J |
| Sauter à la correspondance suivante | Initiale ou préfixe |
| Filtrer par nom dans le dossier courant | Ctrl + F |
| Rechercher aussi dans les sous-dossiers | Ctrl + Maj + F |
| Ouvrir l’unique résultat du filtre | Entrée |
| Précédent, suivant et remonter d’un niveau | Alt + ←, Alt + →, Alt + ↑ |
| Aller au dossier personnel | Alt + Origine |
| Icônes, liste avec taille et date, ou images seules | Ctrl + 1, Ctrl + 2, Ctrl + 3 |
| Afficher ou masquer les fichiers cachés | Ctrl + H |
| Ajouter le dossier courant aux Favoris ou le retirer | Ctrl + D |
| Voir les détails et l’aperçu | F4 |
| Actualiser le dossier | F5 |
| Afficher ou masquer Emplacements | F9 |
| Créer un dossier ou un fichier vide | Ctrl + Maj + N, Ctrl + N |
| Renommer l’élément sélectionné | F2 |
| Tout sélectionner ou retirer la sélection | Ctrl + A, Ctrl + Maj + A |
| Copier, couper et coller entre fenêtres et applications | Ctrl + C, Ctrl + X, Ctrl + V |
| Annuler la dernière opération sur les fichiers | Ctrl + Z |
| Ouvrir Apparence | Ctrl + virgule |
| Agrandir, réduire ou réinitialiser les icônes | Ctrl + molette, Ctrl + plus, Ctrl + moins ou Ctrl + 0 |
| Copier les chemins comme texte dans le presse-papiers du bureau | Ctrl + Maj + C |
| Demander confirmation pour mettre à la corbeille | Suppr |
| Aperçu d’une image ou ouverture dans la visionneuse | Espace, Entrée |
| Ouvrir ou fermer la galerie d’images du dossier | Ctrl + G |
| Changer les niveaux de sous-dossiers de la galerie | Alt + −, Alt + + |
| Sélectionner ou désélectionner l’élément qui a le focus | Ctrl + Espace |
| Quitter la saisie ou le filtre, annuler le transfert, retirer la sélection ou quitter la galerie | Esc |
| Voir les raccourcis clavier | F1 |
| Fermer toute la fenêtre | Ctrl + Q |

La molette fait défiler la zone sous le pointeur, y compris Emplacements et Détails. Dans une petite fenêtre, F9 et F4 font de la place au panneau demandé. Les boutons affichent leurs raccourcis lorsque le pointeur s’y arrête. Le menu **Nom** permet de trier par nom, date ou taille. Les dossiers apparaissent en premier. Ctrl et Maj permettent de sélectionner plusieurs éléments. L’étoile enregistre le favori dans `$XDG_CONFIG_HOME/faro/favorites.v1`, normalement `~/.config/faro/favorites.v1`. Le × d’un favori ne retire que son raccourci.

## Rechercher et personnaliser

**Ctrl + F** filtre le dossier visible. **Ctrl + Maj + F** parcourt les sous-dossiers en arrière-plan. Les deux ignorent les majuscules et les accents. Par exemple, `fotografia` trouve `Fotografía`. Une requête contenant `/` cherche dans le chemin relatif. Les résultats affichent ce chemin pour distinguer les noms répétés. Appuyez sur **Tab** ou **↓** pour passer aux fichiers et sur **Esc** pour quitter la recherche.

La recherche récursive évite de suivre les liens et limite chaque parcours à 100 000 entrées, 8 192 sous-dossiers, 32 niveaux et environ 48 MiB d’index estimés. Si la lecture reste incomplète, un avis est affiché. Le coût dépend de la taille de chaque arborescence ouverte. **F5** actualise les résultats.

Dans **Plus d’options → Apparence**, choisissez le thème clair ou sombre, l’accent menthe, bleu, lilas ou corail, trois densités et cinq tailles d’icônes. Utilisez les flèches pour les essayer, **Entrée** pour enregistrer et **Esc** pour annuler. Les préférences sont enregistrées dans `$XDG_CONFIG_HOME/faro/appearance.v1`, normalement `~/.config/faro/appearance.v1`. Les réglages rapides de zoom sont enregistrés immédiatement.

## Langues

Faro parle anglais, chinois simplifié, hindi, espagnol, arabe, français, bengali, portugais du Brésil, russe et indonésien, les dix langues les plus parlées selon Ethnologue (2025). Le premier démarrage utilise la langue du système : `LC_ALL`, `LC_MESSAGES` ou `LANG`, et la liste de préférences de `LANGUAGE`. Avec la locale `C` ou `POSIX`, il reste en espagnol, la langue d’origine. Si le système demande une langue que Faro n’a pas, il utilise l’anglais.

Pour la changer, ouvrez **Plus d’options → Langue**. Chaque langue apparaît sous son propre nom. Le changement s’applique immédiatement et est enregistré dans `~/.config/faro/language.v1`. Ce fichier prime sur l’environnement aux démarrages suivants ; si vous le supprimez, Faro suit de nouveau le système.

- Les traductions se trouvent dans [i18n/](i18n/), au format PO. `make pot` extrait de l’exécutable les 517 textes de l’interface vers `i18n/faro.pot`. À la compilation, [catalogo.py](tools/i18n/catalogo.py) convertit les `.po` en tables à l’intérieur même de l’exécutable : il n’y a ni fichiers à installer ni gettext à l’exécution. S’il manque une traduction, le texte est affiché en espagnol.
- Les dates, les tailles et les messages d’erreur du système suivent la locale du système, et non la langue choisie dans Faro.
- L’arabe se lit de droite à gauche à l’intérieur de chaque ligne, mais la disposition de la fenêtre n’est pas inversée en miroir.
- L’ancienne interface GTK et les noms des raccourcis enregistrés sur le disque restent en espagnol.

## Transferts et annulation

- Le glisser-déposer propose la copie, aussi bien entre volets qu’avec d’autres applications. Déposez sur le fond du volet ou directement dans un dossier. Pour déplacer, utilisez **Ctrl + X** et **Ctrl + V**. Le destinataire externe décide des options qu’il présente.
- Le presse-papiers échange des chemins locaux au moyen de `text/uri-list`, du format de GNOME et du marqueur de coupe de KDE. Si le gestionnaire de presse-papiers perd ce marqueur, on reçoit une copie. Le texte brut n’est jamais interprété comme une liste de fichiers. **Ctrl + Maj + C** copie les chemins comme texte.
- Lors des travaux longs, Faro affiche l’avancement et permet d’annuler. Quand il connaît le total d’octets, il calcule le pourcentage, la vitesse et le temps restant. Pour les arborescences dont la taille totale est inconnue, il indique les éléments et les octets traités.
- Chaque fenêtre se souvient d’un maximum de **24 éléments** terminés. Dans un lot, ils sont annulés un par un dans l’ordre inverse. Annuler une copie ou une création envoie le résultat à la corbeille. Annuler un déplacement ou un renommage tente de retrouver le nom d’origine sans rien remplacer. S’il est pris, libérez l’emplacement et appuyez de nouveau sur **Ctrl + Z**.
- Faro vérifie l’identité et les métadonnées avant d’agir. Si l’élément a changé ou si les données sont insuffisantes, il ne le retire pas. Pour les arborescences de plus de 32 768 nœuds ou 128 niveaux, cette réversion est désactivée. L’historique conserve des descripteurs qui peuvent garder un disque occupé jusqu’à la fermeture de la fenêtre. **Ctrl + Z** est ignoré pendant que vous écrivez dans un champ et **Ctrl + Maj + Z** n’exécute pas une autre annulation.
- Pour récupérer depuis la corbeille locale XDG, Faro vérifie l’objet conservé et les informations de restauration. Pour les corbeilles d’autres volumes et dans les cas ambigus, utilisez la corbeille du bureau.

## Protection des données et limites

- La copie est préparée dans la destination et publiée avec `renameat2(RENAME_NOREPLACE)`. Si le nom existe déjà, le fichier existant est conservé. La copie d’arborescences respecte les liens symboliques, y compris les liens cassés. La limite est de 128 niveaux de répertoires.
- Les déplacements et renommages se limitent au même système de fichiers. Entre volumes, vous pouvez copier et vérifier le résultat avant de décider quoi faire de l’original.
- Un lot s’arrête à la première erreur et conserve les opérations déjà terminées. Esc demande l’annulation. Il n’interrompt pas une publication déjà achevée.
- La corbeille demande confirmation et laisse **Annuler** comme réponse par défaut. S’il n’y a pas de corbeille disponible, Faro conserve l’original et signale l’erreur.
- La copie conserve les données et les permissions de base des fichiers ordinaires. Elle ne réplique ni les ACL, ni les attributs étendus, ni les relations de liens physiques. Une arborescence en cours de modification concurrente ne constitue pas un instantané.
- Les miniatures sont calculées en arrière-plan, avec des limites de 24 MiB par fichier, 36 mégapixels et 16 384 pixels par côté. D’un RAW, seuls les 32 premiers MiB sont lus. Le cache des miniatures et des extraits a un budget de 8 MiB. Dans les très grandes grilles, la résolution des miniatures est ajustée. La mémoire de décodage transitoire est comptabilisée à part. L’extrait de texte se limite à 12 lignes et 1 024 octets. Le panneau évite de suivre les liens et d’ouvrir des fichiers spéciaux.
- À l’ouverture ou à la modification d’une entrée, Faro confronte son identité sur le disque à la sélection visible. Lors d’une création, d’un déplacement, d’une copie ou d’un renommage, il vérifie aussi le dossier de destination. Si un dossier est remplacé pendant une boîte de dialogue, l’opération est annulée. Une copie ou une coupe échouée abandonne l’ancien presse-papiers interne.

### Miniatures et aperçu

Les JPEG sont décodés en Rust directement en taille réduite. Des RAW d’appareil photo, on utilise le plus petit aperçu intégré qui remplit encore la case, orienté comme la photo. Targa et PNM sont aussi lus par la bibliothèque Rust de la visionneuse, sans processus auxiliaires. PNG et WebP statique passent par GdkPixbuf. Les autres formats du [tableau](#formats) utilisent `ffmpeg` ou `pdftoppm` de Poppler dans `bubblewrap`, uniquement quand c’est nécessaire. Les lecteurs reçoivent un descripteur de fichier, travaillent sans réseau et ont des limites de ressources. Si le système empêche l’isolation ou s’il manque un lecteur, l’icône est conservée. Les vidéos de plus de 64 GiB et les PDF de plus de 64 MiB sont omis.

## Compiler et installer

Sur CachyOS et Arch, il faut NASM, Make, GCC pour l’édition de liens, Rust ≥ 1.85 avec Cargo, pkgconf, SDL3 ≥ 3.2, wayland-client ≥ 1.24, libX11, Cairo, Pango, GLib/GIO ≥ 2.72, SQLite ≥ 3.38 et GdkPixbuf. La commande `rsvg-convert` de librsvg convertit les icônes en PNG à la compilation. L’exécutable embarque les ressources. La première compilation télécharge les bibliothèques Rust fixées dans `visor/Cargo.lock`. Python n’intervient que dans les tests. Pour déposer dans des sous-dossiers et agir sur les descendants d’une recherche, on utilise `openat2`. Si le noyau ne permet pas la résolution restreinte, l’opération est refusée.

```sh
make -j
./build/faro .
make install
```

Pour les miniatures et la visionneuse des formats isolés, il faut `bubblewrap` et `ffmpeg` avec librsvg ; pour les PDF, `pdftoppm` de Poppler. Sans eux, ces fichiers s’affichent avec leur icône et la visionneuse avertit qu’elle ne peut pas les ouvrir.

L’installation par utilisateur remplace l’exécutable `~/.local/bin/faro` et met à jour l’entrée de menu et son icône. Elle ne modifie ni l’application par défaut ni le fichier des favoris. Si des fenêtres étaient ouvertes, lancez-en une autre pour utiliser le nouvel exécutable. `make uninstall` retire les trois fichiers installés et conserve les favoris.

### Compatibilité

Le client léger dessine ses propres éléments d’interface. Il permet d’utiliser le clavier, le texte UTF-8, la sélection par glissement et le presse-papiers de texte. Il ne fournit pas l’arbre d’accessibilité AT-SPI des widgets GTK. Pour les utilisateurs de lecteurs d’écran et pour comparer les deux versions, l’ancienne interface est conservée comme option séparée. Elle partage les favoris et le moteur d’opérations. La cible normale de compilation et d’installation n’a besoin que des bibliothèques du client léger.

```sh
make gtk
./build/faro-gtk .
```

L’ancienne variante requiert GTK 4.12 ou supérieur et `glib-compile-resources`. Dans certains grands répertoires, sa grille peut démarrer au milieu de la liste. La touche Origine la ramène au début. Dans le client léger, la première ligne est vérifiée avant d’envoyer cette touche.

## Tests

`make test` valide l’ELF, son édition de liens sans GTK ni Qt, le lanceur et les tests du client léger. Il requiert Python 3, Pillow, binutils, Xvfb, xauth, xdotool, setxkbmap, dbus-run-session, desktop-file-utils, gettext (`msgfmt`) et les dépendances de compilation. Les opérations utilisent des profils et des fichiers temporaires. `make test-gtk` teste l’ancienne interface avec ses dépendances supplémentaires, dont PyGObject.

| Test | Ce qu’il observe |
| --- | --- |
| `tests/fs.py` | Collisions, arborescences, liens, fichiers creux, annulation et récupération de la corbeille. |
| `tests/light_preview.py` | Pixels, proportions, rotation EXIF, UTF-8, invalidation, cache, file d’attente des miniatures et formats sans lecteur externe. |
| `tests/light_ui.py` | Vraies fenêtres dans Xvfb, premier élément sur 10 000, sélection, changements externes, historique, favoris, opérations et filtres. |
| `tests/workspaces.py` | Onglets, volets, glisser-déposer, collisions, focus de saisie, recherche concurrente et ouverture d’homonymes. |
| `tests/visits.py` et `tests/activity.py` | Persistance, capacité, suspension, effacement, accès concurrents et visites réelles face aux rechargements. |
| `tests/typeahead.py` | Initiale, préfixes, clavier espagnol, saisie, défilement et séparation des volets. |
| `tests/shortcuts.py` | Liens après redémarrage, double-clic et clic central, collisions, noms spéciaux, changements de dossier et conservation des originaux. |
| `tests/marquee.py` | Bordure visible pendant le glissement, ensemble copié, annulation, molette et isolation des volets. |
| `tests/undo.py` | Identités, reçus, substitutions, changements dans les descendants, nouvelles tentatives et limites d’historique. |
| `tests/clipboard.py` et `tests/foreign_actions.py` | MIME de bureau, 9 000 chemins, contenu étranger et transfert entre deux processus. |
| `tests/appearance.py` | Thèmes, densité, zoom, configuration endommagée, redémarrage et annulation. |
| `tests/i18n.py` | Le modèle correspond aux textes de l’exécutable ; chaque langue les traduit tous, avec les mêmes marqueurs de format et noms de touche, et passe `msgfmt --check`. Entrée de bureau dans les dix langues. |
| `tests/language.py` | Changement de langue depuis le menu, profil enregistré et redémarrage, retour exact à l’espagnol, refus des liens et des contenus inconnus, et choix par `LANG` et `LANGUAGE`. |
| `tests/context.py` | Code et Konsole depuis le menu d’un élément et du fond, chemins littéraux, sélection multiple et Corbeille locale sans lancer d’autres applications. |
| `tests/volumes.py` | Montage depuis **Ordinateur** sans modifier les périphériques de la machine. |
| `tests/gallery.py` | Menu de dossier, filtre d’images, limite de niveaux, visionneuse et corbeille dans les sous-dossiers, Esc, Ctrl+G, fin à la navigation et **Ouvrir l’emplacement** depuis la galerie, la recherche et un lien. |
| `tests/viewer.py` et `make test-visor` | Orientation EXIF, zoom vers le pointeur, parcours, GIF animé, formats isolés, liens, corbeille, renommage, plein écran et aperçu. |
| `tests/open.py` | Association de test dans une session privée, chemins exacts et contenu par SHA-256, espaces et pourcentages littéraux compris. |

### Mesurer la consommation et la réactivité

[Faro 1.0 face à PCManFM, Thunar et Dolphin](docs/comparativa.fr.md) · [Comparaison de Faro 0.2.1 et 0.2.2 avec Dolphin](docs/dolphin.fr.md) · [Mesures de Faro 0.2.1 et de la migration](docs/rendimiento.fr.md).

Il faut Tesseract avec l’espagnol. `make bench` mesure le client léger. Pour comparer avec GTK et avec sa variante sans GL/Vulkan, exécutez les deux compilations et alternez l’ordre des six séries.

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

Pour comparer avec d’autres explorateurs, `tests/bench_dolphin.py` mesure l’ouverture des dossiers et `tests/bench_imagenes.py` les miniatures de 48 photos, face à Dolphin ou aux explorateurs que vous indiquez avec `--app Nombre=ruta`. `make infografias` régénère les GIF de `docs/infografias` à partir des chiffres de `tools/infografias/datos.json` ; il a besoin de `rsvg-convert` et `ffmpeg`.

Chaque processus utilise un profil neuf dans Xvfb, la même fenêtre de 1170 × 744 et des dossiers temporaires contenant 100 et 10 000 fichiers. Le chronomètre distingue le premier nom visible du moment où l’on voit les deux premiers noms triés et le total exact. La calibration par OCR a lieu hors de l’intervalle. La mémoire RSS et la mémoire proportionnelle PSS proviennent de `/proc/PID/smaps_rollup` du processus de la fenêtre. Face à d’autres explorateurs, on additionne aussi les processus que chacun lance, et les services que le bureau aurait déjà en marche sont démarrés avant le chronomètre ([méthode](docs/comparativa.fr.md)). Le test laisse les caches du système intacts. Les résultats dépendent des bibliothèques partagées, de la taille de la fenêtre et de la charge de la machine. Le bureau Wayland et le stockage à froid sont évalués séparément.

## Documentation

- [Faro 1.0 face à PCManFM, Thunar et Dolphin](docs/comparativa.fr.md) : versions, méthode, chiffres avec leur étendue, limites de la comparaison et comment la reproduire.
- [Faro et Dolphin sur la même machine](docs/dolphin.fr.md) : la comparaison de Faro 0.2.1 et 0.2.2 avec Dolphin et le banc de mesure.
- [Performances de Faro](docs/rendimiento.fr.md) : Faro 0.2.1 face à sa variante GTK et à la migration vers le client léger.
- [Changements](CHANGELOG.fr.md) : ce qu’apporte chaque version.
- [Infographies](docs/infografias/) : les GIF de ce document. `make infografias` les régénère avec [tools/infografias](tools/infografias/) à partir de `datos.json`.
- [Intégration à KDE](integration/README.md) : le pont `org.freedesktop.FileManager1` et le sélecteur de fichiers du portail, tous deux facultatifs.
- Dans Faro, **F1** ouvre le guide des raccourcis, avec une page pour la visionneuse et la galerie.

## Code

- [visits.asm](src/light/visits.asm) stocke les événements et génère les décomptes des [Visites](src/light/activity.inc).
- [typeahead.inc](src/light/typeahead.inc) saute à la correspondance suivante sur les noms déjà normalisés.
- [shortcuts.asm](src/light/shortcuts.asm) crée les liens sans remplacer de fichiers existants.
- [marquee.inc](src/light/marquee.inc) calcule et dessine la sélection rectangulaire, avec défilement à l’arrivée aux bords et annulation avec **Esc**.
- [workspaces.inc](src/light/workspaces.inc) coordonne les onglets et les volets avec le modèle et la vue de chaque emplacement.
- [search.inc](src/light/search.inc) énumère les sous-dossiers et vérifie l’identité de chaque parent.
- [drop.inc](src/light/drop.inc), [drag_wl.asm](src/light/drag_wl.asm), [drag_x.asm](src/light/drag_x.asm) et [clipboard.asm](src/light/clipboard.asm) échangent des fichiers avec le bureau.
- [undo.asm](src/light/undo.asm) gère l’historique et [transfer.asm](src/light/transfer.asm) présente la progression et les conflits.
- [appearance.asm](src/light/appearance.asm) conserve les réglages d’apparence.
- [i18n.asm](src/light/i18n.asm) choisit la langue et traduit chaque texte de l’interface avec les tables que génère [tools/i18n](tools/i18n/) à partir de [i18n/](i18n/).
- [main.asm](src/light/main.asm), [wayland.asm](src/light/wayland.asm) et [window.inc](src/light/window.inc) gèrent la fenêtre, l’échange de tampons et la distribution des événements.
- [gallery.inc](src/light/gallery.inc) présente la galerie d’images avec sa limite de sous-dossiers.
- [viewer.inc](src/light/viewer.inc) intègre la visionneuse dans la fenêtre. [visor/](visor/src/) lit, met à l’échelle et dessine les images en Rust, et décode les miniatures de JPEG, RAW, Targa et PNM.
- [paint.asm](src/light/paint.asm), [chrome.inc](src/light/chrome.inc), [pointer.inc](src/light/pointer.inc) et [views.asm](src/light/views.asm) dessinent l’explorateur et gèrent le focus.
- [model.asm](src/light/model.asm) énumère et surveille le répertoire, traite les filtres Unicode et conserve la sélection par identité.
- [nav_light.inc](src/light/nav_light.inc), [commands.inc](src/light/commands.inc), [editor.asm](src/light/editor.asm) et [menu.asm](src/light/menu.asm) implémentent la navigation, les actions, l’édition et les menus.
- [inspector.asm](src/light/inspector.asm) et [preview.asm](src/light/preview.asm) affichent les détails, le texte et les miniatures.
- [actions.asm](src/light/actions.asm) prépare les opérations qu’exécute le [moteur commun](src/fs.asm).
- [sidebar.asm](src/light/sidebar.asm) et [favorites.asm](src/light/favorites.asm) gèrent les raccourcis, les disques et l’espace disponible.
- [assets/icons](assets/icons) et [assets/ui](assets/ui) contiennent les icônes originales. L’ancienne interface GTK conserve sa [description](assets/window.ui) et son [style](assets/faro.css).
