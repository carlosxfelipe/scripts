# 🎬 Convert Xcode Video for WhatsApp

A `zsh` script that converts **Xcode Device Hub** screen recordings into standard, constant-framerate MP4 files so they play smoothly on **WhatsApp Web** without stuttering.

---

## 🤔 Why This Is Needed

Recordings captured from Xcode Device Hub often have:

- **Extreme Variable Frame Rate (VFR)**, which causes playback stutters or frozen frames in web players.
- **QuickTime container quirks / pixel formats** that WhatsApp Web's video transcoder handles poorly.

This script normalizes the video to **constant 60 fps (CFR)**, `yuv420p` H.264, and a web-ready MP4 container.

---

## 📋 Prerequisites

- **macOS / zsh** (uses `zsh` parameter modifiers `${input:h}` and `${input:t:r}`)
- **`ffmpeg`** and **`ffprobe`** available in `PATH`

On macOS with Homebrew:

```bash
brew install ffmpeg
```

---

## 🚀 Usage

Make the script executable (once):

```bash
chmod +x convert.sh
```

Convert one or more videos in **Default (HD)** mode:

```bash
./convert.sh recording.mp4
```

Convert in **Native** mode (full resolution, ideal for sending as a Document):

```bash
./convert.sh --native recording.mp4
```

Batch-convert all `.mp4` files in a folder (already-converted `*_whatsapp_hd.mp4` and `*_whatsapp_native.mp4` files are automatically skipped):

```bash
./convert.sh *.mp4
```

---

## 🎛️ Modes

| Mode | Output Suffix | Resolution | CRF | Extra Video Constraints | Best For |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Default** | `_whatsapp_hd.mp4` | Downscaled to max `960px` width (Lanczos, even height) | `18` | `-level:v 4.2 -x264-params ref=3` | Sending as a **Video (HD)** on WhatsApp Web |
| `--native` | `_whatsapp_native.mp4` | Original resolution (rounded down to even width/height) | `16` | None | Sending as a **Document** on WhatsApp Web with maximum quality |

---

## ⚙️ How the Pipeline Works

For each input file, `convert.sh` runs these steps:

1. **Dependency & Input Checks**
   Verifies `ffmpeg` and `ffprobe` are in `PATH`, checks that at least one file argument was passed, skips missing files, and ignores files ending in `_whatsapp_hd.mp4` or `_whatsapp_native.mp4` to prevent double processing.

2. **Audio Stream Detection (`ffprobe`)**
   Probes the input for an audio track:
   - If an audio stream exists: encodes it with `-c:a aac -b:a 128k -ar 48000`.
   - If silent: strips audio cleanly with `-an`.

3. **Video Normalization (`ffmpeg`)**
   - `-map_metadata -1`: strips container metadata.
   - `-vf ...`: ensures even dimensions and `format=yuv420p` for universal browser/WhatsApp compatibility.
   - `-fps_mode cfr -r 60`: converts extreme VFR into constant 60 fps.
   - `-c:v libx264 -preset slow -profile:v high -maxrate 8M -bufsize 16M`: encodes H.264 High Profile with a capped 8 Mbps bitrate ceiling.
   - `-movflags +faststart -brand mp42`: places the `moov` atom at the start of the file for instant web playback and sets a standard `mp42` brand.
