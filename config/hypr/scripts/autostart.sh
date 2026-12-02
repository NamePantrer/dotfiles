#!/usr/bin/env bash
# Session start (called once from hyprland.lua): wallpaper + palette first,
# so notifications, the OSD and the clock start with the right colours.
# The bar starts after the settings restore. Restoring the fan profile used
# to signal waybar while it was still installing handlers, and that signal
# killed it. A greetd/ReGreet session does not read ~/.zprofile, so PATH may
# lack ~/.local/bin here: set it explicitly and call the helpers by full path.
set -uo pipefail
BIN="${HOME}/.local/bin"
export PATH="${BIN}:${PATH}"
LOG="${XDG_CACHE_HOME:-${HOME}/.cache}/sakura/autostart.log"
mkdir -p "$(dirname "${LOG}")"
exec >>"${LOG}" 2>&1
echo "== $(date '+%F %T') autostart"

# One user unit. systemctl start is a no-op when the bar is already up, so a
# Hyprland reload does not open a second bar. Restart=on-failure brings it
# back if it still dies. The unit file is linked on first login so a pull
# picks it up without a full reinstall.
start_waybar() {
  local unit_dir dest src real
  command -v systemctl >/dev/null 2>&1 || { echo "systemctl missing; bar not started"; return 0; }
  unit_dir="${XDG_CONFIG_HOME:-${HOME}/.config}/systemd/user"
  dest="${unit_dir}/sakura-waybar.service"
  if [[ ! -e "${dest}" ]]; then
    real="$(readlink -f "${BASH_SOURCE[0]}")"
    src="$(cd "$(dirname "${real}")/../../systemd/user" && pwd)/sakura-waybar.service"
    if [[ -f "${src}" ]]; then
      mkdir -p "${unit_dir}"
      ln -sfn "${src}" "${dest}"
    else
      echo "sakura-waybar.service missing; bar not started"
      return 0
    fi
  fi
  systemctl --user daemon-reload || true
  local vars=() v
  for v in WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE DISPLAY; do
    [[ -n "${!v:-}" ]] && vars+=("${v}")
  done
  if ((${#vars[@]})); then
    systemctl --user import-environment "${vars[@]}" || true
  fi
  systemctl --user reset-failed sakura-waybar.service >/dev/null 2>&1 || true
  systemctl --user start sakura-waybar.service || echo "sakura-waybar.service failed to start"
}

# wallpaper daemon first (sakura-theme waits for it, up to 10 s)
if command -v awww-daemon >/dev/null && ! pgrep -x awww-daemon >/dev/null; then
  setsid awww-daemon >/dev/null 2>&1 &
fi
"${BIN}/sakura-theme" restore || echo "sakura-theme restore failed ($?)"
"${HOME}/.config/hypr/scripts/theme-apply.sh" || echo "theme-apply failed ($?)"

# swaync is started by D-Bus activation (the first swaync-client call). A
# second copy here exits immediately and only adds a line to this log.
swayosd-server -s "${HOME}/.config/swayosd/style.css" >/dev/null 2>&1 &
"${BIN}/sakura-clock" >>"${LOG%/*}/clock.log" 2>&1 &
# ALC256 switches + speaker mute intent. flock inside the script: one watcher.
"${HOME}/.config/hypr/scripts/audio-route.sh" watch >>"${LOG%/*}/audio.log" 2>&1 &
# Settings with no native store (webcam, fan profile, DND, touchpad).
# This may write the fan profile. It does not signal the bar, and the bar
# is not running yet.
"${HOME}/.config/hypr/scripts/sakura-state.sh" restore >>"${LOG}" 2>&1 || echo "sakura-state restore failed"
start_waybar
python3 "${HOME}/.config/hypr/scripts/notify-guard.py" >>"${LOG%/*}/notify.log" 2>&1 &
disown -a
