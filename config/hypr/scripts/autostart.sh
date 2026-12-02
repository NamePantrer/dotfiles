#!/usr/bin/env bash
# Session start (called once from hyprland.lua): wallpaper + palette first,
# so the bar, notifications, OSD and the clock start with the right colours.
# A greetd/ReGreet session does not read ~/.zprofile, so PATH may lack
# ~/.local/bin here: set it explicitly and call the helpers by full path.
set -uo pipefail
BIN="${HOME}/.local/bin"
export PATH="${BIN}:${PATH}"
LOG="${XDG_CACHE_HOME:-${HOME}/.cache}/sakura/autostart.log"
mkdir -p "$(dirname "${LOG}")"
exec >>"${LOG}" 2>&1
echo "== $(date '+%F %T') autostart"

# wallpaper daemon first (sakura-theme waits for it, up to 10 s)
if command -v awww-daemon >/dev/null && ! pgrep -x awww-daemon >/dev/null; then
  setsid awww-daemon >/dev/null 2>&1 &
fi
"${BIN}/sakura-theme" restore || echo "sakura-theme restore failed ($?)"

waybar >/dev/null 2>&1 &
swaync >/dev/null 2>&1 &
swayosd-server -s "${HOME}/.config/swayosd/style.css" >/dev/null 2>&1 &
"${BIN}/sakura-clock" >>"${LOG%/*}/clock.log" 2>&1 &
# ALC256 switches + speaker mute intent. flock inside the script: one watcher.
"${HOME}/.config/hypr/scripts/audio-route.sh" watch >>"${LOG%/*}/audio.log" 2>&1 &
# Settings with no native store (webcam, fan profile, DND, touchpad).
"${HOME}/.config/hypr/scripts/sakura-state.sh" restore >>"${LOG}" 2>&1 || echo "sakura-state restore failed"
python3 "${HOME}/.config/hypr/scripts/notify-guard.py" >>"${LOG%/*}/notify.log" 2>&1 &
disown -a
