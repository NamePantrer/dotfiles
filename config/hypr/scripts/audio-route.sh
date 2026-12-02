#!/usr/bin/env bash
# Speakers on the Bravo 15 C7VF (Realtek ALC256, card id Generic_1,
# PipeWire sink ...HiFi__Speaker__sink).
#
# Two separate mutes stack, and either one is enough to silence the laptop:
#   * PipeWire's sink mute (wpctl). WirePlumber saves this per user.
#   * The ALSA playback switches. Master, Speaker and Headphone all come up
#     [off]. The UCM HiFi boot sequence explicitly turns Speaker off, and a
#     volume slider does not clear a mute, so the speakers stay dead.
#
# WirePlumber keeps the volume. This script keeps the mute bit that UCM would
# otherwise poison: ~/.local/state/sakura/speaker-muted is 0 or 1. The first
# run of a new install forces it to 0, because the mute captured on this
# machine was the bug, not a choice. After that, Fn mute / the slider / pavucontrol
# update the bit, and every login reapplies it once PipeWire is up so a later
# UCM pass cannot turn the switches off again.
#
#   audio-route.sh watch          login: settle, then follow sink changes
#   audio-route.sh toggle         flip speaker mute (XF86AudioMute)
#   audio-route.sh set-muted 0|1  user intent
#   audio-route.sh leds           platform::mute / platform::micmute
#   audio-route.sh sync           hardware switches follow the current intent
set -euo pipefail

STATE_DIR="${XDG_STATE_HOME:-${HOME}/.local/state}/sakura"
INTENT="${STATE_DIR}/speaker-muted"
MIGRATED="${STATE_DIR}/audio-migrated"
RUNTIME="${XDG_RUNTIME_DIR:-/tmp}/sakura"

intent_get() {
  local v="0"
  [[ -f "${INTENT}" ]] && v="$(tr -d '[:space:]' < "${INTENT}")"
  [[ "${v}" == 1 ]] && printf '1\n' || printf '0\n'
}

intent_set() {
  mkdir -p "${STATE_DIR}"
  printf '%s\n' "$1" > "${INTENT}"
}

analog_card() (
  local d id cf line
  shopt -s nullglob
  for d in /proc/asound/card[0-9]*; do
    [[ -f "${d}/id" ]] || continue
    id="$(<"${d}/id")"
    for cf in "${d}"/codec#*; do
      [[ -f "${cf}" ]] || continue
      line="$(grep -m1 '^Codec:' "${cf}" || true)"
      if [[ "${line}" == *ALC256* || "${line}" == *ALC255* || "${line}" == *ALC269* ]]; then
        printf '%s\n' "${id}"
        return 0
      fi
    done
  done
  return 1
)

have_sink() { pactl info >/dev/null 2>&1 && pactl get-default-sink >/dev/null 2>&1; }

wp_muted() {  # $1 = @DEFAULT_AUDIO_SINK@ | @DEFAULT_AUDIO_SOURCE@
  wpctl get-volume "$1" 2>/dev/null | grep -q '\[MUTED\]'
}

wp_volume() {
  wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk '{print $2; exit}'
}

sset_if() {  # card control on|off|cap|nocap
  local card="$1" ctrl="$2" mode="$3" cur
  cur="$(amixer -c "${card}" sget "${ctrl}" 2>/dev/null || true)"
  [[ -n "${cur}" ]] || return 0
  case "${mode}" in
    on)    grep -q '\[on\]' <<<"${cur}" && return 0 ;;
    off)   grep -q '\[off\]' <<<"${cur}" && return 0 ;;
    cap)   grep -q '\[on\]' <<<"${cur}" && return 0 ;;
    nocap) grep -q '\[off\]' <<<"${cur}" && return 0 ;;
  esac
  amixer -c "${card}" sset "${ctrl}" "${mode}" >/dev/null 2>&1 || true
}

jack_plugged() {
  local line
  line="$(amixer -c "$1" contents 2>/dev/null | awk '
    /name=.*(Headphone|Headset).*Jack/ {g=1}
    g && /: values=/ {print; exit}' || true)"
  [[ "${line}" == *"=on"* ]]
}

