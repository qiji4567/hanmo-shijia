#!/usr/bin/env bash
# Usage: tools/record_study.sh grip 04-手指 1.85
set -euo pipefail
cd "$(dirname "$0")/.."
study=${1:?Supply WORLD_STUDY}
name=${2:?Supply a numbered clip name}
target="docs/世界实机/全天开发/$name"
[[ "$name" =~ ^[0-9]+-[^/]+$ && "$study" =~ ^[a-z_]+$ ]] || exit 2
[[ ! -e "$target.mp4" && ! -e "$target.png" ]] || { echo "Choose a new number for each recording" >&2; exit 2; }
godot=${GODOT:-"$HOME/Applications/Godot 4.7.2.app/Contents/MacOS/Godot"}
ff=${FFMPEG:-$(command -v ffmpeg || true)}
if [[ -z "$ff" ]]; then
  ff=$(python3 -c 'import imageio_ffmpeg; print(imageio_ffmpeg.get_ffmpeg_exe())')
fi
tmp=$(mktemp -d "${TMPDIR:-/tmp}/actor-study.XXXXXX")
echo "Diagnostics and frame sheet: $tmp"
WORLD_STUDY="$study" "$godot" --fixed-fps 24 --resolution 1200x760 --write-movie "$tmp/result.avi" --quit-after 190 --script tools/actor_study.gd > "$tmp/log" 2>&1
tail -12 "$tmp/log"
if grep -m5 'ERROR' "$tmp/log"; then exit 1; fi
grep -Eq '^14[0-4] frames at 24 FPS' "$tmp/log"
# Skip the initial camera cut while the actor's shift advances to the route end.
seek=0.0
if [[ "$study" == turn || "$study" == pass ]]; then seek=0.25; fi
"$ff" -loglevel error -i "$tmp/result.avi" -ss "$seek" -an -c:v libx264 -preset veryfast -crf 16 -pix_fmt yuv420p -movflags faststart "$tmp/clip.mp4"
poster=${3:-2.35}
if [[ "$poster" == .* ]]; then poster="0$poster"; fi
"$ff" -loglevel error -ss "$poster" -i "$tmp/clip.mp4" -frames:v 1 "$tmp/still.png"
"$ff" -loglevel error -i "$tmp/clip.mp4" -vf 'fps=2,scale=320:-2,tile=4x3' -frames:v 1 "$tmp/frames.png"
mv "$tmp/still.png" "$target.png"
mv "$tmp/clip.mp4" "$target.mp4"
python3 tools/study_gallery.py
