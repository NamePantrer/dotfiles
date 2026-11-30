#!/usr/bin/env bash
# Next wallpaper from ~/.config/hypr/wallpapers (right-click the clock in waybar).
set -euo pipefail
dir="${HOME}/.config/hypr/wallpapers"
mapfile -t walls < <(find "${dir}" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.png' -o -iname '*.webp' \) | sort)
(( ${#walls[@]} )) || exit 0
state="${XDG_CACHE_HOME:-${HOME}/.cache}/sakura-wallpaper-index"
mkdir -p "$(dirname "${state}")"
i=$(( ( $(cat "${state}" 2>/dev/null || echo -1) + 1 ) % ${#walls[@]} ))
echo "${i}" > "${state}"
hyprctl hyprpaper wallpaper ",${walls[$i]},cover" >/dev/null
