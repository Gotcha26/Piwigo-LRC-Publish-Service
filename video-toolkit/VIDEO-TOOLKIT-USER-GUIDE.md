[Lire la version FR 🇫🇷](VIDEO-TOOLKIT-USER-GUIDE.fr.md)

# Publishing videos with Piwigo-LRC-Publish-Service

> **Who this is for**: Lightroom Classic users who want to publish videos to their Piwigo gallery alongside photos.

---

## How it works

```mermaid
flowchart LR
    subgraph PC["Your computer"]
        LR["Lightroom Classic<br/>+ Publish Service"]
        VT["Video Toolkit (optional)<br/>Python + FFmpeg"]
    end
    subgraph SRV["Your server"]
        PW["Piwigo gallery"]
        LC["Lightroom Companion<br/>(optional)"]
    end
    LR -->|photos and videos| PW
    LR <-.->|videos to compress| VT
    LC -.->|Pro licence: poster, details, player| PW
```

Videos can be published as they are. The **Video Toolkit** is optional: it compresses them on your computer before upload and creates their poster image.

What your Piwigo server provides:

| On the server | What you get |
| --- | --- |
| Video files accepted (required) | Videos are published |
| Lightroom Companion with a **Pro** licence | Poster, dimensions and video details, one-click server setup, built-in player |
| VideoJS plugin | Video playback, when you have no built-in player |

A Pro licence is **not** needed to publish videos.

---

## Before you start

### On your Piwigo server

1. Allow video files:
   - with [Lightroom Companion](https://fr.piwigo.org/ext/index.php?eid=1088) Pro: in the publish service settings, click **Server Info**, then **Enable Video Support**;
   - otherwise: in `local/config/config.inc.php`, set `$conf['upload_form_all_types'] = true;` and add the video extensions (such as `mp4`) to `$conf['file_ext']`.
2. Without the built-in player, install and activate the [VideoJS](https://fr.piwigo.org/ext/index.php?eid=610) plugin.

### On your computer (for the Video Toolkit only)

The Video Toolkit comes with the Publish Service. You only need to install the tools it uses:

| Tool | Why | Download |
| --- | --- | --- |
| **Python 3.8+** | Runs the Video Toolkit | [python.org](https://www.python.org/downloads/) |
| **FFmpeg** (includes FFprobe) | Reads and compresses videos | [ffmpeg.org](https://ffmpeg.org/download.html) |
| **ExifTool** (optional) | Copies GPS, date and keywords to the compressed file | [exiftool.org](https://exiftool.org/) |

On Windows, in a terminal:

```cmd
winget install Python.Python.3
winget install Gyan.FFmpeg
winget install OliverBetz.ExifTool
```

For macOS, Linux and manual installation, see [INSTALL.md](INSTALL.md).

---

## Settings in Lightroom

Open the publish service settings (right-click the service, **Edit Settings**) and go to **Video Settings**.

![Video settings in Lightroom](../docs/images/fr/config-4-fr.png)

_Taken with the French interface._

| Setting | Default | What it does |
| --- | --- | --- |
| Include video files in publications | On | When off, videos are left out of the publication |
| Enable Video Toolkit (local transcoding) | Off | When off, original files are uploaded |
| Default preset | Medium (720p) | Quality used for all videos; a collection can override it |
| Hardware accel | Auto | Uses your graphics card when possible |
| Generate poster (JPG) | On | Creates the cover image of the video |
| Poster at | 10 % | Position of the cover image in the video |
| Advanced - Tool Paths | empty | Leave empty for automatic detection |
| Presets file | built-in | Your own `presets.json`, if you have one |

Ticking **Enable Video Toolkit** checks the tools right away. **Check Tools...** runs the same check again and fills in the paths it found. Each tool path has a **Download** button.

---

## Choosing a preset

| Preset | Maximum size | At most about | Suggested for |
| --- | --- | --- | --- |
| Small (480p) | 854×480 | 8 MB/min | Small hosting, mobile viewing |
| Medium (720p) | 1280×720 | 23 MB/min | Most galleries (default) |
| Large (1080p) | 1920×1080 | 46 MB/min | HD |
| XLarge (1440p) | 2560×1440 | 92 MB/min | 2K sources |
| XXL (2160p) | 3840×2160 | 180 MB/min | 4K |
| Origin (no transcode) | unchanged | size of the source | Files already suited to the web |

- A video is never enlarged.
- An H.264 video (not HDR) that already fits the preset is copied without re-encoding: its size stays that of the source, which can exceed the figure above.
- **Origin** does not re-encode: an HEVC video stays HEVC and may not play in every browser.

> **Version 3.0.0 only:** do not use **Origin**, it can destroy video files on your computer. Fixed in the next version.

---

## When you click Publish

1. The Publish Service checks whether your server accepts videos. If it does not, a message explains why and the photos are still published.
2. With the Video Toolkit, a message announces the processing. **Lightroom may appear frozen** until it ends. HDR videos are converted to standard colours (except with the Origin preset), which can take several minutes each.
3. Videos larger than the server upload limit are sent in pieces. Without Lightroom Companion, that limit is unknown and 2 MB is assumed.
4. With Lightroom Companion Pro, the poster and video details are sent too.

From version 100.0.0, compressed files are written to a temporary folder and your original videos are never modified. The toolkit keeps a small `.vtk` folder beside each processed video. Publishing a video again processes it again.

---

## Good to know

- **Server space:** 10 videos of 100 MB use 1 GB of your hosting quota.
- **Small hosting:** choose Small or Medium, and publish a few videos at a time.
- **Without ExifTool**, a compressed video may lose its GPS position, capture date, title and keywords.
- **Publishing a large video again:** when it was sent in pieces, Piwigo finds it by its file name. If the name changed (another preset), a new video is created and the old one stays online.
- **Interrupted upload of a large video:** Piwigo keeps the pieces already received. Check the video after a new attempt.

---

## Troubleshooting

| Problem | What to do |
| --- | --- |
| "Video Upload Blocked" | The server does not accept videos: see [On your Piwigo server](#on-your-piwigo-server) |
| "Video Publishing Disabled" | Tick **Include video files in publications** |
| Check Tools fails | Install the missing tool, or set its path under **Advanced - Tool Paths** |
| The video is online but does not play | Install VideoJS; for an HEVC video, use a preset other than Origin |
| No poster | It needs the Video Toolkit and Lightroom Companion Pro |
| Wrong poster image | Change **Poster at** (for example 5 to 20 %) |
| GPS or date missing | Install ExifTool |
