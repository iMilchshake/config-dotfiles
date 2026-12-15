#!/usr/bin/env bash
# Select a monitor layout by name; lib/layouts.lua reads it on reload
printf '%s' "$1" > "$XDG_RUNTIME_DIR/hypr-layout"
hyprctl reload
