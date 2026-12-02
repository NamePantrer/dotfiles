#!/usr/bin/env bash
# Fn / hardware keys on the MSI Bravo 15 C7VF (MS-158N).
#
# The C7VE manual (same chassis generation) maps the hotkey row, with Fn+Esc
# flipping Fn lock (LED on Esc): F1 mute, F2 volume down, F3 volume up, then
# touchpad, microphone, webcam. Keyboard backlight is Fn+PgUp / Fn+PgDn on the
# Bravo 15 manual, which is XF86KbdBrightnessUp/Down when the EC emits it.
# Airplane mode is Fn+F10 on the English Bravo 15 manual.
#
# msi-wmi reports brightness / volume / mute (scancodes 0xD0-0xD4). It DROPS
# webcam 0x57, wlan 0x5f, bluetooth 0x56 and touchpad 0x08 (KE_IGNORE) and
# any scancode not in that table ("Unknown key pressed" in dmesg, no evdev
# event). Those binds below still exist so a key that arrives as the usual
# XF86 symbol works. If `wev` stays silent, the kernel ate the combo: see
# docs/HARDWARE.md. Do not rebind Page_Up/Page_Down; confirm the real keysym
# with wev first.
#
#   fn-actions.sh volume-up|volume-down|volume-mute|mic-mute
#   fn-actions.sh brightness-up|brightness-down
#   fn-actions.sh kbd-up|kbd-down|kbd-toggle
#   fn-actions.sh touchpad|webcam|webcam-set|webcam-state
#   fn-actions.sh airplane|wifi|bluetooth|tools|display
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AUDIO="${DIR}/audio-route.sh"
STATE="${DIR}/sakura-state.sh"
EC="${MSI_EC_ROOT:-/sys/devices/platform/msi-ec}"

osd() {  # icon 0..1 text
  swayosd-client --custom-icon "$1" --custom-progress "$2" --custom-progress-text "$3" >/dev/null 2>&1
}

note() { if [[ -x "${STATE}" ]]; then "${STATE}" note "$1" "$2" || true; fi; }

kbd_dev() {
  # brightnessctl 0.5.1 -m is device,class,current,percent,max. The name is field 1.
  local d=""
  d="$(brightnessctl -l -m -c leds 2>/dev/null | awk -F, '$1 ~ /kbd_backlight/ {print $1; exit}')"
  [[ -n "${d}" ]] || d="msiacpi::kbd_backlight"
  printf '%s' "${d}"
}

kbd_pct() {
  local dev="$1" p
  p="$(brightnessctl -d "${dev}" -m 2>/dev/null | awk -F, '{print $4}' | tr -d '%')"
  printf '%s' "${p:-0}"
}

kbd_step() {  # up|down|toggle
  local dev pct frac
  dev="$(kbd_dev || true)"
  if [[ -z "${dev}" ]]; then
    notify-send -a kbd "Keyboard light" "no kbd_backlight LED (is msi-ec loaded?)" -t 1500 || true
    return 0
  fi
  case "$1" in
    up)     brightnessctl -q -d "${dev}" set 1+ ;;
    down)   brightnessctl -q -d "${dev}" set 1- ;;
    toggle)
      if [[ "$(brightnessctl -d "${dev}" get)" == 0 ]]; then
        brightnessctl -q -d "${dev}" set 100%
      else
        brightnessctl -q -d "${dev}" set 0
      fi
      ;;
  esac
  pct="$(kbd_pct "${dev}")"
  frac="$(awk -v p="${pct:-0}" 'BEGIN{printf "%.3f", (p+0)/100}')"
  osd keyboard-brightness-symbolic "${frac}" "${pct}%" \
    || notify-send -a kbd -h string:x-canonical-private-synchronous:kbd -h "int:value:${pct}" "Keyboard light" "${pct}%" -t 1200 \
    || true
}

webcam_is_on() {
  local cur=""
  [[ -e "${EC}/webcam" ]] || return 1
  cur="$(tr -d '[:space:]' < "${EC}/webcam")"
  case "${cur}" in
    on|1|true|enabled|yes) return 0 ;;
    *) return 1 ;;
  esac
}

webcam_write() {  # on|off
  local f="${EC}/$1" want="$2" cur
  [[ -e "${f}" ]] || return 1
  cur="$(tr -d '[:space:]' < "${f}")"
  case "${cur}" in
    on|off) printf '%s\n' "${want}" > "${f}" ;;
    *) if [[ "${want}" == on ]]; then printf '1\n' > "${f}"; else printf '0\n' > "${f}"; fi ;;
  esac
}

webcam_apply() {  # on|off
  if [[ ! -e "${EC}/webcam" ]]; then
    notify-send -a webcam "Webcam" "msi-ec has no webcam control" -t 2000 || true
    return 0
  fi
  webcam_write webcam "$1" || { notify-send -a webcam "Webcam" "could not write ${EC}/webcam (udev rule / re-login?)" -t 2500 || true; return 0; }
  if [[ -e "${EC}/webcam_block" ]]; then
    if [[ "$1" == on ]]; then webcam_write webcam_block off || true
    else webcam_write webcam_block on || true
    fi
  fi
  note webcam "$1"
  if [[ "$1" == on ]]; then
    osd camera-video-symbolic 1 "on" || notify-send -a webcam "Webcam" "on" -t 1200 || true
  else
    osd camera-disabled-symbolic 0 "off" || notify-send -a webcam "Webcam" "off" -t 1200 || true
  fi
}

