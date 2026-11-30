#!/usr/bin/env bash
# Session start (called once from hyprland.lua): wallpaper + palette first,
# so the bar, notifications, OSD and the clock start with the right colours.
set -uo pipefail
sakura-theme restore
waybar >/dev/null 2>&1 &
swaync >/dev/null 2>&1 &
swayosd-server -s "${HOME}/.config/swayosd/style.css" >/dev/null 2>&1 &
sakura-clock >/dev/null 2>&1 &
disown -a
