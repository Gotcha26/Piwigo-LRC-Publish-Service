[Lire la version FR 🇫🇷](LISEZMOI.md)

<p align="center">
<img src="docs/images/logo.png" width="110" alt="Piwigo-LRC-Publish-Service logo">
</p>

<h1 align="center">Piwigo-LRC-Publish-Service</h1>

<p align="center"><i>Never leave Lightroom to post your content!</i></p>

**Piwigo-LRC-Publish-Service** is a Publish Service for Lightroom Classic that publishes your photos and videos to a [Piwigo](https://piwigo.org/) gallery, without having to open it. Handy!

---

## About this fork

This is an independent fork of [Piwigo/PiwigoPublish-lrc-plugin](https://github.com/Piwigo/PiwigoPublish-lrc-plugin), created by Fiona Boston. It diverged in October 2026, starting from upstream version `20260920.36`. It has its own releases, version numbers and issue tracker: please report problems with this fork [here](https://github.com/Gotcha26/Piwigo-LRC-Publish-Service/issues), not to the original project.

Compared with the original plugin (version 3.0.3, December 2026):

- **Video publishing**, with optional compression (Video Toolkit) before upload to your gallery (see [Publishing videos](#publishing-videos)).
- **Your language**: the interface can be translated, and French is included (see [Languages](#languages)).
- **Private albums stay private**: a new album keeps the visibility set on its collection, instead of first taking the one of its parent album.
- **Sign in your way**: with a personal API key or with your Piwigo user name and password, and with an administrator account, not only the webmaster (see [Signing in](#signing-in)).
- **Clean format changes**: republish a PNG as a JPEG and the file on the server follows (see [Changing the export format](#changing-the-export-format-of-a-published-service)).
- **Automated tests** run on every change before it is merged.

---

## Screenshots

<sub>Click a screenshot to enlarge it. Taken with the French interface.</sub>

<p align="center">
<a href="docs/images/fr/gestion-fr.png"><img src="docs/images/fr/gestion-fr.png" width="600" alt="Plug-in Manager"></a><br>
<sub>Plug-in Manager</sub>
</p>

| Several services at once | Extra options | Connecting to the gallery |
| :---: | :---: | :---: |
| [![Several services at once](docs/images/fr/multiservices-fr.png)](docs/images/fr/multiservices-fr.png) | [![Extra options](docs/images/fr/options-sup-fr.png)](docs/images/fr/options-sup-fr.png) | [![Connecting to the gallery](docs/images/fr/config-1-fr.png)](docs/images/fr/config-1-fr.png) |
| **Albums, metadata and keywords** | **Album association and synchronisation** | **Video settings** |
| [![Albums, metadata and keywords](docs/images/fr/config-2-fr.png)](docs/images/fr/config-2-fr.png) | [![Album association and synchronisation](docs/images/fr/config-3-fr.png)](docs/images/fr/config-3-fr.png) | [![Video settings](docs/images/fr/config-4-fr.png)](docs/images/fr/config-4-fr.png) |

<p align="center"><sub>Click a screenshot to enlarge it.</sub></p>

---

## Installation

1. Download `Piwigo-LRC-Publish-Service-vX.Y.Z.zip` from the [latest release](https://github.com/Gotcha26/Piwigo-LRC-Publish-Service/releases/latest) and unzip it. Do **not** use the "Source code" archives: they are development copies, with update checks disabled.
2. Quit Lightroom Classic if it is open.
3. **Coming from the original plugin or an earlier version?** Replace your `piwigoPublish.lrplugin` folder with the new one. Your publish services **are** kept. Coming from the original plugin 3.x, which signs in with an API key, the key stored in your publish service is used as it is.
4. **First installation?** Start Lightroom, open *File > Plug-in Manager*, click **Add** and select the `piwigoPublish.lrplugin` folder.

You need a Piwigo gallery and an **administrator** or **webmaster** account on it.

---

## Signing in

A publish service signs in to Piwigo in one of two ways, chosen in its settings:

- **API key** (Piwigo 16.1 or later). Each person creates their own key in their Piwigo profile and publishes under their own account. Nobody shares a password, and a key can be revoked without affecting the others.
- **User name and password**, for older versions of Piwigo. Services set up before keep working this way, with nothing to change.

To sign in with a key:

1. In the publish service settings, enter the address of your gallery and click **Get an API key...**: your Piwigo profile opens in the browser.
2. In **API Keys**, create a key and choose how long it stays valid.
3. Piwigo shows the **ID** and the **secret** of the new key. Copy each one into its field in Lightroom. The secret is shown only once.
4. Click **Check Connection**. The user name is read from the key.

When a key expires or is revoked, Piwigo refuses it and the plugin tells you: create a new key and enter it in the service settings.

A key gives the rights of its account, no more. Publishing needs an administrator or webmaster account. The extras of *Lightroom Companion* (video details, format alignment, photo order) are reserved to the webmaster by that plugin.

---

## Languages

The Publish Service follows the language of Lightroom Classic. English and French are included, and it can be translated into any other language Lightroom is available in:

1. In the `piwigoPublish.lrplugin` folder, copy `TranslatedStrings_en.txt` to `TranslatedStrings_xx.txt`, where `xx` is the language code (`de`, `es`, `it`…).
2. Translate the text on the right of each `=`, keeping the keys on the left.
3. Restart Lightroom.

New translations are welcome: [open an issue](https://github.com/Gotcha26/Piwigo-LRC-Publish-Service/issues) with your file, or to ask for a language.

---

## Documentation

The basics (connecting to your gallery, publishing, managing albums) are covered by the [wiki of the original project](https://github.com/Piwigo/PiwigoPublish-lrc-plugin/wiki). It describes the original plugin, so where this fork behaves differently, this page and the [release notes](https://github.com/Gotcha26/Piwigo-LRC-Publish-Service/releases) take precedence.

### Server plugins

Publishing photos needs nothing extra on the server. Some features do:

| Feature | Needed on your Piwigo server |
| --- | --- |
| Video publishing | A server that accepts video files (see [below](#publishing-videos)) |
| Video poster, dimensions and details, one-click server setup, built-in player | [***Lightroom Companion***](https://fr.piwigo.org/ext/index.php?eid=1088) with a **Pro** licence |
| Server file renamed after a format change | ***Lightroom Companion*** (the Free edition is enough) |
| Custom sort order synchronisation | An up-to-date ***Lightroom Companion*** (the Free edition is enough), or the ***PiwigoPublish*** server plugin from the original project |

### Synchronising the photo order

Changing only the order of the photos does not make Lightroom send anything to Piwigo. After reordering, mark at least one photo of the collection to republish, then publish: the order of the whole album is sent.

### Publishing videos

1. Make your Piwigo server accept videos:
   - with a ***Lightroom Companion*** Pro licence: in the publish service settings, use **Server Info > Enable Video Support**;
   - otherwise: in `local/config/config.inc.php`, set `$conf['upload_form_all_types'] = true;` and add the video extensions (such as `mp4`) to `$conf['file_ext']`.
2. To play videos in the gallery without the Pro licence, install the ***VideoJS*** plugin on Piwigo.
3. Optional: to compress videos before upload, set up the ***Video Toolkit*** bundled with the Publish Service. It needs Python and FFmpeg: see [its installation guide](video-toolkit/INSTALL.md) and [user guide](video-toolkit/VIDEO-TOOLKIT-USER-GUIDE.md).

---

## Changing the export format of a published service

Republishing a photo replaces it on Piwigo in place: it keeps its Piwigo id, albums, comments and links. Piwigo itself, however, writes the new content to the **existing** file on the server, so after a format change (for example PNG to JPEG) the server file kept its old extension — a `.png` file containing a JPEG image. Tools that read the extension then build image URLs that do not exist.

- **With the Lightroom Companion plugin** installed and active on your Piwigo server (the Free edition is enough), the Publish Service now renames the server file to match its new format right after each republish, and the photo keeps its Piwigo id.
- **Without it**, photos are still updated as before, and one message at the end of the publish tells you how many photos kept their old extension.
- **Photos already affected** can be fixed with *Library > Plug-in Extras > Piwigo-LRC-Publish-Service Extra Options > Check Image Formats on Piwigo*. It only looks at the photos published by the selected service, lists those whose file extension no longer matches their format, and aligns them on confirmation. It needs the Lightroom Companion plugin.

---

## Sharing the log file in a bug report

The Publish Service log (`PiwigoPublishPlugin.log`) masks your Piwigo password, the secret of your API key, the `pwg_token` and the session cookies (`****`) before writing requests, parameters, headers or server responses.

**Logs written by earlier versions may contain your password in clear** (it was logged when a connection failed). Delete the old log file before sharing it, or check it first and remove any `password=...` line. Its location:

- Windows: `%USERPROFILE%\AppData\Local\Adobe\Lightroom\Logs\LrClassicLogs\PiwigoPublishPlugin.log` (Lightroom Classic 14 and later) or `%USERPROFILE%\Documents\LrClassicLogs\PiwigoPublishPlugin.log` (earlier versions)
- macOS: `~/Library/Logs/Adobe/Lightroom/LrClassicLogs/PiwigoPublishPlugin.log` (Lightroom Classic 14 and later) or `~/Documents/LrClassicLogs/PiwigoPublishPlugin.log` (earlier versions)

---

## FAQ

**Do I have to remove the original plugin?**
Yes. Both share the same module identifier, so replace one with the other rather than installing them side by side.

**Do I need Lightroom Companion to publish photos?**
No. It is only needed for the features listed under [Server plugins](#server-plugins).

---

## Credits

Original author: **Fiona Boston**, who created PiwigoPublish. Maintainer of Piwigo-LRC-Publish-Service: [Julien Moreau (Gotcha)](https://julien-moreau.fr/).

Thanks to:

- [All the contributors to Piwigo](https://piwigo.org/)
- [Jeffrey Friedl for JSON.lua](http://regex.info/blog/lua/json)
- [Bastian Machek and his Immich plugin](https://github.com/bmachek/lrc-immich-plugin)
- [Min Idzelis and his Immich plugin](https://github.com/midzelis/mi.Immich.Publisher)

---

## License

With the exception of JSON.lua, Copyright 2010-2017 Jeffrey Friedl, which is released under a Creative Commons CC-BY "Attribution" License: http://creativecommons.org/licenses/by/3.0/deed.en_US, this software is released under the GNU General Public License version 3 as published by the Free Software Foundation.

This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.

You should have received a copy of the GNU General Public License along with this program.  If not, see <https://www.gnu.org/licenses/>.

---

##### Quick links:
| Resource | Link |
|---|---|
| Project | https://github.com/Gotcha26/Piwigo-LRC-Publish-Service |
| Releases | https://github.com/Gotcha26/Piwigo-LRC-Publish-Service/releases |
| Original project | https://github.com/Piwigo/PiwigoPublish-lrc-plugin |
| Lightroom Companion | https://fr.piwigo.org/ext/index.php?eid=1088 |
| Author | Gotcha (Julien Moreau) — https://julien-moreau.fr |