touchpad_name() {
  hyprctl -j devices 2>/dev/null | jq -r '.mice[]?.name // empty' \
    | awk 'BEGIN{IGNORECASE=1} /touchpad|trackpad|synaptics|elan|msft0001/ {print; exit}'
}

case "${1:-}" in
  volume-up)
    "${AUDIO}" set-muted 0 || true
    swayosd-client --output-volume raise --max-volume 100 >/dev/null 2>&1 \
      || wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+ >/dev/null 2>&1 || true
    "${AUDIO}" sync || true
    "${AUDIO}" leds || true
    ;;
  volume-down)
    swayosd-client --output-volume lower >/dev/null 2>&1 \
      || wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- >/dev/null 2>&1 || true
    ;;
  volume-mute)
    # Flip the saved intent (and PipeWire) ourselves. swayosd's mute-toggle
    # would flip a second time, so the pill is drawn from the result instead.
    "${AUDIO}" toggle || true
    vol="$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk '{print $2; exit}')"
    if [[ "$(tr -d '[:space:]' < "${XDG_STATE_HOME:-${HOME}/.local/state}/sakura/speaker-muted" 2>/dev/null || echo 0)" == 1 ]]; then
      osd audio-volume-muted-symbolic 0 "muted" || true
    else
      osd audio-volume-high-symbolic "${vol:-0.4}" "on" || true
    fi
    ;;
  mic-mute)
    swayosd-client --input-volume mute-toggle >/dev/null 2>&1 \
      || wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle >/dev/null 2>&1 || true
    "${AUDIO}" leds || true
    ;;
  brightness-up)   swayosd-client --brightness raise >/dev/null 2>&1 || brightnessctl set 5%+ ;;
  brightness-down) swayosd-client --brightness lower >/dev/null 2>&1 || brightnessctl set 5%- ;;
  kbd-up)          kbd_step up ;;
  kbd-down)        kbd_step down ;;
  kbd-toggle)      kbd_step toggle ;;
  touchpad|touchpad-on|touchpad-off)
    name="$(touchpad_name || true)"
    if [[ -z "${name}" ]]; then
      notify-send -a touchpad "Touchpad" "no touchpad in hyprctl devices" -t 2000 || true
      exit 0
    fi
    cur="$("${STATE}" get touchpad 2>/dev/null || true)"
    want="on"
    case "$1" in
      touchpad) [[ "${cur}" == off ]] && want="on" || want="off" ;;
      touchpad-on) want="on" ;;
      touchpad-off) want="off" ;;
    esac
    if [[ "${want}" == on ]]; then
      hyprctl keyword "device[${name}]:enabled true" >/dev/null 2>&1 || true
      note touchpad on
      osd input-touchpad-symbolic 1 "on" || notify-send -a touchpad "Touchpad" "on" -t 1200 || true
    else
      hyprctl keyword "device[${name}]:enabled false" >/dev/null 2>&1 || true
      note touchpad off
      osd touchpad-disabled-symbolic 0 "off" || notify-send -a touchpad "Touchpad" "off" -t 1200 || true
    fi
    ;;
  webcam)
    if webcam_is_on; then webcam_apply off; else webcam_apply on; fi
    ;;
  webcam-set)
    # swaync toggle: SWAYNC_TOGGLE_STATE=true means the button is now on.
    if [[ "${SWAYNC_TOGGLE_STATE:-false}" == true ]]; then webcam_apply on; else webcam_apply off; fi
    ;;
  webcam-state)
    if webcam_is_on; then printf 'true\n'; else printf 'false\n'; fi
    ;;
  airplane)
    wifi="$(nmcli -g WIFI radio 2>/dev/null || nmcli radio wifi 2>/dev/null || echo enabled)"
    if [[ "${wifi}" == enabled ]] || [[ "$("${DIR}/bt-radio.sh" state)" == true ]]; then
      nmcli radio wifi off || true
      "${DIR}/bt-radio.sh" off || true
      osd airplane-mode-symbolic 1 "on" || notify-send -a radio "Airplane mode" "on" -t 1200 || true
    else
      nmcli radio wifi on || true
      "${DIR}/bt-radio.sh" on || true
      osd airplane-mode-disabled-symbolic 0 "off" || notify-send -a radio "Airplane mode" "off" -t 1200 || true
    fi
    ;;
  wifi)
    if [[ "$(nmcli radio wifi 2>/dev/null)" == enabled ]]; then
      nmcli radio wifi off || true
      osd network-wireless-disabled-symbolic 0 "off" || true
    else
      nmcli radio wifi on || true
      osd network-wireless-symbolic 1 "on" || true
    fi
    ;;
  bluetooth)
    if [[ "$("${DIR}/bt-radio.sh" state)" == true ]]; then
      "${DIR}/bt-radio.sh" off || true
      osd bluetooth-disabled-symbolic 0 "off" || true
    else
      "${DIR}/bt-radio.sh" on || true
      osd bluetooth-symbolic 1 "on" || true
    fi
    ;;
  tools)
    if command -v mcontrolcenter >/dev/null 2>&1; then
      (setsid mcontrolcenter >/dev/null 2>&1 &)
    else
      notify-send -a msi "MSI Center" "mcontrolcenter is not installed" -t 2000 || true
    fi
    ;;
  display)
    # UNVERIFIED keysym (XF86Display). Showing the OSD proves the event arrived;
    # it does not switch outputs. External-monitor mode is gpu-mode.sh hybrid.
    osd video-display-symbolic 1 "display" \
      || notify-send -a display "Display key" "received XF86Display (no output switch)" -t 1500 || true
    ;;
  *) sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
