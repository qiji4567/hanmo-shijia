#!/bin/sh
set -eu

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
godot_app="$HOME/Applications/Godot 4.7.2.app"
godot="$godot_app/Contents/MacOS/Godot"

if [ ! -x "$godot" ]; then
    printf '找不到 Godot 4.7.2，请将 Godot 4.7.2.app 放到 %s/Applications。\n' "$HOME" >&2
    exit 1
fi

if [ ! -d "$project_dir/.godot/imported" ]; then
    "$godot" --headless --path "$project_dir" --import
fi

exec /usr/bin/open -n -a "$godot_app" --args --path "$project_dir" "$@"
