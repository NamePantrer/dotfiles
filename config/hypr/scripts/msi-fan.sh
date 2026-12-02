#!/usr/bin/env bash
# MSI fan mode + Cooler Boost through msi-ec (sysfs, no root needed:
# /etc/udev/rules.d/90-sakura-msi-ec.rules gives the wheel group write access).
#
# This script owns fan_mode and cooler_boost only. shift_mode belongs to the
# power tile (qs-icons.sh), together with power-profiles-daemon. The waybar
# module, the fan tile and the saved state all read profile/fan-mode here.
#
#   msi-fan.sh status                 JSON for the waybar module (empty = hidden)
#   msi-fan.sh set off|silent|auto|advanced|boost
#   msi-fan.sh cycle                  next fan mode the EC lists, then boost
#   msi-fan.sh boost [on|off|toggle]
#   msi-fan.sh boost-state            prints true/false
#   msi-fan.sh profile                off|silent|auto|advanced|boost (what the bar shows)
#   msi-fan.sh fan-mode               underlying fan_mode, ignoring Cooler Boost
set -euo pipefail
# shellcheck source=config/hypr/scripts/waybar-signal.sh
source "$(dirname "${BASH_SOURCE[0]}")/waybar-signal.sh"
# MSI_EC_ROOT / MSI_HWMON_ROOT only exist so tests and previews can use a fake sysfs.
EC="${MSI_EC_ROOT:-/sys/devices/platform/msi-ec}"
HWMON="${MSI_HWMON_ROOT:-/sys/class/hwmon}"

rd() { cat "$1" 2>/dev/null || true; }
has() { [[ -d "${EC}" && -r "${EC}/fan_mode" ]]; }
pick() {   # pick FILE WANTED... -> first wanted value the EC lists as available
  local avail; avail=" $(rd "${EC}/$1" | tr '\n' ' ') "
  shift
  for v in "$@"; do [[ "${avail}" == *" ${v} "* ]] && { printf '%s' "${v}"; return 0; }; done
  return 1
}

fan_mode_name() {
  case "$(rd "${EC}/fan_mode")" in
    off|disabled) printf 'off\n' ;;
    silent) printf 'silent\n' ;;
    advanced) printf 'advanced\n' ;;
    *) printf 'auto\n' ;;
  esac
}

profile() {
  if [[ "$(rd "${EC}/cooler_boost")" == on ]]; then printf 'boost\n'; return 0; fi
  fan_mode_name
}

fan_steps() {
  if pick available_fan_modes off >/dev/null; then printf 'off\n'; fi
  if pick available_fan_modes silent >/dev/null; then printf 'silent\n'; fi
  if pick available_fan_modes auto >/dev/null; then printf 'auto\n'; fi
  if pick available_fan_modes advanced >/dev/null; then printf 'advanced\n'; fi
  printf 'boost\n'
}

next_of() {
  local cur="$1" first="" chosen="" step seen=0
  while IFS= read -r step || [[ -n "${step}" ]]; do
    [[ -n "${step}" ]] || continue
    [[ -z "${first}" ]] && first="${step}"
    if [[ "${seen}" == 1 && -z "${chosen}" ]]; then chosen="${step}"; fi
    [[ "${step}" == "${cur}" ]] && seen=1
  done
  if [[ -n "${chosen}" ]]; then printf '%s\n' "${chosen}"; else printf '%s\n' "${first}"; fi
}

after_fan() {  # $1 label shown in the notification
  local state icons
  state="$(dirname "$0")/sakura-state.sh"
  icons="$(dirname "$0")/qs-icons.sh"
  if [[ "${SAKURA_FAN_QUIET:-0}" != 1 ]]; then
    notify-send -a fan -h string:x-canonical-private-synchronous:fan "Fans" "$1" -t 1500 || true
  fi
  if [[ -x "${state}" && "${SAKURA_FAN_QUIET:-0}" != 1 ]]; then
    "${state}" note fan_mode "$(fan_mode_name)" || true
    "${state}" note fan_profile "$(fan_mode_name)" || true
    if [[ "$(rd "${EC}/cooler_boost")" == on ]]; then
      "${state}" note cooler_boost on || true
    else
      "${state}" note cooler_boost off || true
    fi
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

set_profile() {
  has || { notify-send -a fan "Fans" "msi-ec is not loaded"; exit 1; }
  local fan=""
  case "$1" in
    off)      fan="$(pick available_fan_modes off disabled || true)" ;;
    silent)   fan="$(pick available_fan_modes silent || true)" ;;
    auto)     fan="$(pick available_fan_modes auto || true)" ;;
    advanced) fan="$(pick available_fan_modes advanced auto || true)" ;;
    # Older saved state used shift_mode names. Those are not fan modes.
    balanced|performance) fan="$(pick available_fan_modes auto || true)" ;;
    boost)
      printf 'on' > "${EC}/cooler_boost"
      after_fan boost
      return 0
      ;;
    *) echo "unknown fan mode: $1" >&2; exit 1 ;;
  esac
  [[ -n "${fan}" ]] && printf '%s' "${fan}" > "${EC}/fan_mode"
  if [[ -w "${EC}/cooler_boost" ]]; then printf 'off' > "${EC}/cooler_boost"; fi
  after_fan "$1"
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
    off) icon="mode_fan_off" ;;
    boost) icon="cyclone" ;;
    *) icon="mode_fan" ;;
  esac
  tip="Fan: ${p}\nCPU fan  $(fan_line cpu)\nGPU fan  $(fan_line gpu)\nCooler Boost: ${b:-n/a}\n\nclick: next fan mode · right click: Cooler Boost · middle: MControlCenter"
  printf '{"text": "<span font_family=\\"Material Symbols Rounded\\" font_weight=\\"300\\" size=\\"13pt\\" rise=\\"-3pt\\">%s</span>", "alt": "%s", "class": "%s", "tooltip": "%s"}\n' \
    "${icon}" "${p}" "${p}$([[ "${b}" == on ]] && echo ' boost')" "${tip}"
}

case "${1:-status}" in
  status)      status ;;
  set)         set_profile "${2:?mode}" ;;
  cycle)       set_profile "$(fan_steps | next_of "$(profile)")" ;;
  boost)       boost "${2:-toggle}" ;;
  boost-state) [[ "$(rd "${EC}/cooler_boost")" == on ]] && echo true || echo false ;;
  profile)     profile ;;
  fan-mode)    fan_mode_name ;;
  *) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
