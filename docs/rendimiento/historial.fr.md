[English](historial.en.md) · [中文](historial.zh-CN.md) · [हिन्दी](historial.hi.md) · [Español](historial.md) · [العربية](historial.ar.md) · **Français** · [বাংলা](historial.bn.md) · [Português](historial.pt-BR.md) · [Русский](historial.ru.md) · [Bahasa Indonesia](historial.id.md)

# Mesures antérieures · Faro 0.2.x

Mesures du 12 décembre 2026, antérieures au [comparatif actuel](comparativa.fr.md). Elles sont conservées à titre d’archive ; les chiffres actuels figurent dans ce comparatif. Elles utilisent une méthode différente de l’actuelle, décrite dans [Comment on mesure](comparativa.fr.md#comment-on-mesure) ; leurs chiffres ne sont donc pas comparables à ceux de ce comparatif.

## Faro et Dolphin sur la même machine

### Faro 0.2.2 et Dolphin 26.08.3

Médianes du 12 décembre 2026. Avec 10 000 fichiers, Faro 0.2.2 a utilisé **59,22 MiB de mémoire proportionnelle en moins** que Dolphin, soit une réduction de 78,6 %. La PSS de Faro a oscillé entre 16,08 et 16,19 MiB et celle de Dolphin entre 75,29 et 75,42 MiB.

| Fichiers | Application | PSS (MiB) | RSS (MiB) | CPU initial (ms) | CPU au repos | Visible (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.2 | 13,20 | 34,36 | 30 | 0 % | 46,02 |
| 100 | Dolphin | 65,47 | 116,88 | 170 | 0 % | 224,48 |
| 10 000 | Faro 0.2.2 | 16,14 | 37,36 | 40 | 0 % | 44,84 |
| 10 000 | Dolphin | 75,36 | 126,62 | 525 | 0 % | 294,17 |

Le SHA-256 de Faro 0.2.2 était `b720806d681dc800d9ac067109d27b0379764256486fb068a5485c7712dfa624`. Le même exécutable de Dolphin a été utilisé dans les deux campagnes.

### Avant les changements · Faro 0.2.1 et Dolphin 26.08.3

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

### Méthode

Nous utilisons CachyOS x86-64 et Dolphin 26.08.3. Chaque campagne comprend 16 processus neufs, quatre par application et taille de dossier. Les séries inversent aussi bien l’ordre des tailles que celui des applications pour chaque taille. Il y a en outre quatre processus de calibration par campagne. Les profils sont temporaires et la session D-Bus est isolée. Les fenêtres de 1170 × 744 pixels démarrent en vue en icônes sur un Xvfb de 1440 × 960, sans compositeur. Les deux applications lisent les mêmes dossiers contenant 100 ou 10 000 fichiers texte vides dans un tmpfs, créés en ordre inverse. Les caches du système restent chauds.

- **Visible** mesure depuis l’instant précédant le lancement du processus jusqu’à l’apparition simultanée des noms ALFA.txt et BETA.txt et du compteur total. La calibration localise ou vérifie les zones découpées par OCR hors chronomètre. Pendant les séries, les pixels sont comparés toutes les 2 ms environ. On vérifie la position et la taille, le PID propriétaire de la fenêtre, le SHA-256 de `/proc/PID/exe`, la bibliothèque graphique et la persistance du contenu.
- **CPU initial** additionne le temps utilisateur et noyau de tous les fils d’exécution du processus jusqu’à cette même image. Il peut dépasser le temps réel en raison du travail en parallèle. Il est mesuré dans `/proc/PID/stat` avec une résolution de 10 ms par compteur.
- **CPU au repos** utilise la différence entre les compteurs après une attente de 0,8 s et pendant environ 1,5 s. 100 % équivaut à un cœur. Un zéro indique qu’aucune augmentation n’a été observée à cette résolution.
- **PSS** répartit la mémoire partagée entre les processus. **RSS** la compte en entier pour chaque processus. Les deux proviennent de trois lectures de `/proc/PID/smaps_rollup` espacées de 0,5 s. On prend la médiane de chaque processus, puis la médiane entre les séries.

Les chiffres couvrent le processus de la fenêtre. Sont exclus les services auxiliaires, le GPU, KWin, la configuration personnelle, la lecture à froid des disques, les miniatures réelles et les opérations réseau. Les pages partagées et la charge d’autres programmes peuvent modifier les résultats. Comparez les deux applications au sein de chaque campagne.

## Performances de Faro · 12 décembre 2026

Mesures de Faro 0.2.1 face à ses propres variantes.

### Faro 0.2.1 avec onglets et double volet

Avec 10 000 fichiers, Faro 0.2.1 a utilisé **18,91 MiB de mémoire proportionnelle (PSS)**. Les nouvelles fonctions ont ajouté 0,28 MiB par rapport à la version légère précédente dans ce test. La variation entre séries des deux clients SDL3 se chevauche. Les temps ne permettent pas d’affirmer que l’un soit plus rapide que l’autre. Les deux variantes GTK ont mis plus de temps et occupé plus de mémoire dans les huit séries avec 10 000 fichiers.

Médianes de 64 exécutions sur Xvfb, huit par ligne. Nous avons alterné l’ordre des quatre clients pour chaque taille de dossier. Le démarrage et l’entrée incluent le compteur exact de fichiers à l’écran. Les temps sont en millisecondes et la mémoire en MiB.

| Fichiers | Variante | Démarrage | Entrer | Filtrer | RSS | PSS |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Faro 0.2.1 | 58,03 | 8,18 | 4,31 | 34,41 | 15,96 |
| 100 | SDL3 `b6679d8` | 56,45 | 10,58 | 4,30 | 34,25 | 15,86 |
| 100 | GTK 4 avec Cairo | 207,51 | 34,61 | 14,57 | 177,70 | 130,44 |
| 100 | GTK 4 sans GL ni Vulkan | 138,46 | 35,17 | 21,33 | 59,78 | 35,14 |
| 10 000 | Faro 0.2.1 | 54,27 | 24,30 | 4,40 | 37,35 | 18,91 |
| 10 000 | SDL3 `b6679d8` | 58,98 | 26,40 | 4,36 | 37,03 | 18,63 |
| 10 000 | GTK 4 avec Cairo | 287,25 | 105,76 | 40,61 | 197,27 | 149,95 |
| 10 000 | GTK 4 sans GL ni Vulkan | 226,19 | 111,69 | 40,20 | 78,79 | 54,34 |

On a mesuré le processus principal dans une fenêtre de 1170 × 744 avec des fichiers vides dans un tmpfs et les caches du système chauds. Comparez les lignes d’une même campagne. La charge de la machine et la répartition des pages partagées changent d’un test à l’autre.

#### Deux dossiers de 10 000 fichiers

Sur cinq cycles dans le même processus, les deux volets visibles ont utilisé une médiane de **26,46 MiB PSS** et 44,59 MiB RSS. Sur cinq intervalles de repos de deux secondes, aucun tick de CPU n’a été enregistré. À la fermeture des vues, les moniteurs de dossiers sont revenus de six à quatre et les descripteurs sont restés à treize. La mémoire proportionnelle s’est stabilisée autour de 26,5 MiB au cours des trois derniers cycles et est restée au-dessus des 16,15 MiB de l’onglet de contrôle au début. À la sortie, le processus a été libéré.

#### Échange de fichiers

La copie par le presse-papiers a été vérifiée dans les deux sens avec Dolphin 26.08.3 sur un KWin virtuel. Le glisser-déposer dans les deux sens a été testé dans Sway sur Wayland et sur X11. Ces tests vérifient l’interopérabilité. Ils ne mesurent pas les performances de Dolphin ni celles de la session KDE personnelle.

---

### Première migration vers SDL3, révision `b6679d8`

Dans le test avec 10 000 fichiers, le client SDL3 a utilisé **15,18 MiB de mémoire proportionnelle** contre 143,05 MiB pour le client GTK 4 avec Cairo. Le contrôle supplémentaire de GTK avec GL et Vulkan désactivés a utilisé 52,91 MiB. L’écart s’est maintenu dans les six séries face aux deux variantes.

### Résultats sur X11 isolé

Médianes de six processus neufs par ligne. Chaque série a changé l’ordre des trois clients. Il y a eu 36 exécutions valides, en plus des calibrations. Les temps sont en millisecondes et les mémoires en MiB.

| Fichiers | Variante | Démarrage | Entrer | Filtrer | RSS | PSS |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | SDL3 | 46,72 | 8,50 | 4,33 | 34,20 | 14,16 |
| 100 | GTK 4 avec Cairo | 150,28 | 27,78 | 11,75 | 177,74 | 126,78 |
| 100 | GTK 4 sans GL ni Vulkan | 107,01 | 29,25 | 10,55 | 59,95 | 34,36 |
| 10 000 | SDL3 | 46,69 | 20,02 | 4,26 | 36,95 | 15,18 |
| 10 000 | GTK 4 avec Cairo | 220,99 | 82,00 | 40,81 | 197,28 | 143,05 |
| 10 000 | GTK 4 sans GL ni Vulkan | 178,44 | 91,39 | 40,81 | 79,21 | 52,91 |

Avec 10 000 entrées, les six mesures du client léger ont donné entre 43,02 et 51,50 ms de démarrage, 18,14 et 25,67 ms à l’entrée, et 3,78 et 4,83 ms au filtrage. Sa RSS a oscillé entre 36,84 et 37,11 MiB et la PSS entre 15,12 et 18,75 MiB. La mémoire proportionnelle répartit les pages partagées entre les processus et peut varier avec d’autres applications ouvertes.

### Méthode

- CachyOS x86-64, SDL 3.4.20, GTK 4.24.1. Xvfb de 1440 × 960 en 24 bits et fenêtre de 1170 × 744. Chaque processus a ouvert un profil temporaire propre. Les fichiers de test étaient vides dans un tmpfs et les caches du système ont été conservés.
- Le démarrage et l’entrée se terminent à l’affichage à l’écran des deux premiers noms triés et du total exact. La référence est calibrée par OCR hors chronomètre. Le filtrage se termine à l’affichage d’un résultat unique et de son compteur. Le script indique aussi quand le premier nom apparaît.
- Chaque donnée de mémoire utilise trois échantillons du processus principal pris au repos. Les services auxiliaires, le bureau complet, les bibliothèques d’images réelles et le stockage à froid sont exclus de cette comparaison.
- Le test fonctionnel de 10 000 fichiers vérifie en outre la première étiquette visible avant de déplacer le focus, en appuyant sur Origine et au retour depuis un autre dossier. Un dossier de contrôle avec un seul fichier fournit la référence.

### Wayland

Dans un compositeur wlroots isolé sur Xvfb avec Pixman, le client Wayland natif a ouvert un dossier, changé de taille, navigué au clavier et s’est fermé avec le bouton de la fenêtre à 100 % et à 150 %. Après navigation dans un dossier contenant un fichier, on a observé respectivement 14,25 et 21,39 MiB de PSS. Les projections mémoire du processus ne contenaient ni GTK, ni Qt, ni libdecor, ni GL, ni LLVM, ni Vulkan. Cette vérification ne mesure pas les temps sur KWin ni la consommation d’une galerie d’images.

### Exécutables vérifiés

| Client | SHA-256 de l’exécutable |
| --- | --- |
| SDL3 de la migration, révision `b6679d8` | `102a9e68683f95de823699b6d6f9c0dc5ba516ff5ec34654fd58afd89e4cda67` |
| Ancien GTK, révision `dd30b9a` | `e2adbc5c5b6ca51d69c10a88d00babe744384544a2685694bad2c0836b2d7a85` |

Les hachages identifient les binaires mesurés. Une compilation dans un autre chemin ou avec d’autres outils peut inclure des symboles de débogage différents.