hw_apply() {  # $1 = card, $2 = 1 muted / 0 live
  local card="$1" muted="$2"
  if [[ "${muted}" == 1 ]]; then
    sset_if "${card}" Master off
    sset_if "${card}" Speaker off
    sset_if "${card}" Headphone off
    return 0
  fi
  # Switches only. Never write Master/Speaker volume here: PipeWire's
  # sink volume is that ALSA element, and a rewrite snaps the slider back.
  sset_if "${card}" Master on
  # SAKURA_JACK=off forces the internal speakers when jack sense sticks "plugged".
  local plugged=0
  case "${SAKURA_JACK:-auto}" in
    off) plugged=0 ;;
    on)  plugged=1 ;;
    *) if jack_plugged "${card}"; then plugged=1; fi ;;
  esac
  if (( plugged )); then
    sset_if "${card}" Headphone on
    amixer -c "${card}" sset 'Auto-Mute Mode' Enabled >/dev/null 2>&1 || sset_if "${card}" Speaker off
  else
    sset_if "${card}" Speaker on
    sset_if "${card}" Headphone off
  fi
}

capture_apply() {
  local card="$1" src
  src="$(pactl get-default-source 2>/dev/null || true)"
  [[ "${src}" == *"${card}"* || "${src}" == *Generic* ]] || return 0
  if wp_muted @DEFAULT_AUDIO_SOURCE@; then
    sset_if "${card}" Capture nocap
  else
    sset_if "${card}" Capture cap
  fi
}

led_write() {  # sysfs path, 0|1. Class is leds so this cannot hit amdgpu_bl1.
  local path="$1" v="$2" cur="" name
  [[ -e "${path}/brightness" ]] || return 0
  cur="$(tr -d '[:space:]' < "${path}/brightness" 2>/dev/null || true)"
  [[ "${cur}" == "${v}" ]] && return 0
  if [[ -w "${path}/brightness" ]]; then
    printf '%s\n' "${v}" > "${path}/brightness" || true
    return 0
  fi
  name="$(basename "${path}")"
  brightnessctl -q -c leds -d "${name}" set "${v}" >/dev/null 2>&1 || true
}

leds() {
  local sinkmic=0 sourcemic=0
  wp_muted @DEFAULT_AUDIO_SINK@ && sinkmic=1
  wp_muted @DEFAULT_AUDIO_SOURCE@ && sourcemic=1
  led_write /sys/class/leds/platform::mute "${sinkmic}"
  led_write /sys/class/leds/platform::micmute "${sourcemic}"
}

prefer_speakers() {
  local def spk
  def="$(pactl get-default-sink 2>/dev/null || true)"
  case "${def}" in
    *HDMI*|*hdmi*|*DisplayPort*)
      spk="$(pactl list short sinks 2>/dev/null | awk '/HiFi__Speaker__sink/ {print $2; exit}')"
      if [[ -n "${spk}" ]]; then pactl set-default-sink "${spk}" >/dev/null 2>&1 || true; fi
      ;;
  esac
}

apply_intent() {
  local card="$1" intent cur=0
  intent="$(intent_get)"
  wp_muted @DEFAULT_AUDIO_SINK@ && cur=1
  if [[ "${cur}" != "${intent}" ]]; then
    if [[ "${intent}" == 1 ]]; then
      wpctl set-mute @DEFAULT_AUDIO_SINK@ 1 >/dev/null 2>&1 || true
    else
      wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 >/dev/null 2>&1 || true
    fi
  fi
  hw_apply "${card}" "${intent}"
  capture_apply "${card}"
  leds
}

volume_percent() {
  local vol
  vol="$(wp_volume || true)"
  [[ -n "${vol}" ]] || { printf '0\n'; return 0; }
  awk -v v="${vol}" 'BEGIN{printf "%d\n", (v+0)*100+0.5}'
}

# Slider setter. Unmute once if needed, then set the level. No ALSA rewrite.
volume_set() {
  local pct="${1:-0}"
  intent_set 0
  if wp_muted @DEFAULT_AUDIO_SINK@; then
    wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 >/dev/null 2>&1 || true
  fi
  wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ "${pct}%" >/dev/null 2>&1 || true
}

