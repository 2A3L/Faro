[English](guia.en.md) · [中文](guia.zh-CN.md) · [हिन्दी](guia.hi.md) · [Español](guia.md) · [العربية](guia.ar.md) · **Français** · [বাংলা](guia.bn.md) · [Português](guia.pt-BR.md) · [Русский](guia.ru.md) · [Bahasa Indonesia](guia.id.md)

# Guide d’utilisation

Comment utiliser Faro : ouvrir des fichiers, voir des images, travailler avec les onglets et les volets, les raccourcis, les langues et la façon dont il protège vos données. Pour l’installer, consultez le [README](../readme/README.fr.md).

**Contenu :** [Ouvrir](#ouvrir) · [Voir les images](#voir-les-images) · [Galerie d’images](#galerie-dimages) · [Visites](#visites) · [Sélectionner en tapant](#sélectionner-en-tapant) · [Raccourcis](#raccourcis) · [Disques](#disques) · [Sélection à la souris](#sélection-à-la-souris) · [Travailler avec deux dossiers](#travailler-avec-deux-dossiers) · [Clavier et souris](#clavier-et-souris) · [Rechercher et personnaliser](#rechercher-et-personnaliser) · [Langues](#langues) · [Transferts et annulation](#transferts-et-annulation) · [Protection des données et limites](#protection-des-données-et-limites)

## Ouvrir

Cherchez **Faro** dans le menu des applications. Ouvrez un dossier par un double-clic ou sélectionnez un élément et appuyez sur **Entrée**. Les images s’ouvrent dans la [visionneuse de Faro](#voir-les-images). Les autres fichiers sont confiés à l’application associée à leur type dans le bureau. Le bouton droit sur un élément ouvre ses actions. Dans la galerie, dans les résultats d’une recherche dans les sous-dossiers et sur un lien symbolique, **Ouvrir l’emplacement** va au dossier qui contient le fichier, ou à celui de sa destination s’il s’agit d’un lien, et le laisse sélectionné. **Ouvrir avec Code** envoie les fichiers et dossiers sélectionnés à `code`. Pour un seul dossier, **Ouvrir un terminal ici** y lance Konsole. Si vous cliquez avec le bouton droit sur le fond, les deux options utilisent le dossier courant du volet. Vous pouvez aussi y afficher les fichiers cachés et actualiser la vue.

Vous pouvez aussi lancer Faro depuis un terminal. Sans arguments, il ouvre votre dossier personnel. S’il reçoit un fichier, il affiche le dossier qui le contient.

```sh
faro
faro ~/Descargas
```

## Voir les images

Sélectionnez une image et appuyez sur **Espace** pour la voir dans une carte au-dessus du dossier. **Entrée** ou un double-clic l’ouvrent dans la visionneuse, qui occupe la fenêtre de Faro. Les flèches, Pg préc et Pg suiv parcourent les images dans l’ordre et avec le filtre du dossier. Origine et Fin vont à la première et à la dernière. **Esc** revient au dossier avec l’image vue sélectionnée. Dans la carte, **Espace** la ferme aussi. Ouvrir et fermer la carte sans parcourir conserve la sélection que vous aviez. Pour sélectionner un fichier sans ouvrir la carte, utilisez **Ctrl + Espace**.

Dans la visionneuse, la molette zoome vers le pointeur et le glissement déplace l’image agrandie. **0** ajuste l’image à la fenêtre, **1** l’affiche en taille réelle et **+** et **−** changent le zoom. **R** tourne vers la droite et **Maj + R** vers la gauche. La rotation n’affecte que l’écran. **F** ou **F11** basculent le plein écran et **Esc** le quitte avant de fermer. Les zones transparentes s’affichent sur un damier.

Les actions sur les fichiers s’appliquent à l’image visible, même si vous en aviez plusieurs sélectionnées. **Suppr** demande confirmation et passe à la suivante. Si vous changez le nom, la visionneuse continue d’afficher la même photo. **Ctrl + C**, **Ctrl + X**, **F2** et **Ctrl + Z** fonctionnent comme dans le dossier. Le bouton droit ouvre le menu du fichier. **Ouvrir avec une autre application** la confie à l’application par défaut du bureau.

La visionneuse ouvre les formats du [tableau](../readme/README.fr.md#formats). Deux fils d’exécution lisent en arrière-plan et préparent aussi l’image précédente et la suivante à l’échelle de la fenêtre. Seule l’image courante conserve sa pleine résolution. Les images déjà vues sont conservées ajustées à la fenêtre, avec un plafond de 128 MiB, et la mémoire est libérée à la fermeture de la visionneuse. Les lectures simultanées partagent un budget de 1 GiB. La limite est de 256 MiB par fichier, 100 mégapixels et 32 767 pixels par côté. Les animations acceptent jusqu’à 192 MiB et 4 096 images. La visionneuse ne suit pas les liens symboliques. **Entrée** sur une image liée utilise l’application du système.

## Galerie d’images

Pour voir ensemble les images d’un dossier et de ses sous-dossiers, cliquez avec le bouton droit sur le dossier et choisissez **Voir les images**. Faro y entre et n’affiche que les images que la visionneuse peut ouvrir, en icônes et avec leur chemin relatif. Les dossiers, les autres fichiers et les liens symboliques sont exclus. Pour le dossier courant, utilisez le bouton **Images**, le troisième des boutons de vue en haut à droite, à côté d’**Icônes** et de **Liste**, ou bien **Ctrl + 3**, **Ctrl + G** ou **Voir les images** dans le menu du fond. **Ctrl + G** sert aussi à en sortir. **Icônes** et **Liste** (**Ctrl + 1** et **Ctrl + 2**) quittent la galerie. Le pied de fenêtre indique combien il y a d’images.

Chaque galerie commence avec **Tous** les sous-dossiers. Le réglage **Sous-dossiers** de la barre détermine le nombre de niveaux parcourus : **Aucun** n’affiche que le dossier, **1 niveau** ajoute ses sous-dossiers directs, et ainsi de suite. Utilisez **−** et **+** ou **Alt + −** et **Alt + +**. Depuis **Tous**, **−** passe au niveau immédiatement au-dessus de l’image la plus profonde. Quand la limite n’exclut plus aucun dossier, le réglage revient à **Tous**. Une limite plus basse réduit aussi la lecture. Si la place manque, le réglage n’affiche que le chiffre, et dans la barre la plus étroite il se passe du libellé et du **×**.

Avec le tri par **Nom**, la galerie va dossier par dossier : d’abord les images du dossier, puis celles de chaque sous-dossier, par ordre alphabétique. Chaque image d’un sous-dossier affiche son dossier sur une ligne et le nom du fichier en dessous. S’ils ne tiennent pas, le dossier conserve sa partie finale et le nom son début et son extension. **Espace**, **Entrée** et la visionneuse parcourent les images de la galerie dans leur ordre, et les actions sur les fichiers fonctionnent comme dans un dossier. **Ctrl + F** filtre sur le chemin visible. **Ctrl + molette** agrandit les miniatures. **Esc** retire d’abord l’avis ou la sélection, puis quitte la galerie. **Ctrl + G** et le **×** du réglage la quittent aussi. En sortant, on retrouve la vue précédente, en icônes ou en liste, dont héritent aussi les onglets ouverts depuis la galerie. Chaque onglet a sa galerie, et changer de dossier y met fin. La page **Images** du guide (**F1**) résume les raccourcis de la visionneuse et de la galerie.

Pour créer des dossiers ou des fichiers, quittez d’abord la galerie : à l’intérieur, on ne les verrait que s’il s’agissait d’images. **Coller**, en revanche, fonctionne. La galerie s’actualise quand une image est créée, déplacée, supprimée ou finit d’être écrite. La même limite que pour la recherche dans les sous-dossiers s’applique : elle ne suit pas les liens, et chaque lecture accepte jusqu’à 100 000 entrées et 8 192 sous-dossiers.

## Visites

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

## Sélectionner en tapant

Dans la vue des fichiers, tapez une initiale pour sélectionner la correspondance suivante, sans filtrer la liste. Par exemple, si vous avez déjà sélectionné **Album**, appuyez sur **A** pour passer à **Archives**. Répétez la lettre pour parcourir les correspondances de façon circulaire. Tapez plusieurs lettres à moins d’une seconde d’intervalle pour chercher un préfixe. La comparaison ignore les majuscules et les accents. Sans correspondance, la sélection est conservée. Appuyez sur **Entrée** pour ouvrir. Dans les champs de texte, vous pouvez continuer à écrire normalement.

## Raccourcis

**Emplacements → Raccourcis** réunit les liens créés dans Faro. Sélectionnez un dossier ou plusieurs éléments, cliquez avec le bouton droit et choisissez **Ajouter aux raccourcis**. Pour ouvrir un dossier dans un autre onglet, vous pouvez aussi utiliser le clic central.

Les liens sont enregistrés dans `$XDG_DATA_HOME/faro/Accesos directos`, normalement `~/.local/share/faro/Accesos directos`. Il n’est pas nécessaire de copier les fichiers. Si deux noms coïncident, Faro ajoute un numéro au nouveau lien. **F2** change le nom du raccourci et **Suppr** permet de le mettre à la corbeille. L’original est conservé. Si vous déplacez l’original, retirez l’ancien raccourci et ajoutez-le de nouveau à son nouvel emplacement. **Ouvrir l’emplacement** sur un raccourci montre l’original dans son dossier. L’étoile des Favoris continue d’épingler des dossiers individuels dans le volet latéral.

## Disques

Dans **Ordinateur**, un clic monte et ouvre un disque disponible. Pour choisir le mode d’accès, faites un clic droit sur le disque local ou sélectionnez-le et appuyez sur **Maj + F10**.

- **Monter** ouvre une fenêtre avec **Lecture** cochée. Cochez aussi **Écriture** pour créer, modifier ou supprimer des fichiers. Cliquez sur **Confirmer** et autorisez l’opération si le système le demande.
- **Démonter** demande confirmation. Fermez d’abord les fichiers utilisés sur le disque.
- **Réparer** vérifie le disque. S’il est monté, vous pouvez choisir **Démonter et vérifier**. Si des droits sont nécessaires, cliquez sur **Vérifier**. Si aucune erreur n’est détectée, Faro l’indique et ne propose pas de réparation.

Si le montage en écriture échoue, Faro ouvre **Réparer**. Vous pouvez essayer **Lecture seule** pour copier vos fichiers si cette option est disponible. La réparation ne démarre jamais automatiquement. Faites une sauvegarde, vérifiez le disque sélectionné, cochez la case de risque et cliquez sur **Réparer**.

Les options dépendent du format et des outils installés. Pour NTFS, la réparation de base sous Linux peut réinitialiser le journal. **Sous Windows** explique comment effectuer une vérification complète avec `chkdsk X: /f`, où `X` est la lettre de ce disque sous Windows.

## Sélection à la souris

Faites glisser depuis le fond ou depuis l’espace libre entre les éléments pour dessiner un rectangle. En liste, vous pouvez aussi commencer à droite des noms. Maintenez **Ctrl** pour ajouter à la sélection ou commencer sur une icône. Approchez le pointeur du bord supérieur ou inférieur pour faire défiler la vue. **Esc** rétablit la sélection précédente. Si vous voulez copier par glissement, commencez sur l’icône ou le nom du fichier.

## Travailler avec deux dossiers

Utilisez **Nouvel onglet** à côté de **Créer** pour dupliquer l’emplacement actif. Dans les petites fenêtres, le bouton s’abrège en **Onglet** ou en l’icône d’onglet avec un signe plus.

1. Ouvrez le dossier source et appuyez sur **F3** pour diviser l’onglet. Dans le second volet, utilisez **Ctrl + L** pour aller à la destination.
2. Avec **F6**, revenez à la source. Sélectionnez les fichiers et faites-les glisser vers l’autre volet. Vous pouvez aussi utiliser **Ctrl + C**, **F6** et **Ctrl + V**.
3. Si un nom est déjà pris, choisissez **Annuler**, **Ignorer** ou **Garder les deux**. La troisième option crée un nom libre comme `foto (copie 2).jpg`. Le fichier qui se trouvait déjà dans la destination est conservé.
4. **Ctrl + Z** annule le dernier élément terminé. **F3** ferme la division et laisse visible le volet qui a le focus.

La ligne de couleur identifie le volet actif. Chaque onglet conserve ses dossiers, filtres, sélections, mode d’affichage, historique et défilement. Vous pouvez ouvrir jusqu’à huit onglets, chacun avec un ou deux volets. Le clic central sur un dossier l’ouvre dans un autre onglet. Sur un onglet, il le ferme.

## Clavier et souris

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

**Ctrl + F** filtre le dossier visible. **Ctrl + Maj + F** parcourt les sous-dossiers en arrière-plan, jusqu’à 100 000 entrées ; s’il y en a davantage, il signale que les résultats sont partiels. Les deux ignorent les majuscules et les accents. Par exemple, `fotografia` trouve `Fotografía`. Une requête contenant `/` cherche dans le chemin relatif. Les résultats affichent ce chemin pour distinguer les noms répétés. Appuyez sur **Tab** ou **↓** pour passer aux fichiers et sur **Esc** pour quitter la recherche.

La recherche récursive évite de suivre les liens et limite chaque parcours à 100 000 entrées, 8 192 sous-dossiers, 32 niveaux et environ 48 MiB d’index estimés. Si la lecture reste incomplète, un avis est affiché. Le coût dépend de la taille de chaque arborescence ouverte. **F5** actualise les résultats.

Dans **Plus d’options → Apparence**, choisissez le thème clair ou sombre, l’accent menthe, bleu, lilas ou corail, trois densités et cinq tailles d’icônes. Utilisez les flèches pour les essayer, **Entrée** pour enregistrer et **Esc** pour annuler. Les préférences sont enregistrées dans `$XDG_CONFIG_HOME/faro/appearance.v1`, normalement `~/.config/faro/appearance.v1`. Les réglages rapides de zoom sont enregistrés immédiatement.

## Langues

Faro parle anglais, chinois simplifié, hindi, espagnol, arabe, français, bengali, portugais du Brésil, russe et indonésien, les dix langues les plus parlées selon Ethnologue (2025). Le premier démarrage utilise la langue du système : `LC_ALL`, `LC_MESSAGES` ou `LANG`, et la liste de préférences de `LANGUAGE`. Avec la locale `C` ou `POSIX`, il reste en espagnol, la langue d’origine. Si le système demande une langue que Faro n’a pas, il utilise l’anglais.

Pour la changer, ouvrez **Plus d’options → Langue**. Chaque langue apparaît sous son propre nom. Le changement s’applique immédiatement et est enregistré dans `~/.config/faro/language.v1`. Ce fichier prime sur l’environnement aux démarrages suivants ; si vous le supprimez, Faro suit de nouveau le système.

- Les traductions se trouvent dans [i18n/](../../i18n/), au format PO. `make pot` extrait de l’exécutable les 517 textes de l’interface vers `i18n/faro.pot`. À la compilation, [catalogo.py](../../tools/i18n/catalogo.py) convertit les `.po` en tables à l’intérieur même de l’exécutable : il n’y a ni fichiers à installer ni gettext à l’exécution. S’il manque une traduction, le texte est affiché en espagnol.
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
- Une copie n’apparaît dans sa destination que lorsque toutes ses données sont sur le disque. Lors de la copie d’un dossier, elles sont assurées par groupes de 32 fichiers et il est possible d’annuler entre un fichier et le suivant ; si un groupe échoue, rien n’est publié. Si vous copiez beaucoup de fichiers isolés, chacun est assuré séparément et cela prend plus de temps que de copier le dossier qui les contient.
- Les déplacements et renommages se limitent au même système de fichiers. Entre volumes, vous pouvez copier et vérifier le résultat avant de décider quoi faire de l’original.
- Un lot s’arrête à la première erreur et conserve les opérations déjà terminées. Esc demande l’annulation. Il n’interrompt pas une publication déjà achevée.
- La corbeille demande confirmation et laisse **Annuler** comme réponse par défaut. S’il n’y a pas de corbeille disponible, Faro conserve l’original et signale l’erreur.
- La copie conserve les données et les permissions de base des fichiers ordinaires. Elle ne réplique ni les ACL, ni les attributs étendus, ni les relations de liens physiques. Une arborescence en cours de modification concurrente ne constitue pas un instantané.
- Les miniatures sont calculées en arrière-plan, avec des limites de 24 MiB par fichier, 36 mégapixels et 16 384 pixels par côté. D’un RAW, seuls les 32 premiers MiB sont lus. Le cache des miniatures et des extraits a un budget de 8 MiB. Dans les très grandes grilles, la résolution des miniatures est ajustée. La mémoire de décodage transitoire est comptabilisée à part. L’extrait de texte se limite à 12 lignes et 1 024 octets. Le panneau évite de suivre les liens et d’ouvrir des fichiers spéciaux.
- À l’ouverture ou à la modification d’une entrée, Faro confronte son identité sur le disque à la sélection visible. Lors d’une création, d’un déplacement, d’une copie ou d’un renommage, il vérifie aussi le dossier de destination. Si un dossier est remplacé pendant une boîte de dialogue, l’opération est annulée. Une copie ou une coupe échouée abandonne l’ancien presse-papiers interne.

### Miniatures et aperçu

Des RAW d’appareil photo, on utilise l’aperçu intégré, orienté comme la photo. Les lecteurs isolés ne sont lancés qu’en cas de besoin, reçoivent un descripteur de fichier, travaillent sans réseau et ont des limites de ressources. Les vidéos de plus de 64 GiB et les PDF de plus de 64 MiB sont omis. Le lecteur utilisé par chaque format, et ce qui est affiché hors des limites, est indiqué dans le [tableau des formats](../readme/README.fr.md#formats).
