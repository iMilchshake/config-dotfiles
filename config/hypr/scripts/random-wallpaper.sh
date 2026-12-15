#!/usr/bin/env bash
# Set a random wallpaper on every monitor via awww
# --missing: only on monitors without one, reusing their last wallpaper if there is any
dir="${WALLPAPER_DIR:?set in hyprland.lua}"

for _ in {1..20}; do
    awww query &>/dev/null && break
    sleep 0.5
done

set_random() {
    awww img -t fade --transition-duration 0.4 --transition-fps 60 -o "$1" "$(find "$dir" -type f | shuf -n1)"
}

# Lines look like ": DP-2: 1920x1080, scale: 1, currently displaying: color: 000000"
missing() { awww query | sed -nE 's/^:? *([^: ]+): .*displaying: color:.*/\1/p'; }

if [ "$1" = --missing ]; then
    # One run at a time: several monitors can appear at once
    exec 9> "$XDG_RUNTIME_DIR/random-wallpaper.lock"
    flock 9
    sleep 1 # let awww register the new monitor
    for monitor in $(missing); do awww restore -o "$monitor"; done
    sleep 0.5
    for monitor in $(missing); do set_random "$monitor"; done
else
    hyprctl monitors -j | jq -r '.[].name' | while read -r monitor; do set_random "$monitor"; done
fi
