#!/usr/bin/env bash
# Clipboard history (SUPER+V): cliphist + rofi
set -euo pipefail
pkill -x rofi && exit 0
sel="$(cliphist list | rofi -dmenu -i -p '󰅍' -theme "${HOME}/.config/rofi/menu.rasi" -display-columns 2 || true)"
[[ -n "${sel}" ]] || exit 0
printf '%s' "${sel}" | cliphist decode | wl-copy
