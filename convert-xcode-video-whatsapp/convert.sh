#!/usr/bin/env zsh
set -euo pipefail

# Converts Xcode Device Hub recordings (extreme VFR + QuickTime container)
# into standard constant 60 fps MP4, avoiding stuttering on WhatsApp Web.
#
# Usage:
#   ./convert.sh [--native] file1.mp4 [file2.mp4 ...]
#
# Modes:
#   Default  -> Optimized for sending as Video (HD) on WhatsApp Web
#               (up to 960px wide, H.264 High@L4.2, 60 fps CFR, CRF 18)
#   --native -> Keeps original resolution (ideal for sending as a Document
#               on WhatsApp Web with maximum quality and zero recompression)

if ! command -v ffmpeg >/dev/null 2>&1 || ! command -v ffprobe >/dev/null 2>&1; then
  echo "Error: ffmpeg and ffprobe are required in PATH." >&2
  exit 1
fi

NATIVE_MODE=0
FILES=()

for arg in "$@"; do
  if [[ "$arg" == "--native" ]]; then
    NATIVE_MODE=1
  else
    FILES+=("$arg")
  fi
done

if ((${#FILES[@]} == 0)); then
  echo "Usage: $0 [--native] <video1.mp4> [video2.mp4 ...]" >&2
  exit 1
fi

for input in "${FILES[@]}"; do
  if [[ ! -f "$input" ]]; then
    echo "File not found: $input" >&2
    continue
  fi

  # Avoid reprocessing already converted files when using a glob (*.mp4)
  if [[ "$input" == *_whatsapp_hd.mp4 || "$input" == *_whatsapp_native.mp4 ]]; then
    continue
  fi

  dir="${input:h}"
  stem="${input:t:r}"

  if ((NATIVE_MODE == 1)); then
    output="${dir}/${stem}_whatsapp_native.mp4"
    vf_filter="scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p"
    crf="16"
    level_args=()
  else
    output="${dir}/${stem}_whatsapp_hd.mp4"
    vf_filter="scale='min(960,iw)':-2:flags=lanczos,format=yuv420p"
    crf="18"
    level_args=(-level:v 4.2 -x264-params ref=3)
  fi

  has_audio=$(ffprobe -v error -select_streams a -show_entries stream=index -of csv=p=0 "$input" | head -n 1 || true)
  audio_args=(-an)
  if [[ -n "$has_audio" ]]; then
    audio_args=(-c:a aac -b:a 128k -ar 48000)
  fi

  echo "Converting: $input -> $output"
  ffmpeg -y -hide_banner -loglevel warning -stats \
    -i "$input" \
    -map_metadata -1 \
    -vf "$vf_filter" \
    -fps_mode cfr -r 60 \
    -c:v libx264 -preset slow -crf "$crf" -profile:v high \
    "${level_args[@]}" \
    -maxrate 8M -bufsize 16M \
    "${audio_args[@]}" \
    -movflags +faststart \
    -brand mp42 \
    "$output"

  echo "Done: $output"
done
