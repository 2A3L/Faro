[English](CHANGELOG.en.md) · [中文](CHANGELOG.zh-CN.md) · [हिन्दी](CHANGELOG.hi.md) · [Español](CHANGELOG.md) · [العربية](CHANGELOG.ar.md) · **Français** · [বাংলা](CHANGELOG.bn.md) · [Português](CHANGELOG.pt-BR.md) · [Русский](CHANGELOG.ru.md) · [Bahasa Indonesia](CHANGELOG.id.md)

# Changements

## 1.1.1 · 2 janvier 2027

### Copie

- Copier un dossier contenant beaucoup de petits fichiers prend beaucoup moins de temps : les données sont assurées sur le disque par groupes de 32 au lieu de fichier par fichier.
- L’annulation reste prise en compte entre un fichier et le suivant, y compris pendant que chaque groupe est assuré.

### Documentation et tests

- Le [comparatif](../rendimiento/comparativa.fr.md) ajoute la copie, des dossiers de 1 000 et 100 000 fichiers, l’usage quotidien et rustyfiles.
- Le comparatif mesure désormais les cinq explorateurs (Faro, PCManFM, Thunar, Dolphin et rustyfiles) dans les mêmes tests et avec la même méthode, et dit où Faro ne gagne pas.
- Le guide indique la limite de 100 000 entrées de la recherche dans les sous-dossiers.
- Nouvelles mesures : `tests/bench_copia.py`, `tests/bench_uso.py` et `tests/bench_rustyfiles.py`.

## 1.1.0 · 1er janvier 2027

### Interface

- Dans **Ordinateur**, le menu de chaque disque local permet de choisir l’accès en lecture ou en écriture, de démonter et de vérifier le disque. Si le montage en écriture échoue, **Réparer** s’ouvre. La réparation demande confirmation.
- Avec deux onglets ou plus, la barre des onglets apparaît au-dessus de la barre de chemin. Lorsqu’il ne reste qu’un onglet, la barre des onglets est masquée.
- Dans les fenêtres étroites avec plusieurs onglets, la barre de chemin se trouve à droite d’**Emplacements**, ce qui laisse visible l’en-tête du panneau.

### Documentation

- Le README explique le [versionnage de Faro](../../README.md#versionado).
- Le README renvoie au [guide d’utilisation](../guia/guia.fr.md) et au [guide de développement](../desarrollo/desarrollo.fr.md). Les instructions pour intégrer Faro à KDE sont désormais disponibles dans les dix langues.
- Les mesures de Faro 0.2.x, auparavant réparties entre `dolphin.md` et `rendimiento.md`, sont réunies dans un [historique](../rendimiento/historial.fr.md), séparé de la [comparaison de Faro 1.0](../rendimiento/comparativa.fr.md).
- Les README traduits se trouvent dans `docs/readme/` et les journaux des modifications dans `docs/changelog/`.

## 1.0.1 · 1er janvier 2027

### Langues

- L’interface est disponible dans les dix langues les plus parlées : anglais, chinois, hindi, espagnol, arabe, français, bengali, portugais, russe et indonésien.
- Faro démarre dans la langue du système, selon `LC_ALL`, `LC_MESSAGES`, `LANG` et `LANGUAGE`. Si cette langue n’est pas disponible, il utilise l’anglais ; avec `C` ou `POSIX`, l’espagnol.
- ☰ → **Langue** change la langue immédiatement et enregistre le choix dans `~/.config/faro/language.v1`. Si vous supprimez ce fichier, Faro suit de nouveau le système.
- Le chinois est dessiné avec les formes du chinois simplifié. L’arabe se lit de droite à gauche à l’intérieur de chaque ligne ; la disposition de la fenêtre n’est pas inversée.
- L’entrée du menu des applications a un nom générique, une description et des mots-clés dans les dix langues.
- La visionneuse écrit les tailles avec le séparateur décimal du système.

### Interface

- Le titre du guide des raccourcis, celui de Visites, l’en-tête d’Apparence et la flèche de tri des colonnes sont placés selon la largeur du texte, de sorte que les textes plus longs ne se chevauchent pas.

### Documentation

- Le README, le comparatif, les mesures de performances et la comparaison avec Dolphin sont disponibles dans les dix langues, avec une barre pour changer de langue au début de chaque document.

### Développement

- Les textes à traduire se trouvent dans `i18n/*.po`. `make pot` régénère le modèle et la compilation convertit les catalogues en tables à l’intérieur de l’exécutable.
- `tests/i18n.py` vérifie les catalogues et `tests/language.py` le changement de langue et la détection à partir de l’environnement.

## 1.0 · 1er janvier 2027

Première version publiée. Les [notes de version](https://github.com/2A3L/Faro/releases/tag/v1.0) résument ce qu’elle apporte.
