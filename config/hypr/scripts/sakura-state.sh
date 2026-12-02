#!/usr/bin/env bash
# Settings that have no native store, saved on change and again on logout.
#
# Native, not duplicated here:
#   Wi-Fi radio          NetworkManager  (/var/lib/NetworkManager/NetworkManager.state)
#   Bluetooth radio      systemd-rfkill  + sakura-bt-restore (AutoEnable=false)
#   speaker volume/mute  WirePlumber     + audio-route.sh (UCM switch workaround)
#   mic mute             WirePlumber
#   screen brightness    systemd-backlight@backlight:amdgpu_bl1
#   keyboard backlight   systemd-backlight@leds:msiacpi::kbd_backlight
#   power profile        power-profiles-daemon
#   wallpaper + palette  XDG state (sakura-theme) and the generated colour files
#
# This file only keeps what those forget across a full power-off:
#   webcam, MSI fan mode, Cooler Boost, power shift mode, touchpad, notification DND.
#   Fan mode and Cooler Boost are restored by msi-fan.sh (it does not touch shift_mode).
#   shift_mode is restored with the power tile (power_mode), which also sets the
#   power profile. power-profiles-daemon still stores the profile on its own.
#
#   sakura-state.sh restore          login (autostart, after swaync, before waybar)
#   sakura-state.sh save             logout / shutdown (systemd ExecStop)
#   sakura-state.sh note KEY VALUE   a toggle just changed
#   sakura-state.sh dnd-toggle       swaync DND + remember it
set -euo pipefail

STATE_DIR="${XDG_STATE_HOME:-${HOME}/.local/state}/sakura"
FILE="${STATE_DIR}/settings"
EC="${MSI_EC_ROOT:-/sys/devices/platform/msi-ec}"
FAN="${HOME}/.config/hypr/scripts/msi-fan.sh"
QS="${HOME}/.config/hypr/scripts/qs-icons.sh"

mkdir -p "${STATE_DIR}"
touch "${FILE}"

lock() { exec 7>>"${FILE}.lock"; flock 7; }

note() {
  local key="$1" val="$2" tmp
  [[ "${key}" =~ ^[a-z_]+$ ]] || return 0
  lock
  tmp="$(mktemp)"
  grep -v "^${key}=" "${FILE}" > "${tmp}" || true
  printf '%s=%s\n' "${key}" "${val}" >> "${tmp}"
  mv -f "${tmp}" "${FILE}"
}

get() {
  local v=""
  v="$(grep -m1 "^$1=" "${FILE}" 2>/dev/null | cut -d= -f2- || true)"
  printf '%s' "${v}"
}

ec_write() {  # file on|off
  local f="${EC}/$1" cur want="$2"
  [[ -e "${f}" ]] || return 0
  cur="$(tr -d '[:space:]' < "${f}")"
  case "${cur}" in
    on|off) printf '%s\n' "${want}" > "${f}" ;;
    *) if [[ "${want}" == on ]]; then printf '1\n' > "${f}"; else printf '0\n' > "${f}"; fi ;;
  esac
}

webcam_now() {
  local cur=""
  [[ -e "${EC}/webcam" ]] || { printf 'off'; return 0; }
  cur="$(tr -d '[:space:]' < "${EC}/webcam")"
  case "${cur}" in
    on|1|true|enabled|yes) printf 'on' ;;
    *) printf 'off' ;;
  esac
}

save() {
  local w p b d t
  w="$(webcam_now)"
  note webcam "${w}"
  if [[ -x "${FAN}" ]] && [[ -d "${EC}" ]]; then
    p="$("${FAN}" fan-mode 2>/dev/null || true)"
    b="$("${FAN}" boost-state 2>/dev/null || true)"
    [[ -n "${p}" ]] && note fan_mode "${p}"
    [[ -n "${p}" ]] && note fan_profile "${p}"
    [[ "${b}" == true ]] && note cooler_boost on
    [[ "${b}" == false ]] && note cooler_boost off
  fi
  if [[ -x "${QS}" ]]; then
    p="$("${QS}" power-state 2>/dev/null || true)"
    [[ -n "${p}" ]] && note power_mode "${p}"
  fi
  if command -v swaync-client >/dev/null 2>&1; then
    d="$(swaync-client -D 2>/dev/null || true)"
    [[ "${d}" == true || "${d}" == false ]] && note dnd "${d}"
  fi
  t="$(get touchpad)"
  [[ -n "${t}" ]] && note touchpad "${t}"
}

