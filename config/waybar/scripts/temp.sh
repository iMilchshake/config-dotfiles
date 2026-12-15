#!/usr/bin/env bash
# Usage: temp.sh cpu|gpu. Prints the temperature as Waybar JSON; empty text hides the module.
set -u

case ${1:-} in
  cpu)
    limit=80
    dir=$(grep -lxE 'k10temp|coretemp' /sys/class/hwmon/hwmon*/name 2>/dev/null | head -n1 | xargs -r dirname)
    ;;
  gpu)
    limit=90
    busy_file=$(ls /sys/class/drm/card*/device/gpu_busy_percent 2>/dev/null | head -n1)
    dir=$(ls -d "$(dirname "${busy_file:-/nonexistent}")"/hwmon/hwmon* 2>/dev/null | head -n1)
    ;;
  *)
    echo "usage: $0 cpu|gpu" >&2
    exit 1
    ;;
esac

if [ -z "${dir:-}" ] || [ ! -r "$dir/temp1_input" ]; then
  echo '{"text":""}'
  exit 0
fi

temp=$(($(cat "$dir/temp1_input") / 1000))
label=$(cat "$dir/temp1_label" 2>/dev/null)
class=""
[ "$temp" -ge "$limit" ] && class="critical"

printf '{"text":"%d°C","tooltip":"%s (%s) %d°C","class":"%s"}\n' "$temp" "${1^^}" "${label:-temp1}" "$temp" "$class"
