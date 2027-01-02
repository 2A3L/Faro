[English](desarrollo.en.md) · [中文](desarrollo.zh-CN.md) · [हिन्दी](desarrollo.hi.md) · [Español](desarrollo.md) · [العربية](desarrollo.ar.md) · **Français** · [বাংলা](desarrollo.bn.md) · [Português](desarrollo.pt-BR.md) · [Русский](desarrollo.ru.md) · [Bahasa Indonesia](desarrollo.id.md)

# Développement

L’ancienne interface GTK, l’intégration à KDE, les tests, les mesures et un plan du code. Pour compiler et installer Faro, consultez le [README](../readme/README.fr.md#compiler-et-installer).

## Compatibilité

Le client léger dessine ses propres éléments d’interface. Il permet d’utiliser le clavier, le texte UTF-8, la sélection par glissement et le presse-papiers de texte. Il ne fournit pas l’arbre d’accessibilité AT-SPI des widgets GTK. Pour les utilisateurs de lecteurs d’écran et pour comparer les deux versions, l’ancienne interface est conservée comme option séparée. Elle partage les favoris et le moteur d’opérations. La cible normale de compilation et d’installation n’a besoin que des bibliothèques du client léger.

```sh
make gtk
./build/faro-gtk .
```

L’ancienne variante requiert GTK 4.12 ou supérieur et `glib-compile-resources`. Dans certains grands répertoires, sa grille peut démarrer au milieu de la liste. La touche Origine la ramène au début. Dans le client léger, la première ligne est vérifiée avant d’envoyer cette touche.

## Intégration de Faro au bureau KDE

Les deux services sont facultatifs. Ils nécessitent Python 3, PyGObject et, pour le sélecteur, GTK 3. Le pont ouvre les dossiers locaux avec Faro. Le sélecteur de fichiers est une fenêtre GTK indépendante avec la palette de Faro, compatible avec le portail du bureau. Il ne réutilise pas l’interface SDL de l’explorateur.

### Installation par utilisateur

1. Copier `integration/filemanager1/faro-filemanager.py` et `portal/faro_chooser.py` dans `~/.local/lib/faro/`, avec la permission d’exécution.
2. Créer `~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service` avec `[D-BUS Service]`, `Name=org.freedesktop.FileManager1` et `Exec=` suivi du chemin absolu vers le premier script.
3. Créer un autre fichier `org.freedesktop.impl.portal.desktop.faro.service` avec `Name=org.freedesktop.impl.portal.desktop.faro` et le chemin absolu vers le second script. Copier `portal/faro.portal` dans `~/.local/share/xdg-desktop-portal/portals/`.
4. Dans `~/.config/xdg-desktop-portal/kde-portals.conf`, conserver les préférences du fichier système et ajouter sous `[preferred]` `org.freedesktop.impl.portal.FileChooser=faro;kde;`.
5. Recharger la configuration D-Bus avec `busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig`, arrêter `plasma-dolphin.service` s’il détient FileManager1 et redémarrer `xdg-desktop-portal.service`.

Pour revenir au comportement de KDE, retirer les deux fichiers d’activation utilisateur et la ligne FileChooser, terminer les processus associés aux deux scripts, recharger D-Bus et redémarrer le portail. Conserver les autres réglages de l’utilisateur.

Le pont ShowItems ouvre le dossier contenant sans sélectionner l’élément précis. ShowItemProperties et les chemins distants ne sont pas implémentés. Le sélecteur ne s’ancre pas encore à la fenêtre parente de Wayland.

### Test isolé

```sh
qa=$(mktemp -d)
mkdir -p "$qa"/{home,config,data,cache,state,runtime,files}
chmod 700 "$qa/runtime"
env HOME="$qa/home" XDG_CONFIG_HOME="$qa/config" XDG_DATA_HOME="$qa/data" XDG_CACHE_HOME="$qa/cache" XDG_STATE_HOME="$qa/state" XDG_RUNTIME_DIR="$qa/runtime" FARO_TEST_DIR="$qa/files" GDK_BACKEND=x11 GSETTINGS_BACKEND=memory NO_AT_BRIDGE=1 xvfb-run -a dbus-run-session -- python3 tests/portal_chooser.py
```

## Tests

`make test` valide l’ELF, son édition de liens sans GTK ni Qt, le lanceur et les tests du client léger. Il requiert Python 3, Pillow, binutils, Xvfb, xauth, xdotool, setxkbmap, dbus-run-session, desktop-file-utils, gettext (`msgfmt`) et les dépendances de compilation. Les opérations utilisent des profils et des fichiers temporaires. `make test-gtk` teste l’ancienne interface avec ses dépendances supplémentaires, dont PyGObject.

| Test | Ce qu’il observe |
| --- | --- |
| `tests/fs.py` | Collisions, arborescences, liens, fichiers creux, annulation, erreurs de `fsync`, limite de descripteurs et récupération de la corbeille. Les erreurs de disque sont simulées avec `strace` ; sans lui, ces cas sont omis. |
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
| `tests/volumes.py` | Menu des disques, droits de montage, démontage, vérification et confirmation de réparation avec des périphériques simulés. |
| `tests/gallery.py` | Menu de dossier, filtre d’images, limite de niveaux, visionneuse et corbeille dans les sous-dossiers, Esc, Ctrl+G, fin à la navigation et **Ouvrir l’emplacement** depuis la galerie, la recherche et un lien. |
| `tests/viewer.py` et `make test-visor` | Orientation EXIF, zoom vers le pointeur, parcours, GIF animé, formats isolés, liens, corbeille, renommage, plein écran et aperçu. |
| `tests/open.py` | Association de test dans une session privée, chemins exacts et contenu par SHA-256, espaces et pourcentages littéraux compris. |

### Mesurer la consommation et la réactivité

[Faro face à PCManFM, Thunar, Dolphin et rustyfiles](../rendimiento/comparativa.fr.md) · [Comparaison de Faro 0.2.1 et 0.2.2 avec Dolphin](../rendimiento/historial.fr.md#faro-et-dolphin-sur-la-même-machine) · [Mesures de Faro 0.2.1 et de la migration](../rendimiento/historial.fr.md#performances-de-faro--12-décembre-2026).

Il faut Tesseract avec l’espagnol. `make bench` mesure le client léger. Pour comparer avec GTK et avec sa variante sans GL/Vulkan, exécutez les deux compilations et alternez l’ordre des six séries.

```sh
make all gtk
python3 -B tests/bench_light.py build/faro build/faro-gtk --rondas 6
```

Pour comparer avec d’autres explorateurs, `tests/bench_dolphin.py` mesure l’ouverture des dossiers et `tests/bench_imagenes.py` les miniatures de 48 photos, face à Dolphin ou aux explorateurs que vous indiquez avec `--app Nombre=ruta`. `make infografias` régénère les GIF de `docs/infografias` à partir des chiffres de `tools/infografias/datos.json` ; il a besoin de `rsvg-convert` et `ffmpeg`.

`tests/bench_copia_ventana.py` mesure la copie depuis la fenêtre de chaque explorateur, `tests/bench_uso.py` le défilement, les onglets, l’aperçu, la recherche et un dossier qui change, et `tests/bench_copia.py` la copie et la corbeille face à `cp` et `gio`. `tests/bench_rustyfiles.py` compare l’ouverture et la copie uniquement avec rustyfiles. Les résultats et la façon de les reproduire se trouvent dans le [comparatif](../rendimiento/comparativa.fr.md#comment-le-reproduire).

Chaque processus utilise un profil neuf dans Xvfb, la même fenêtre de 1170 × 744 et des dossiers temporaires contenant 100 et 10 000 fichiers. Le chronomètre distingue le premier nom visible du moment où l’on voit les deux premiers noms triés et le total exact. La calibration par OCR a lieu hors de l’intervalle. La mémoire RSS et la mémoire proportionnelle PSS proviennent de `/proc/PID/smaps_rollup` du processus de la fenêtre. Face à d’autres explorateurs, on additionne aussi les processus que chacun lance, et les services que le bureau aurait déjà en marche sont démarrés avant le chronomètre ([méthode](../rendimiento/comparativa.fr.md)). Le test laisse les caches du système intacts. Les résultats dépendent des bibliothèques partagées, de la taille de la fenêtre et de la charge de la machine. Le bureau Wayland et le stockage à froid sont évalués séparément.

## Code

- [visits.asm](../../src/light/visits.asm) stocke les événements et génère les décomptes des [Visites](../../src/light/activity.inc).
- [typeahead.inc](../../src/light/typeahead.inc) saute à la correspondance suivante sur les noms déjà normalisés.
- [shortcuts.asm](../../src/light/shortcuts.asm) crée les liens sans remplacer de fichiers existants.
- [marquee.inc](../../src/light/marquee.inc) calcule et dessine la sélection rectangulaire, avec défilement à l’arrivée aux bords et annulation avec **Esc**.
- [workspaces.inc](../../src/light/workspaces.inc) coordonne les onglets et les volets avec le modèle et la vue de chaque emplacement.
- [search.inc](../../src/light/search.inc) énumère les sous-dossiers et vérifie l’identité de chaque parent.
- [drop.inc](../../src/light/drop.inc), [drag_wl.asm](../../src/light/drag_wl.asm), [drag_x.asm](../../src/light/drag_x.asm) et [clipboard.asm](../../src/light/clipboard.asm) échangent des fichiers avec le bureau.
- [undo.asm](../../src/light/undo.asm) gère l’historique et [transfer.asm](../../src/light/transfer.asm) présente la progression et les conflits.
- [appearance.asm](../../src/light/appearance.asm) conserve les réglages d’apparence.
- [i18n.asm](../../src/light/i18n.asm) choisit la langue et traduit chaque texte de l’interface avec les tables que génère [tools/i18n](../../tools/i18n/) à partir de [i18n/](../../i18n/).
- [main.asm](../../src/light/main.asm), [wayland.asm](../../src/light/wayland.asm) et [window.inc](../../src/light/window.inc) gèrent la fenêtre, l’échange de tampons et la distribution des événements.
- [gallery.inc](../../src/light/gallery.inc) présente la galerie d’images avec sa limite de sous-dossiers.
- [viewer.inc](../../src/light/viewer.inc) intègre la visionneuse dans la fenêtre. [visor/](../../visor/src/) lit, met à l’échelle et dessine les images en Rust, et décode les miniatures de JPEG, RAW, Targa et PNM.
- [paint.asm](../../src/light/paint.asm), [chrome.inc](../../src/light/chrome.inc), [pointer.inc](../../src/light/pointer.inc) et [views.asm](../../src/light/views.asm) dessinent l’explorateur et gèrent le focus.
- [model.asm](../../src/light/model.asm) énumère et surveille le répertoire, traite les filtres Unicode et conserve la sélection par identité.
- [nav_light.inc](../../src/light/nav_light.inc), [commands.inc](../../src/light/commands.inc), [editor.asm](../../src/light/editor.asm) et [menu.asm](../../src/light/menu.asm) implémentent la navigation, les actions, l’édition et les menus.
- [inspector.asm](../../src/light/inspector.asm) et [preview.asm](../../src/light/preview.asm) affichent les détails, le texte et les miniatures.
- [actions.asm](../../src/light/actions.asm) prépare les opérations qu’exécute le [moteur commun](../../src/fs.asm).
- [sidebar.asm](../../src/light/sidebar.asm) et [favorites.asm](../../src/light/favorites.asm) gèrent les raccourcis, les disques et l’espace disponible.
- [disks.c](../../src/light/disks.c) coordonne le [dialogue](../../src/light/disk_dialog.c) et les [opérations sur les disques](../../src/light/disk_ops.c). Un `GTask` interroge UDisks2 et vérifie l’identité du périphérique et le mode de montage. Polkit gère l’autorisation.
- [assets/icons](../../assets/icons) et [assets/ui](../../assets/ui) contiennent les icônes originales. L’ancienne interface GTK conserve sa [description](../../assets/window.ui) et son [style](../../assets/faro.css).
