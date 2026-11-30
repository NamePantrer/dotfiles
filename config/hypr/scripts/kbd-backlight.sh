#!/usr/bin/env bash
# Keyboard backlight (Fn keys = XF86KbdBrightnessUp/Down/LightOnOff, SUPER+ALT+K toggles): brightnessctl on the
# first *kbd_backlight LED (msi::kbd_backlight on MSI). brightnessctl talks to
# systemd-logind, so no root or udev rule is needed.
#   kbd-backlight.sh up|down|toggle|get
set -euo pipefail
dev="$(brightnessctl -l -m -c leds 2>/dev/null | cut -d, -f1 | grep -m1 'kbd_backlight' || true)"
[[ -n "${dev}" ]] || { notify-send -a kbd "Keyboard light" "no kbd_backlight LED found"; exit 0; }
case "${1:-get}" in
  up)     brightnessctl -q -d "${dev}" set 1+ ;;
  down)   brightnessctl -q -d "${dev}" set 1- ;;
  toggle) if [[ "$(brightnessctl -d "${dev}" get)" == 0 ]]; then brightnessctl -q -d "${dev}" set 100%; else brightnessctl -q -d "${dev}" set 0; fi ;;
  get)    brightnessctl -d "${dev}" -m | cut -d, -f4; exit 0 ;;
esac
pct="$(brightnessctl -d "${dev}" -m | cut -d, -f4 | tr -d %)"
notify-send -a kbd -h string:x-canonical-private-synchronous:kbd -h "int:value:${pct}" "Keyboard light" "${pct}%" -t 1200 || true
