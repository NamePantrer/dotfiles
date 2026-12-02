#!/usr/bin/env bash
# Quick-settings toggles for the swaync control centre.
#   qs-toggle.sh wifi|bt|mic|boost          set from $SWAYNC_TOGGLE_STATE (true/false)
#   qs-toggle.sh wifi|bt|mic|boost state    print true/false for swaync's update-command
# One script instead of inline `sh -c '...'` so swaync never has to parse nested quotes.
set -uo pipefail
what="${1:?wifi|bt|mic|boost}"
mode="${2:-set}"
on="${SWAYNC_TOGGLE_STATE:-false}"
fan="${HOME}/.config/hypr/scripts/msi-fan.sh"

state() {
  case "${what}" in
    wifi)  [[ "$(nmcli radio wifi 2>/dev/null)" == enabled ]] ;;
    bt)    [[ "$("${HOME}/.config/hypr/scripts/bt-radio.sh" state 2>/dev/null)" == true ]] ;;
    mic)   wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null | grep -q MUTED ;;
    boost) [[ "$("${fan}" boost-state 2>/dev/null)" == true ]] ;;
    *) return 1 ;;
  esac
}

if [[ "${mode}" == state ]]; then
  if state; then echo true; else echo false; fi
  exit 0
fi

case "${what}" in
  wifi)  if [[ "${on}" == true ]]; then nmcli radio wifi on; else nmcli radio wifi off; fi ;;
  bt)    if [[ "${on}" == true ]]; then "${HOME}/.config/hypr/scripts/bt-radio.sh" on; else "${HOME}/.config/hypr/scripts/bt-radio.sh" off; fi ;;
  mic)
    if [[ "${on}" == true ]]; then wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 1; else wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 0; fi
    "${HOME}/.config/hypr/scripts/audio-route.sh" leds || true
    ;;
  boost) if [[ "${on}" == true ]]; then "${fan}" boost on; else "${fan}" boost off; fi ;;
  *) echo "unknown toggle: ${what}" >&2; exit 1 ;;
esac >/dev/null 2>&1
