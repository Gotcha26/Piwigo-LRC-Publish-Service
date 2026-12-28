[Read the English version 🇬🇧](VIDEO-TOOLKIT-USER-GUIDE.md)

# Publier des vidéos avec Piwigo-LRC-Publish-Service

> **Pour qui** : les utilisateurs de Lightroom Classic qui veulent publier des vidéos dans leur galerie Piwigo, avec leurs photos.

---

## Fonctionnement

```mermaid
flowchart LR
    subgraph PC["Votre ordinateur"]
        LR["Lightroom Classic<br/>+ service de publication"]
        VT["Video Toolkit (facultatif)<br/>Python + FFmpeg"]
    end
    subgraph SRV["Votre serveur"]
        PW["Galerie Piwigo"]
        LC["Lightroom Companion<br/>(facultatif)"]
    end
    LR -->|photos et vidéos| PW
    LR <-.->|vidéos à compresser| VT
    LC -.->|licence Pro : affiche, détails, lecteur| PW
```

Les vidéos peuvent être publiées telles quelles. Le **Video Toolkit** est facultatif : il les compresse sur votre ordinateur avant l'envoi et crée leur image d'affiche.

Ce que fournit votre serveur Piwigo :

| Sur le serveur | Ce que vous obtenez |
| --- | --- |
| Fichiers vidéo acceptés (obligatoire) | Les vidéos sont publiées |
| Lightroom Companion avec une licence **Pro** | Affiche, dimensions et détails de la vidéo, configuration du serveur en un clic, lecteur intégré |
| Plugin VideoJS | Lecture des vidéos, si vous n'avez pas de lecteur intégré |

Une licence Pro n'est **pas** nécessaire pour publier des vidéos.

---

## Avant de commencer

### Sur votre serveur Piwigo

