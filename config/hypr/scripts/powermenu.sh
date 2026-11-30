#!/usr/bin/env bash
# Power menu (SUPER+Escape) on wofi
set -euo pipefail

choice="$(printf '%s\n' \
  "  Lock" \
  "󰤄  Suspend" \
  "󰍃  Log out" \
  "  Reboot" \
  "  Shut down" \
  | wofi --dmenu --insensitive --prompt 'Power' --width 320 --lines 5 --cache-file /dev/null || true)"

case "${choice}" in
  *Lock)    loginctl lock-session ;;
  *Suspend) systemctl suspend ;;
  *"Log out")
    if command -v hyprshutdown >/dev/null 2>&1; then hyprshutdown
    else hyprctl dispatch 'hl.dsp.exit()'; fi ;;
  *Reboot)      systemctl reboot ;;
  *"Shut down") systemctl poweroff ;;
  *) exit 0 ;;
esac
