[English](CHANGELOG.en.md) · [中文](CHANGELOG.zh-CN.md) · [हिन्दी](CHANGELOG.hi.md) · [Español](CHANGELOG.md) · [العربية](CHANGELOG.ar.md) · **Français** · [বাংলা](CHANGELOG.bn.md) · [Português](CHANGELOG.pt-BR.md) · [Русский](CHANGELOG.ru.md) · [Bahasa Indonesia](CHANGELOG.id.md)

# Changements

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