migrate() {
  local vol
  [[ -f "${MIGRATED}" ]] && return 0
  mkdir -p "${STATE_DIR}"
  # The mute in the diagnostics is the UCM default, not a saved preference.
  intent_set 0
  wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 0 >/dev/null 2>&1 || true
  vol="$(wp_volume || true)"
  if [[ -n "${vol}" ]] && awk -v v="${vol}" 'BEGIN{exit !(v+0 < 0.02)}'; then
    wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.35 >/dev/null 2>&1 || true
  fi
  printf '%s\n' "$(date -Is)" > "${MIGRATED}"
}

cmd_set() {
  local card
  card="$(analog_card || true)"
  intent_set "$1"
  [[ -n "${card}" ]] && have_sink && apply_intent "${card}"
  leds
}

cmd_toggle() {
  if [[ "$(intent_get)" == 1 ]]; then cmd_set 0; else cmd_set 1; fi
}

cmd_sync() {
  local card intent
  card="$(analog_card || true)"
  [[ -n "${card}" ]] || return 0
  intent="$(intent_get)"
  hw_apply "${card}" "${intent}"
  capture_apply "${card}"
  leds
}

# volume-only: do not write. A sink event whose mute already matches the saved
# intent is the slider (or a key) changing the level. Rewriting ALSA or calling
# wpctl here restores the previous route and the slider snaps back.
follow_user() {
  local card="$1" ev="$2" intent wp="0"
  wp_muted @DEFAULT_AUDIO_SINK@ && wp="1"
  intent="$(intent_get)"
  # volume-only: do not write. Mute already matches and this is not a card reload.
  if [[ "${wp}" == "${intent}" && "${ev}" != *card* ]]; then
    return 0
  fi
  if [[ "${ev}" == *card* && "${wp}" == 1 && "${intent}" == 0 ]]; then
    apply_intent "${card}"
  elif [[ "${wp}" != "${intent}" && "${ev}" == *card* ]]; then
    apply_intent "${card}"
  elif [[ "${wp}" != "${intent}" ]]; then
    intent_set "${wp}"
    hw_apply "${card}" "${wp}"
    leds
  fi
}

cmd_watch() {
  mkdir -p "${RUNTIME}" "${STATE_DIR}"
  exec 9>"${RUNTIME}/audio-route.lock"
  flock -n 9 || exit 0
  local card=""
  for _ in $(seq 40); do
    card="$(analog_card || true)"
    if [[ -n "${card}" ]] && have_sink; then break; fi
    sleep 0.5
  done
  [[ -n "${card}" ]] || { printf 'audio-route: no ALC256 card\n' >&2; exit 0; }
  have_sink || { printf 'audio-route: PipeWire is not up\n' >&2; exit 0; }
  prefer_speakers
  migrate
  apply_intent "${card}"
  command -v pactl >/dev/null 2>&1 || exit 0
  local fifo ev=""
  fifo="${RUNTIME}/audio-sub"
  rm -f "${fifo}"
  mkfifo "${fifo}"
  exec 8<>"${fifo}"
  pactl subscribe > "${fifo}" 2>/dev/null &
  local subpid=$!
  trap 'kill "${subpid}" 2>/dev/null || true; rm -f "${fifo}"' EXIT
  while true; do
    ev=""
    if IFS= read -r -t 3 -u 8 ev; then
      case "${ev}" in
        *sink*|*source*|*server*|*card*) follow_user "${card}" "${ev}" ;;
      esac
    else
      rc=$?
      if (( rc > 128 )); then
        : # volume-only timer tick: do not write switches, volume, or backlight
      else
        # pactl subscribe closed the fifo. Restart it; don't spin.
        kill "${subpid}" 2>/dev/null || true
        sleep 1
        pactl subscribe > "${fifo}" 2>/dev/null &
        subpid=$!
      fi
    fi
  done
}

case "${1:-watch}" in
  watch)          cmd_watch ;;
  toggle)         cmd_toggle ;;
  set-muted)      cmd_set "${2:?0 or 1}" ;;
  leds)           leds ;;
  sync)           cmd_sync ;;
  volume-percent) volume_percent ;;
  volume-set)     volume_set "${2:?percent}" ;;
  *) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
