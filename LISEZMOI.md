[Read the EN version 🇬🇧](README.md)

<p align="center">
<img src="docs/images/logo.png" width="110" alt="Logo Piwigo-LRC-Publish-Service">
</p>

<h1 align="center">Piwigo-LRC-Publish-Service</h1>

<p align="center"><i>Ne quittez plus Lightroom pour poster votre contenu !</i></p>

**Piwigo-LRC-Publish-Service** est un service de publication pour Lightroom Classic qui publie vos photos et vidéos vers une galerie [Piwigo](https://fr.piwigo.org/), sans avoir à ouvrir ce dernier. Pratique !


---

## À propos de ce fork

> Ce projet est un fork indépendant de [Piwigo/PiwigoPublish-lrc-plugin](https://github.com/Piwigo/PiwigoPublish-lrc-plugin), créé par Fiona Boston. Il s'en est séparé en octobre 2026, à partir de la version `20260920.36`. Il a ses propres versions, sa propre numérotation et son propre suivi des problèmes : signalez les soucis rencontrés avec ce fork [ici](https://github.com/Gotcha26/Piwigo-LRC-Publish-Service/issues), et non au projet d'origine.

Par rapport au plugin d'origine (version 3.0.3, décembre 2026) :

- **La publication de vidéos**, avec compression facultative (VTK) avant envoi vers le plugin pour Piwigo : Lightroom Companion (voir [Publier des vidéos](#publier-des-vidéos)).
- **Votre langue** : l'interface est traduisible, et le français est déjà inclus (voir [Langues](#langues)).
- **Un album privé reste privé** : un nouvel album garde la visibilité réglée sur sa collection, au lieu de reprendre d'abord celle de son album parent.
- **La connexion de votre choix** : avec une clé d'API personnelle ou avec votre identifiant et votre mot de passe Piwigo, et avec un compte administrateur, pas seulement le webmestre (voir [Se connecter](#se-connecter)).
- **Des changements de format propres** : republiez un PNG en JPEG, le fichier sur le serveur suit (voir [Changer le format d'export](#changer-le-format-dexport-dun-service-publié)).
- **Des tests automatiques** passent sur chaque changement avant son intégration.

---

## Visuels

<sub>Cliquez sur une capture pour l'agrandir.</sub>

<p align="center">
<a href="docs/images/fr/gestion-fr.png"><img src="docs/images/fr/gestion-fr.png" width="600" alt="Gestionnaire de modules externes"></a><br>
<sub>Gestionnaire de modules externes</sub>
</p>

| Plusieurs services à la fois | Options supplémentaires | Connexion à la galerie |
| :---: | :---: | :---: |
| [![Plusieurs services à la fois](docs/images/fr/multiservices-fr.png)](docs/images/fr/multiservices-fr.png) | [![Options supplémentaires](docs/images/fr/options-sup-fr.png)](docs/images/fr/options-sup-fr.png) | [![Connexion à la galerie](docs/images/fr/config-1-fr.png)](docs/images/fr/config-1-fr.png) |
| **Albums, métadonnées et mots-clés** | **Association d'albums et synchronisation** | **Paramètres vidéo** |
| [![Albums, métadonnées et mots-clés](docs/images/fr/config-2-fr.png)](docs/images/fr/config-2-fr.png) | [![Association d'albums et synchronisation](docs/images/fr/config-3-fr.png)](docs/images/fr/config-3-fr.png) | [![Paramètres vidéo](docs/images/fr/config-4-fr.png)](docs/images/fr/config-4-fr.png) |

<p align="center"><sub>Cliquez sur une capture pour l'agrandir.</sub></p>

---

## Installation

1. Téléchargez `Piwigo-LRC-Publish-Service-vX.Y.Z.zip` depuis la [dernière version publiée](https://github.com/Gotcha26/Piwigo-LRC-Publish-Service/releases/latest) et décompressez-le. N'utilisez **pas** les archives « Source code » : ce sont des copies de développement, sans vérification des mises à jour.
2. Quittez Lightroom Classic s'il était ouvert.
3. **Vous venez du plugin d'origine ou d'une version antérieure ?** Remplacez votre dossier `piwigoPublish.lrplugin` par le nouveau. Vos services de publication **sont** conservés. Si vous venez du plugin d'origine en 3.x, qui se connecte avec une clé d'API, la clé enregistrée dans votre service de publication est utilisée telle quelle.
4. **Première installation ?** Lancez Lightroom, ouvrez *Fichier > Gestionnaire de modules externes*, cliquez sur **Ajouter** et sélectionnez le dossier `piwigoPublish.lrplugin`.

Il vous faut une galerie Piwigo et un compte **administrateur** ou **webmestre** sur celle-ci.

---

## Se connecter

Un service de publication se connecte à Piwigo de l'une de ces deux façons, au choix dans ses réglages :

- **Clé d'API** (Piwigo 16.1 ou plus récent). Chacun crée sa propre clé dans son profil Piwigo et publie sous son propre compte. Personne ne partage de mot de passe, et une clé se révoque sans toucher aux autres.
- **Identifiant et mot de passe**, pour les versions plus anciennes de Piwigo. Les services déjà configurés continuent de fonctionner ainsi, sans rien changer.

Pour se connecter avec une clé :

1. Dans les réglages du service de publication, saisissez l'adresse de votre galerie et cliquez sur **Obtenir une clé d'API...** : votre profil Piwigo s'ouvre dans le navigateur.
2. Dans **Clés d'API**, créez une clé et choisissez sa durée de validité.
3. Piwigo affiche l'**identifiant** et le **secret** de la nouvelle clé. Copiez chacun dans son champ dans Lightroom. Le secret n'est affiché qu'une fois.
4. Cliquez sur **Tester la connexion**. Le nom d'utilisateur est lu dans la clé.

Quand une clé expire ou est révoquée, Piwigo la refuse et le plugin vous le dit : créez une nouvelle clé et saisissez-la dans les réglages du service.

Une clé donne les droits de son compte, pas davantage. Publier demande un compte administrateur ou webmestre. Les compléments de *Lightroom Companion* (détails des vidéos, alignement du format, ordre des photos) sont réservés au webmestre par ce plugin.

---

## Langues

Le service de publication suit la langue de Lightroom Classic. L'anglais et le français sont inclus, et il peut être traduit dans toute autre langue proposée par Lightroom :

1. Dans le dossier `piwigoPublish.lrplugin`, copiez `TranslatedStrings_en.txt` sous le nom `TranslatedStrings_xx.txt`, où `xx` est le code de la langue (`de`, `es`, `it`…).
2. Traduisez le texte à droite de chaque `=`, sans toucher aux clés à gauche.
3. Relancez Lightroom.

Les nouvelles traductions sont les bienvenues : [ouvrez une demande](https://github.com/Gotcha26/Piwigo-LRC-Publish-Service/issues) avec votre fichier ou demande.

---

## Documentation

Les bases (connexion à la galerie, publication, gestion des albums) sont décrites dans le [wiki du projet d'origine](https://github.com/Piwigo/PiwigoPublish-lrc-plugin/wiki) (en anglais). Il décrit le plugin d'origine : lorsque ce fork se comporte différemment, cette page et les [notes de version](https://github.com/Gotcha26/Piwigo-LRC-Publish-Service/releases) font foi.

### Plugins serveur

Publier des photos ne demande rien de plus sur le serveur. Certaines fonctions, si :

| Fonction | Nécessaire sur votre serveur Piwigo |
| --- | --- |
| Publication de vidéos | Un serveur qui accepte les fichiers vidéo (voir [plus bas](#publier-des-vidéos)) |
| Vignette, dimensions et détails des vidéos, configuration du serveur en un clic, lecteur intégré | [***Lightroom Companion***](https://fr.piwigo.org/ext/index.php?eid=1088) avec une licence **Pro** |
| Renommage du fichier serveur après un changement de format | ***Lightroom Companion*** (l'édition Free suffit) |
| Synchronisation de l'ordre de tri personnalisé | ***Lightroom Companion*** à jour (l'édition Free suffit), ou le plugin serveur ***PiwigoPublish*** du projet d'origine |

### Synchroniser l'ordre des photos

Changer seulement l'ordre des photos ne déclenche aucun envoi vers Piwigo. Après avoir réordonné, marquez au moins une photo de la collection à republier, puis publiez : l'ordre de tout l'album est envoyé.

### Publier des vidéos

1. Faites accepter les vidéos par votre serveur Piwigo :
   - avec une licence Pro de ***Lightroom Companion*** : dans les réglages du service de publication, utilisez **Infos serveur > Activer la prise en charge vidéo** ;
   - sinon : dans `local/config/config.inc.php`, mettez `$conf['upload_form_all_types'] = true;` et ajoutez les extensions vidéo (comme `mp4`) à `$conf['file_ext']`.
2. Pour lire les vidéos dans la galerie sans licence Pro, installez le plugin ***VideoJS*** sur Piwigo.
3. Facultatif : pour compresser les vidéos avant envoi, mettez en place le ***Video Toolkit*** fourni avec le service de publication. Il nécessite Python et FFmpeg : voir son [guide d'installation](video-toolkit/INSTALL.md) et son [guide d'utilisation](video-toolkit/VIDEO-TOOLKIT-USER-GUIDE.fr.md).

---

## Changer le format d'export d'un service publié

Republier une photo la remplace sur Piwigo : elle conserve son identifiant Piwigo, ses albums, ses commentaires et ses liens. Piwigo écrit cependant le nouveau contenu dans le fichier **existant** du serveur. Après un changement de format (de PNG vers JPEG, par exemple), le fichier gardait donc son ancienne extension : un fichier `.png` contenant une image JPEG. Les outils qui se fient à l'extension construisent alors des adresses d'images qui n'existent pas.

- **Avec le plugin *Lightroom Companion*** installé et actif sur votre serveur (l'édition Free suffit), le fichier serveur est renommé selon son nouveau format juste après chaque republication, et la photo garde son identifiant Piwigo.
- **Sans lui**, les photos sont mises à jour comme d'habitude, et un message en fin de publication indique combien ont gardé leur ancienne extension.
- **Les photos déjà concernées** se corrigent avec *Bibliothèque > Extras du plug-in > Options supplémentaires Piwigo-LRC-Publish-Service > Vérifier les formats d'image sur Piwigo*. La commande n'examine que les photos publiées par le service sélectionné, liste celles dont l'extension ne correspond plus au format, puis les aligne après confirmation. Elle nécessite *Lightroom Companion*.

---

## Partager le journal dans un rapport de bogue

Le journal du service de publication (`PiwigoPublishPlugin.log`) masque (`****`) votre mot de passe Piwigo, le secret de votre clé d'API, le `pwg_token` et les cookies de session avant d'écrire les requêtes, paramètres, en-têtes ou réponses du serveur.

**Les journaux écrits par des versions antérieures peuvent contenir votre mot de passe en clair** (il était consigné lorsqu'une connexion échouait). Supprimez l'ancien fichier avant de le partager, ou vérifiez-le et retirez toute ligne `password=...`. Son emplacement :

- Windows : `%USERPROFILE%\AppData\Local\Adobe\Lightroom\Logs\LrClassicLogs\PiwigoPublishPlugin.log` (Lightroom Classic 14 et suivants) ou `%USERPROFILE%\Documents\LrClassicLogs\PiwigoPublishPlugin.log` (versions antérieures)
- macOS : `~/Library/Logs/Adobe/Lightroom/LrClassicLogs/PiwigoPublishPlugin.log` (Lightroom Classic 14 et suivants) ou `~/Documents/LrClassicLogs/PiwigoPublishPlugin.log` (versions antérieures)

---

## FAQ

**Faut-il retirer le plugin d'origine ?**
Oui. Les deux partagent le même identifiant de module : remplacez l'un par l'autre plutôt que de les installer côte à côte.

**Lightroom Companion est-il nécessaire pour publier des photos ?**
Non. Il ne sert qu'aux fonctions listées dans [Plugins serveur](#plugins-serveur).

---

## Crédits

Autrice originale : **Fiona Boston**, créatrice de PiwigoPublish. Mainteneur de Piwigo-LRC-Publish-Service : [Julien Moreau (Gotcha)](https://julien-moreau.fr/).

Merci à :

- [L'ensemble des contributeurs de Piwigo](https://fr.piwigo.org/)
- [Jeffrey Friedl pour JSON.lua](http://regex.info/blog/lua/json)
- [Bastian Machek et son plugin Immich](https://github.com/bmachek/lrc-immich-plugin)
- [Min Idzelis et son plugin Immich](https://github.com/midzelis/mi.Immich.Publisher)

---

## Licence

Ce logiciel est distribué sous la [GNU General Public License](license.md), version 3 ou ultérieure, sans aucune garantie. Exception : `JSON.lua` (Copyright 2010-2017 Jeffrey Friedl), sous licence [Creative Commons CC-BY](http://creativecommons.org/licenses/by/3.0/deed.fr).

---

##### Liens rapides :
| Ressource | Lien |
|---|---|
| Projet | https://github.com/Gotcha26/Piwigo-LRC-Publish-Service |
| Versions | https://github.com/Gotcha26/Piwigo-LRC-Publish-Service/releases |
| Projet d'origine | https://github.com/Piwigo/PiwigoPublish-lrc-plugin |
| Lightroom Companion | https://fr.piwigo.org/ext/index.php?eid=1088 |
| Auteur | Gotcha (Julien Moreau) — https://julien-moreau.fr |