restore_webcam() {
  local w
  w="$(get webcam)"
  [[ "${w}" == on || "${w}" == off ]] || return 0
  ec_write webcam "${w}" || true
  if [[ -e "${EC}/webcam_block" ]]; then
    if [[ "${w}" == on ]]; then ec_write webcam_block off || true
    else ec_write webcam_block on || true
    fi
  fi
}

restore_fan() {
  local p b
  [[ -x "${FAN}" && -d "${EC}" ]] || return 0
  # fan_mode is the fan tile's value. Older files stored a shift-mode name in
  # fan_profile (balanced/performance); those are not fan modes and must not
  # be written back, or they would fight the power tile.
  p="$(get fan_mode)"
  if [[ -z "${p}" ]]; then
    case "$(get fan_profile)" in
      off|silent|auto|advanced) p="$(get fan_profile)" ;;
    esac
  fi
  case "${p}" in
    off|silent|auto|advanced)
      # QUIET skips the bar signal. waybar starts after this restore.
      SAKURA_FAN_QUIET=1 "${FAN}" set "${p}" >/dev/null 2>&1 || true
      ;;
  esac
  b="$(get cooler_boost)"
  case "${b}" in
    on|off) SAKURA_FAN_QUIET=1 "${FAN}" boost "${b}" >/dev/null 2>&1 || true ;;
  esac
}

restore_power() {
  local p
  [[ -x "${QS}" ]] || return 0
  p="$(get power_mode)"
  case "${p}" in
    saver|balanced|performance|max)
      SAKURA_QS_QUIET=1 "${QS}" power-set "${p}" >/dev/null 2>&1 || true
      ;;
  esac
}

restore_dnd() {
  local want cur
  want="$(get dnd)"
  [[ "${want}" == true || "${want}" == false ]] || return 0
  command -v swaync-client >/dev/null 2>&1 || return 0
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    cur="$(swaync-client -D 2>/dev/null || true)"
    [[ "${cur}" == true || "${cur}" == false ]] && break
    sleep 0.3
  done
  if [[ -n "${cur}" && "${cur}" != "${want}" ]]; then
    swaync-client -d -sw >/dev/null 2>&1 || true
  fi
}

restore_touchpad() {
  local want name
  want="$(get touchpad)"
  [[ "${want}" == on || "${want}" == off ]] || return 0
  command -v hyprctl >/dev/null 2>&1 || return 0
  name="$(hyprctl -j devices 2>/dev/null | jq -r '.mice[]?.name // empty' | awk 'BEGIN{IGNORECASE=1} /touchpad|trackpad|synaptics|elan|msft0001/ {print; exit}')"
  [[ -n "${name}" ]] || return 0
  if [[ "${want}" == off ]]; then
    hyprctl keyword "device[${name}]:enabled false" >/dev/null 2>&1 || true
  else
    hyprctl keyword "device[${name}]:enabled true" >/dev/null 2>&1 || true
  fi
}

restore() {
  restore_webcam
  restore_power
  restore_fan
  restore_touchpad
  restore_dnd
  "$(dirname "$0")/qs-icons.sh" refresh || true
}

dnd_toggle() {
  local cur
  swaync-client -d -sw >/dev/null 2>&1 || true
  cur="$(swaync-client -D 2>/dev/null || echo false)"
  note dnd "${cur}"
}

case "${1:-}" in
  restore)    restore ;;
  save)       save ;;
  note)       note "${2:?key}" "${3:?value}" ;;
  dnd-toggle) dnd_toggle ;;
  get)        get "${2:?key}" ;;
  *) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
