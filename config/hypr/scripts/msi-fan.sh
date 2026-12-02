#!/usr/bin/env bash
# MSI fan profile + Cooler Boost through msi-ec (sysfs, no root needed:
# /etc/udev/rules.d/90-sakura-msi-ec.rules gives the wheel group write access).
#
#   msi-fan.sh status            JSON for the waybar module (empty = module hidden)
#   msi-fan.sh set silent|balanced|performance
#   msi-fan.sh cycle             silent -> balanced -> performance
#   msi-fan.sh boost [on|off|toggle]
#   msi-fan.sh boost-state       prints true/false (swaync toggle)
#   msi-fan.sh profile           prints the current profile name
set -euo pipefail
# shellcheck source=config/hypr/scripts/waybar-signal.sh
source "$(dirname "${BASH_SOURCE[0]}")/waybar-signal.sh"
# MSI_EC_ROOT / MSI_HWMON_ROOT only exist so tests and previews can use a fake sysfs.
EC="${MSI_EC_ROOT:-/sys/devices/platform/msi-ec}"
HWMON="${MSI_HWMON_ROOT:-/sys/class/hwmon}"

rd() { cat "$1" 2>/dev/null || true; }
has() { [[ -d "${EC}" && -r "${EC}/shift_mode" ]]; }
pick() {   # pick FILE WANTED... -> first wanted value the EC lists as available
  local avail; avail=" $(rd "${EC}/$1" | tr '\n' ' ') "
  shift
  for v in "$@"; do [[ "${avail}" == *" ${v} "* ]] && { printf '%s' "${v}"; return 0; }; done
  return 1
}

profile() {
  case "$(rd "${EC}/shift_mode")" in
    eco) echo silent ;;
    sport|turbo) echo performance ;;
    *) echo balanced ;;
  esac
}

set_profile() {
  has || { notify-send -a fan "Fans" "msi-ec is not loaded"; exit 1; }
  local shift fan ppd
  case "$1" in
    silent)      shift="$(pick available_shift_modes eco comfort)"; fan="$(pick available_fan_modes silent auto)"; ppd=power-saver ;;
    balanced)    shift="$(pick available_shift_modes comfort)";     fan="$(pick available_fan_modes auto)";        ppd=balanced ;;
    performance) shift="$(pick available_shift_modes sport turbo comfort)"; fan="$(pick available_fan_modes auto advanced)"; ppd=performance ;;
    *) echo "unknown profile: $1" >&2; exit 1 ;;
  esac
  printf '%s' "${shift}" > "${EC}/shift_mode"
  printf '%s' "${fan}" > "${EC}/fan_mode"
  if [[ "${SAKURA_FAN_NO_PPD:-0}" != 1 ]] && command -v powerprofilesctl >/dev/null; then
    powerprofilesctl set "${ppd}" 2>/dev/null || true
  fi
  if [[ "${SAKURA_FAN_QUIET:-0}" != 1 ]]; then
    notify-send -a fan -h string:x-canonical-private-synchronous:fan "Fan profile" "$1  (EC: ${shift} / ${fan})" -t 1500 || true
  fi
  local state="${HOME}/.config/hypr/scripts/sakura-state.sh"
  local icons
  icons="$(dirname "$0")/qs-icons.sh"
  if [[ -x "${state}" && "${SAKURA_FAN_QUIET:-0}" != 1 ]]; then
    "${state}" note fan_profile "$1" || true
  fi
  if [[ -x "${icons}" && "${SAKURA_FAN_QUIET:-0}" != 1 ]]; then
    "${icons}" refresh || true
  fi
  # Quiet restore runs before the bar exists. waybar_signal also refuses a bar
  # that has been up for less than 5s, or a signal whose module is not on the bar.
  if [[ "${SAKURA_FAN_QUIET:-0}" != 1 ]]; then
    waybar_signal 9
  fi
}

boost() {
  has || exit 1
  local now; now="$(rd "${EC}/cooler_boost")"
  local want="${1:-toggle}"
  if [[ "${want}" == toggle ]]; then
    if [[ "${now}" == on ]]; then want=off; else want=on; fi
  fi
  printf '%s' "${want}" > "${EC}/cooler_boost"
  if [[ "${SAKURA_FAN_QUIET:-0}" != 1 ]]; then
    notify-send -a fan -h string:x-canonical-private-synchronous:fan "Cooler Boost" "${want}" -t 1500 || true
  fi
  local state="${HOME}/.config/hypr/scripts/sakura-state.sh"
  local icons
  icons="$(dirname "$0")/qs-icons.sh"
  if [[ -x "${state}" && "${SAKURA_FAN_QUIET:-0}" != 1 ]]; then
    "${state}" note cooler_boost "${want}" || true
  fi
  if [[ -x "${icons}" && "${SAKURA_FAN_QUIET:-0}" != 1 ]]; then
    "${icons}" refresh || true
  fi
  # Quiet restore runs before the bar exists. waybar_signal also refuses a bar
  # that has been up for less than 5s, or a signal whose module is not on the bar.
  if [[ "${SAKURA_FAN_QUIET:-0}" != 1 ]]; then
    waybar_signal 9
  fi
}

fan_line() {   # $1 = cpu|gpu -> "42% · 2650 RPM · 61°C" (RPM only when a hwmon reports it)
  local pct t rpm=""
  pct="$(rd "${EC}/$1/realtime_fan_speed")"; t="$(rd "${EC}/$1/realtime_temperature")"
  local h n=1; [[ "$1" == gpu ]] && n=2
  for h in "${HWMON}"/hwmon*; do
    [[ -r "${h}/fan${n}_input" ]] && { rpm="$(rd "${h}/fan${n}_input") RPM · "; break; }
  done
  printf '%s%% · %s%s°C' "${pct:-?}" "${rpm}" "${t:-?}"
}

status() {
  if ! has; then echo '{"text": ""}'; exit 0; fi
  local p icon b tip
  p="$(profile)"; b="$(rd "${EC}/cooler_boost")"
  case "${p}" in
    silent) icon="mode_fan_off" ;;
    performance) icon="mode_fan" ;;
    *) icon="mode_fan" ;;
  esac
  [[ "${b}" == on ]] && icon="cyclone"
  tip="Fan profile: ${p}\nCPU fan  $(fan_line cpu)\nGPU fan  $(fan_line gpu)\nCooler Boost: ${b:-n/a}\n\nclick: next profile · right click: Cooler Boost · middle: MControlCenter"
  printf '{"text": "<span font_family=\\"Material Symbols Rounded\\" font_weight=\\"300\\" size=\\"13pt\\" rise=\\"-3pt\\">%s</span>", "alt": "%s", "class": "%s", "tooltip": "%s"}\n' \
    "${icon}" "${p}" "${p}$([[ "${b}" == on ]] && echo ' boost')" "${tip}"
}

case "${1:-status}" in
  status)      status ;;
  set)         set_profile "${2:?profile}" ;;
  cycle)       case "$(profile)" in silent) set_profile balanced ;; balanced) set_profile performance ;; *) set_profile silent ;; esac ;;
  boost)       boost "${2:-toggle}" ;;
  boost-state) [[ "$(rd "${EC}/cooler_boost")" == on ]] && echo true || echo false ;;
  profile)     profile ;;
  *) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
