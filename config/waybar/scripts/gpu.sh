#!/usr/bin/env bash
# Prints AMD GPU load and VRAM as Waybar JSON; empty text hides the module without one.
set -u

busy_file=$(ls /sys/class/drm/card*/device/gpu_busy_percent 2>/dev/null | head -n1)
if [ -z "$busy_file" ]; then
  echo '{"text":""}'
  exit 0
fi

dir=$(dirname "$busy_file")
busy=$(cat "$busy_file")
used=$(cat "$dir/mem_info_vram_used")
total=$(cat "$dir/mem_info_vram_total")

awk -v b="$busy" -v u="$used" -v t="$total" 'BEGIN {
  printf "{\"text\":\"<span alpha=\\\"60%%\\\">GPU</span> %d%%\",\"tooltip\":\"GPU load %d%%\\nVRAM %.1f / %.1f GiB\"}\n", b, b, u / 2^30, t / 2^30
}'
