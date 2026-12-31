#!/usr/bin/env bash

# battery and adapter names differ between devices
for p in /sys/class/power_supply/*; do
    case "${p##*/}" in BAT*) : "${POLYBAR_BATTERY:=${p##*/}}" ;; esac
    grep -q Mains "$p/type" 2>/dev/null && : "${POLYBAR_ADAPTER:=${p##*/}}"
done
[ -n "$POLYBAR_BATTERY" ] && export POLYBAR_BATTERY
[ -n "$POLYBAR_ADAPTER" ] && export POLYBAR_ADAPTER

killall -q polybar
polybar --reload main
