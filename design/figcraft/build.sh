#!/usr/bin/env bash
# The FigCraft builder of anthorum/anthorum on this folder's specs (format: design/figcraft/SPEC.md there).
#   design/figcraft/build.sh check          # specs are valid
#   design/figcraft/build.sh audit --queue  # after a spec or token change: list the frames to rebuild
#   design/figcraft/build.sh all --save     # Mac, FigCraft running: build and save openlabtwin-screens.figcraft
set -eu
version=236fbf2ffb7af3aa5f729b302b875fc483f764e4
export FIGCRAFT_PROJECT=$(cd "$(dirname "$0")" && pwd)
tool=${XDG_CACHE_HOME:-$HOME/.cache}/figcraft-build/$version
if [ ! -f "$tool/build.py" ]; then
  mkdir -p "$tool"
  for f in icons.txt fc_commands.json build.py; do
    curl -fsSL --retry 6 -o "$tool/$f.part" "https://raw.githubusercontent.com/anthorum/anthorum/$version/design/figcraft/$f"
    mv "$tool/$f.part" "$tool/$f"
  done
fi
exec python3 "$tool/build.py" "$@"
