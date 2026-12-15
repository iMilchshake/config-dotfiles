#!/usr/bin/env bash
# Project menu (Quickshell, config/quickshell/displays); pressing the bind again selects the next layout
qs -c displays ipc call menu next 2>/dev/null && exit 0

monitor=$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')

DISPLAYS_MONITOR="$monitor" exec qs -n -c displays
