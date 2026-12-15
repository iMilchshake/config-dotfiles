#!/usr/bin/env bash
# Pins swaync to the active layout's main monitor via a generated config.
# Usage: swaync-output.sh start (run swaync) | no argument (reload a running one)
set -u

runtime=${XDG_RUNTIME_DIR:-/tmp}
out=$runtime/swaync-config.json
tmp=$out.$$
state=$runtime/hypr-layouts.json

main=$(jq -r '.main // empty' "$state" 2>/dev/null)

if ! jq --arg main "$main" '
  if $main == "" then .
  else . + {"notification-window-preferred-output": $main, "control-center-preferred-output": $main}
  end' ~/.config/swaync/config.json >"$tmp"; then
  rm -f "$tmp"
  exit 1
fi

if [ "${1:-}" = start ]; then
  mv "$tmp" "$out"
  exec swaync -c "$out"
fi

if ! cmp -s "$tmp" "$out"; then
  mv "$tmp" "$out"
  swaync-client -R >/dev/null 2>&1
else
  rm -f "$tmp"
fi
exit 0
