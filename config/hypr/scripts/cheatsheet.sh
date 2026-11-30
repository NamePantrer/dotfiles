#!/usr/bin/env bash
# Keybind cheat sheet (SUPER+F1). The text is generated from hyprland.lua by scripts/verify.sh.
set -euo pipefail
sheet="${HOME}/.config/hypr/cheatsheet.txt"
[[ -r "${sheet}" ]] || { notify-send "Cheat sheet" "Missing ${sheet}"; exit 1; }
pkill -x rofi && exit 0
rofi -dmenu -i -p '󰌌' -theme "${HOME}/.config/rofi/menu.rasi" \
  -theme-str 'window { width: 860px; } listview { lines: 18; } * { font: "JetBrainsMono Nerd Font 11"; }' \
  < "${sheet}" >/dev/null || true
