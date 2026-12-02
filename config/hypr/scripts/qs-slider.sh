#!/usr/bin/env bash
# Control-centre sliders. swaync 0.12.6 runs every command as
# /bin/sh -c "<cmd>" and a double quote inside that string is eaten, so the
# getters and setters live here and the JSON commands have no quotes.
#
#   qs-slider.sh get vol|screen|kbd
#   qs-slider.sh set vol|screen|kbd PERCENT
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
op="${1:?get|set}"
what="${2:?vol|screen|kbd}"
val="${3:-}"

# brightnessctl 0.5.1 -m is device,class,current,percent,max. The name is field 1.
screen_dev() {
  local d=""
  d="$(brightnessctl -l -m -c backlight 2>/dev/null | awk -F, '$1 ~ /amdgpu_bl/ {print $1; exit}')"
  if [[ -z "${d}" ]]; then
    d="$(brightnessctl -l -m -c backlight 2>/dev/null | awk -F, 'NR==1 {print $1; exit}')"
  fi
  printf '%s' "${d}"
}

kbd_dev() {
  local d=""
  d="$(brightnessctl -l -m -c leds 2>/dev/null | awk -F, '$1 ~ /kbd_backlight/ {print $1; exit}')"
  [[ -n "${d}" ]] || d="msiacpi::kbd_backlight"
  printf '%s' "${d}"
}

pct_of() {  # class device -> integer percent, or 0
  local p=""
  p="$(brightnessctl -m -c "$1" -d "$2" 2>/dev/null | awk -F, '{gsub(/%/,"",$4); print $4; exit}' || true)"
  [[ "${p}" =~ ^[0-9]+$ ]] || p=0
  printf '%s\n' "${p}"
}

case "${op}" in
  get)
    case "${what}" in
      vol) "${DIR}/audio-route.sh" volume-percent ;;
      screen)
        dev="$(screen_dev)"
        [[ -n "${dev}" ]] || { printf '0\n'; exit 0; }
        pct_of backlight "${dev}"
        ;;
      kbd) pct_of leds "$(kbd_dev)" ;;
      *) echo "unknown slider: ${what}" >&2; exit 1 ;;
    esac
    ;;
  set)
    case "${what}" in
      vol) "${DIR}/audio-route.sh" volume-set "${val}" ;;
      screen)
        dev="$(screen_dev)"
        [[ -n "${dev}" ]] || exit 0
        brightnessctl -q -c backlight -d "${dev}" set "${val}%"
        ;;
      kbd) brightnessctl -q -c leds -d "$(kbd_dev)" set "${val}%" ;;
      *) echo "unknown slider: ${what}" >&2; exit 1 ;;
    esac
    ;;
  *) echo "usage: qs-slider.sh get|set vol|screen|kbd [percent]" >&2; exit 1 ;;
esac