1. Autorisez les fichiers vidéo :
   - avec [Lightroom Companion](https://fr.piwigo.org/ext/index.php?eid=1088) Pro : dans les réglages du service de publication, cliquez sur **Infos serveur**, puis sur **Activer la prise en charge vidéo** ;
   - sinon : dans `local/config/config.inc.php`, ajoutez `$conf['upload_form_all_types'] = true;` et les extensions vidéo (par exemple `mp4`) à `$conf['file_ext']`.
2. Sans le lecteur intégré, installez et activez le plugin [VideoJS](https://fr.piwigo.org/ext/index.php?eid=610).

### Sur votre ordinateur (pour le Video Toolkit seulement)

Le Video Toolkit est inclus dans le service de publication. Il vous reste à installer les outils qu'il utilise :

| Outil | Rôle | Téléchargement |
| --- | --- | --- |
| **Python 3.8+** | Exécute le Video Toolkit | [python.org](https://www.python.org/downloads/) |
| **FFmpeg** (inclut FFprobe) | Lit et compresse les vidéos | [ffmpeg.org](https://ffmpeg.org/download.html) |
| **ExifTool** (facultatif) | Copie le GPS, la date et les mots-clés dans le fichier compressé | [exiftool.org](https://exiftool.org/) |

Sous Windows, dans un terminal :

```cmd
winget install Python.Python.3
winget install Gyan.FFmpeg
winget install OliverBetz.ExifTool
```

Pour macOS, Linux et l'installation manuelle, voir [INSTALL.md](INSTALL.md) (en anglais).

---

## Réglages dans Lightroom

Ouvrez les réglages du service de publication (clic droit sur le service, **Modifier les paramètres**), puis **Paramètres vidéo**. Les libellés ci-dessous sont ceux de l'interface française ; avant la version 100.0.0, l'interface est en anglais.

![Paramètres vidéo dans Lightroom](../docs/images/fr/config-4-fr.png)

| Réglage | Par défaut | Effet |
| --- | --- | --- |
| Inclure les fichiers vidéo dans les publications | Activé | Désactivé, les vidéos sont écartées de la publication |
| Activer Video Toolkit (transcodage local) | Désactivé | Désactivé, les fichiers d'origine sont envoyés |
| Préréglage par défaut | Moyenne (720p) | Qualité de toutes les vidéos ; une collection peut la remplacer |
| Accélération matérielle | Auto | Utilise la carte graphique quand c'est possible |
| Générer l'affiche (JPG) | Activé | Crée l'image de couverture de la vidéo |
| Affiche à | 10 % | Position de cette image dans la vidéo |
| Avancé - Chemins des outils | vide | Laisser vide pour la détection automatique |
| Fichier de préréglages | intégrés | Votre propre `presets.json`, si vous en avez un |

Cocher **Activer Video Toolkit** vérifie aussitôt les outils. **Vérifier les outils** relance la vérification et renseigne les chemins trouvés. Chaque chemin dispose d'un bouton de téléchargement.

---

## Choisir un préréglage

| Préréglage | Taille maximale | Au plus environ | Usage conseillé |
| --- | --- | --- | --- |
| Petite (480p) | 854×480 | 8 Mo/min | Petit hébergement, consultation sur mobile |
| Moyenne (720p) | 1280×720 | 23 Mo/min | La plupart des galeries (par défaut) |
| Grande (1080p) | 1920×1080 | 46 Mo/min | HD |
| Très grande (1440p) | 2560×1440 | 92 Mo/min | Sources 2K |
| XXL (2160p) | 3840×2160 | 180 Mo/min | 4K |
| Origine (sans transcodage) | inchangée | taille de la source | Fichiers déjà adaptés au web |

- Une vidéo n'est jamais agrandie.
- Une vidéo H.264 (non HDR) qui tient déjà dans le préréglage est copiée sans réencodage : son poids reste celui de la source, qui peut dépasser la valeur ci-dessus.
- **Origine** ne réencode pas : une vidéo HEVC reste en HEVC et peut ne pas être lue par tous les navigateurs.

> **Version 3.0.0 uniquement :** n'utilisez pas **Origine** (affiché *Origin* dans cette version), ce préréglage peut détruire des fichiers vidéo sur votre ordinateur. Corrigé dans la version suivante.

---

## Quand vous cliquez sur Publier

1. Le service de publication vérifie que votre serveur accepte les vidéos. Sinon, un message explique pourquoi et les photos sont tout de même publiées.
2. Avec le Video Toolkit, un message annonce le traitement. **Lightroom peut sembler figé** jusqu'à la fin. Les vidéos HDR sont converties en couleurs standard (sauf avec le préréglage Origine), ce qui peut prendre plusieurs minutes chacune.
3. Les vidéos qui dépassent la limite d'envoi du serveur sont envoyées par morceaux. Sans Lightroom Companion, cette limite est inconnue et supposée de 2 Mo.
4. Avec Lightroom Companion Pro, l'affiche et les détails de la vidéo sont envoyés aussi.

À partir de la version 100.0.0, les fichiers compressés sont écrits dans un dossier temporaire et vos vidéos d’origine ne sont jamais modifiées. Le toolkit conserve un petit dossier `.vtk` à côté de chaque vidéo traitée. Republier une vidéo la traite à nouveau.

---

## Bon à savoir

- **Espace serveur :** 10 vidéos de 100 Mo occupent 1 Go de votre quota.
- **Petit hébergement :** choisissez Petite ou Moyenne, et publiez peu de vidéos à la fois.
- **Sans ExifTool**, une vidéo compressée peut perdre sa position GPS, sa date de prise de vue, son titre et ses mots-clés.
- **Republier une grosse vidéo :** envoyée par morceaux, Piwigo la retrouve par son nom de fichier. Si ce nom a changé (autre préréglage), une nouvelle vidéo est créée et l'ancienne reste en ligne.
- **Envoi interrompu d'une grosse vidéo :** Piwigo garde les morceaux déjà reçus. Vérifiez la vidéo après un nouvel essai.

---

## Dépannage

| Problème | Que faire |
| --- | --- |
| « Envoi vidéo bloqué » | Le serveur n'accepte pas les vidéos : voir [Sur votre serveur Piwigo](#sur-votre-serveur-piwigo) |
| « Publication vidéo désactivée » | Cochez **Inclure les fichiers vidéo dans les publications** |
| La vérification des outils échoue | Installez l'outil manquant, ou indiquez son chemin sous **Avancé - Chemins des outils** |
| La vidéo est en ligne mais ne se lit pas | Installez VideoJS ; pour une vidéo HEVC, choisissez un autre préréglage qu'Origine |
| Pas d'affiche | Il faut le Video Toolkit et Lightroom Companion Pro |
| Mauvaise image d'affiche | Modifiez **Affiche à** (par exemple 5 à 20 %) |
| GPS ou date absents | Installez ExifTool |
