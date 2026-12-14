#!/usr/bin/env bash
# Set a random wallpaper on every monitor via awww
dir="$HOME/data/images/other/Wallpaper/wallhaven_nord"

for _ in {1..20}; do
    awww query &>/dev/null && break
    sleep 0.5
done

hyprctl monitors -j | jq -r '.[].name' | while read -r monitor; do
    awww img -t fade --transition-duration 0.4 --transition-fps 60 -o "$monitor" "$(find "$dir" -type f | shuf -n1)"
done
