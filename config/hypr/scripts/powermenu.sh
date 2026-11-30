#!/usr/bin/env bash
# Power menu (SUPER+Escape) on rofi, thin mono glyphs.
set -euo pipefail
pkill -x rofi && exit 0
choice="$(printf '%s\n' \
  "󰌾  Lock" \
  "󰤄  Suspend" \
  "󰍃  Log out" \
  "󰑓  Reboot" \
  "󰐥  Shut down" \
  | rofi -dmenu -i -p '󰐥' -theme "${HOME}/.config/rofi/menu.rasi" -mesg "$(uptime -p | sed 's/^up /Uptime: /')" || true)"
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
