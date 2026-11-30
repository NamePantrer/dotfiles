#!/usr/bin/env bash
# Keybind cheat sheet (SUPER+F1). The text is generated from hyprland.lua by scripts/verify.sh.
set -euo pipefail
sheet="${HOME}/.config/hypr/cheatsheet.txt"
[[ -r "${sheet}" ]] || { notify-send "Cheat sheet" "Missing ${sheet}"; exit 1; }
wofi --dmenu --insensitive --prompt 'Keys' --width 780 --lines 22 --cache-file /dev/null < "${sheet}" >/dev/null || true
