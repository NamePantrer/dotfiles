#!/usr/bin/env bash
# Keyboard backlight. Fn keys and SUPER+ALT+K call this (or fn-actions.sh).
# brightnessctl -m prints "class,device,brightness,percent,max": the device
# name is field 2 (msiacpi::kbd_backlight on this MSI), not field 1.
#   kbd-backlight.sh up|down|toggle|get
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
case "${1:-get}" in
  up|down|toggle) exec "${here}/fn-actions.sh" "kbd-$1" ;;
  get)
    dev="$(brightnessctl -l -m -c leds 2>/dev/null | awk -F, '$2 ~ /kbd_backlight/ {print $2; exit}')"
    [[ -n "${dev}" ]] || exit 0
    brightnessctl -d "${dev}" -m | awk -F, '{print $4}'
    ;;
  *) exec "${here}/fn-actions.sh" "$@" ;;
esac
