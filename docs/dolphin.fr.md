[English](dolphin.en.md) · [中文](dolphin.zh-CN.md) · [हिन्दी](dolphin.hi.md) · [Español](dolphin.md) · [العربية](dolphin.ar.md) · **Français** · [বাংলা](dolphin.bn.md) · [Português](dolphin.pt-BR.md) · [Русский](dolphin.ru.md) · [Bahasa Indonesia](dolphin.id.md)

# Faro et Dolphin sur la même machine

## Faro 0.2.2 et Dolphin 26.08.3

Médianes du 12 décembre 2026. Avec 10 000 fichiers, Faro 0.2.2 a utilisé **59,22 MiB de mémoire proportionnelle en moins** que Dolphin, soit une réduction de 78,6 %. La PSS de Faro a oscillé entre 16,08 et 16,19 MiB et celle de Dolphin entre 75,29 et 75,42 MiB.

| Fichiers | Application | PSS (MiB) | RSS (MiB) | CPU initial (ms) | CPU au repos | Visible (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.2 | 13,20 | 34,36 | 30 | 0 % | 46,02 |
| 100 | Dolphin | 65,47 | 116,88 | 170 | 0 % | 224,48 |
| 10 000 | Faro 0.2.2 | 16,14 | 37,36 | 40 | 0 % | 44,84 |
| 10 000 | Dolphin | 75,36 | 126,62 | 525 | 0 % | 294,17 |

Le SHA-256 de Faro 0.2.2 était `b720806d681dc800d9ac067109d27b0379764256486fb068a5485c7712dfa624`. Le même exécutable de Dolphin a été utilisé dans les deux campagnes.

## Avant les changements · Faro 0.2.1 et Dolphin 26.08.3

Médianes du 12 décembre 2026. Avec 10 000 fichiers, l’écart entre les médianes a été de **58,19 MiB de PSS** en faveur de Faro, soit 78,5 % de moins. Les quatre processus de Faro ont occupé entre 15,28 et 16,03 MiB de mémoire proportionnelle et les quatre de Dolphin entre 73,88 et 75,44 MiB.

| Fichiers | Application | PSS (MiB) | RSS (MiB) | CPU initial (ms) | CPU au repos | Visible (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.1 | 13,05 | 34,36 | 30 | 0 % | 52,12 |
| 100 | Dolphin | 64,11 | 116,27 | 180 | 0 % | 241,75 |
| 10 000 | Faro 0.2.1 | 15,97 | 37,20 | 45 | 0 % | 49,69 |
| 10 000 | Dolphin | 74,16 | 126,37 | 525 | 0 % | 304,08 |

Empreintes SHA-256 des exécutables mesurés

- Faro 0.2.1, révision `d427749` · `df5e72db6f6e49999698ff71ec7b4e7067b830d6d927aa87275d8d3277313f8b`
- Dolphin 26.08.3 · `e824c204f99c17d55a51943790522807f5224f044433d45937a6bcc41d7655ac`

## Méthode

Nous utilisons CachyOS x86-64 et Dolphin 26.08.3. Chaque campagne comprend 16 processus neufs, quatre par application et taille de dossier. Les séries inversent aussi bien l’ordre des tailles que celui des applications pour chaque taille. Il y a en outre quatre processus de calibration par campagne. Les profils sont temporaires et la session D-Bus est isolée. Les fenêtres de 1170 × 744 pixels démarrent en vue en icônes sur un Xvfb de 1440 × 960, sans compositeur. Les deux applications lisent les mêmes dossiers contenant 100 ou 10 000 fichiers texte vides dans un tmpfs, créés en ordre inverse. Les caches du système restent chauds.

- **Visible** mesure depuis l’instant précédant le lancement du processus jusqu’à l’apparition simultanée des noms ALFA.txt et BETA.txt et du compteur total. La calibration localise ou vérifie les zones découpées par OCR hors chronomètre. Pendant les séries, les pixels sont comparés toutes les 2 ms environ. On vérifie la position et la taille, le PID propriétaire de la fenêtre, le SHA-256 de `/proc/PID/exe`, la bibliothèque graphique et la persistance du contenu.
- **CPU initial** additionne le temps utilisateur et noyau de tous les fils d’exécution du processus jusqu’à cette même image. Il peut dépasser le temps réel en raison du travail en parallèle. Il est mesuré dans `/proc/PID/stat` avec une résolution de 10 ms par compteur.
- **CPU au repos** utilise la différence entre les compteurs après une attente de 0,8 s et pendant environ 1,5 s. 100 % équivaut à un cœur. Un zéro indique qu’aucune augmentation n’a été observée à cette résolution.
- **PSS** répartit la mémoire partagée entre les processus. **RSS** la compte en entier pour chaque processus. Les deux proviennent de trois lectures de `/proc/PID/smaps_rollup` espacées de 0,5 s. On prend la médiane de chaque processus, puis la médiane entre les séries.

Les chiffres couvrent le processus de la fenêtre. Sont exclus les services auxiliaires, le GPU, KWin, la configuration personnelle, la lecture à froid des disques, les miniatures réelles et les opérations réseau. Les pages partagées et la charge d’autres programmes peuvent modifier les résultats. Comparez les deux applications au sein de chaque campagne.

## Comment le reproduire

Il faut Python 3, Pillow, Tesseract avec l’espagnol, Xvfb, xauth, xdotool, dbus-run-session, un gestionnaire de services utilisateur de systemd et les applications.

```sh
python3 -B tests/bench_dolphin.py build/faro --app Dolphin=/usr/bin/dolphin --rondas 4
```

Sans `--app`, la comparaison se fait avec Dolphin. Le script accepte plusieurs `--app Nombre=ruta` ; il existe un profil propre pour Dolphin, PCManFM-Qt, PCManFM et Thunar (`tests/bench_apps.py`). Les captures de la calibration se trouvent dans `faro-bench-listado`, à l’intérieur du répertoire temporaire du système.

Le banc de mesure actuel ne mesure pas de la même façon que les campagnes ci-dessus, ses chiffres ne peuvent donc pas leur être comparés :

- Chaque processus s’exécute dans son propre groupe de contrôle, avec un bus D-Bus privé à l’intérieur. Le CPU est celui de tout le groupe, avec les services que l’application active : les `kioworker` de Dolphin, `tumblerd` et `xfconfd` de Thunar, etc.
- Avant le chronomètre, ce bus démarre ce qu’un bureau a déjà en marche : les portails (`xdg-desktop-portal`, celui des documents et celui des permissions) et le bus d’accessibilité. Leur démarrage et leur mémoire ne sont pas comptés ; le CPU qu’ils consomment ensuite pour servir l’application, si.
- En plus de la PSS et de la RSS du processus de la fenêtre, `pss_grupo_MiB` additionne la PSS du reste du groupe. `comm` liste les processus mesurés et `servicios_sesion` les services déduits.
- Les deux noms et le total sont localisés par OCR n’importe où dans la fenêtre, sans positions fixes par application.
