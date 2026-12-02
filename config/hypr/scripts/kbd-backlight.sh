#!/usr/bin/env bash
# Keyboard backlight. Fn keys and SUPER+ALT+K call this (or fn-actions.sh).
# brightnessctl 0.5.1 -m prints "device,class,current,percent,max": the device
# name is field 1 (msiacpi::kbd_backlight on this MSI).
#   kbd-backlight.sh up|down|toggle|get
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
case "${1:-get}" in
  up|down|toggle) exec "${here}/fn-actions.sh" "kbd-$1" ;;
  get)
    dev="$(brightnessctl -l -m -c leds 2>/dev/null | awk -F, '$1 ~ /kbd_backlight/ {print $1; exit}')"
    [[ -n "${dev}" ]] || dev="msiacpi::kbd_backlight"
    [[ -n "${dev}" ]] || exit 0
    brightnessctl -d "${dev}" -m | awk -F, '{print $4}'
    ;;
  *) exec "${here}/fn-actions.sh" "$@" ;;
esac
