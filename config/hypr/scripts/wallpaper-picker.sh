#!/usr/bin/env bash
# Wallpaper carousel (Quickshell, config/quickshell/wallpaper); pressing the bind again closes it
pkill -f "qs -n -c wallpaper" && exit 0

dir="${WALLPAPER_DIR:?set in hyprland.lua}"
thumbs="$HOME/.cache/wallpaper-thumbs"
mkdir -p "$thumbs"

# Pre-scale: decoding full-size images in the picker is slow. Same extensions as shell.qml.
shopt -s nullglob nocaseglob
for img in "$dir"/*.{png,jpg,jpeg,webp}; do
    [ "$thumbs/$(basename "$img").jpg" -nt "$img" ] || printf '%s\0' "$img"
done | xargs -r -0 -P "$(nproc)" -I{} sh -c \
    'magick "$1" -thumbnail 640x360^ -gravity center -extent 640x360 "$2/$(basename "$1").jpg"' _ {} "$thumbs"

monitor=$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')

WALLPAPER_DIR="$dir" WALLPAPER_THUMBS="$thumbs" WALLPAPER_MONITOR="$monitor" exec qs -n -c wallpaper
