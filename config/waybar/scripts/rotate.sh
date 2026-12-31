#!/usr/bin/env bash
# Temporary: toggles the laptop screen between normal and 90 degrees, including touch and pen input.
# `rotate.sh status` prints the button as Waybar JSON. A Hyprland config reload resets the rotation.
set -eu

if [ "${1:-}" = status ]; then
  hyprctl monitors -j | jq -c '{
    text: "󰑵",
    tooltip: "Rotate screen / back to normal",
    class: (if any(.[]; (.name | startswith("eDP")) and .transform != 0) then "rotated" else "" end)
  }'
  exit 0
fi

IFS=$'\t' read -r name mode pos scale transform < <(hyprctl monitors -j | jq -r '
  first(.[] | select(.name | startswith("eDP")))
  | [.name, "\(.width)x\(.height)@\(.refreshRate)", "\(.x)x\(.y)", .scale, (if .transform == 0 then 1 else 0 end)] | @tsv')

hyprctl eval "
hl.monitor({ output = '$name', mode = '$mode', position = '$pos', scale = $scale, transform = $transform })
hl.config({ input = { touchdevice = { transform = $transform }, tablet = { transform = $transform } } })"

pkill -RTMIN+8 -x waybar # refresh the button
