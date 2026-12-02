#!/usr/bin/env bash
# Fan and power tiles in the swaync control centre.
#
#   qs-icons.sh fan-cycle | power-cycle | refresh
#
# Fan cycle is fan_mode plus Cooler Boost, via msi-fan.sh (the only writer
# of those two files). Power cycle is power-saver, balanced, performance,
# and max. The power tile owns shift_mode: max writes turbo, and every other
# step writes the shift mode that matches that power profile. It does not
# touch fan_mode.
#
# The tile art is a CSS background (qs-state.css). swaync buttons have no
# per-action class, so the rule is flowboxchild:nth-child(N) for the label
# qs-fan / qs-power in the rendered config. Reloading the style does not
# recreate the sliders.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${DIR}/../.." && pwd)"
ICON_SRC="${ROOT}/swaync/icons"
CSS="${ROOT}/swaync/qs-state.css"
CFG="${ROOT}/swaync/config.json"
TPL="${ROOT}/swaync/config.template.json"
EC="${MSI_EC_ROOT:-/sys/devices/platform/msi-ec}"
CACHE="${XDG_CACHE_HOME:-${HOME}/.cache}/sakura/qs"
PALETTE="${HOME}/.config/sakura/palette.json"

rd() { tr -d '[:space:]' < "$1" 2>/dev/null || true; }

avail_has() {  # file value
  local avail
  [[ -r "${EC}/$1" ]] || return 1
  avail=" $(tr '\n' ' ' < "${EC}/$1") "
  [[ "${avail}" == *" $2 "* ]]
}

ec_write() {  # file value
  local f="${EC}/$1"
  [[ -e "${f}" ]] || return 1
  printf '%s' "$2" > "${f}"
}

stroke() {
  if [[ -r "${PALETTE}" ]]; then
    python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("on_surface","#eddfe4"))' "${PALETTE}" 2>/dev/null || printf '#eddfe4\n'
  else
    printf '#eddfe4\n'
  fi
}

paint() {  # src name -> prints cache path
  local src="$1" name="$2" dest col
  col="$(stroke)"
  dest="${CACHE}/${name}.svg"
  mkdir -p "${CACHE}"
  sed "s/currentColor/${col}/g" "${src}" > "${dest}"
  printf '%s\n' "${dest}"
}

fan_state() {
  if [[ -x "${DIR}/msi-fan.sh" && -d "${EC}" ]]; then
    "${DIR}/msi-fan.sh" profile 2>/dev/null || printf 'auto\n'
    return 0
  fi
  printf 'auto\n'
}

shift_for() {  # power step -> one shift_mode the EC lists, or nothing
  local want v avail
  [[ -r "${EC}/available_shift_modes" ]] || return 0
  avail=" $(tr '\n' ' ' < "${EC}/available_shift_modes") "
  case "$1" in
    saver) want="eco comfort" ;;
    balanced) want="comfort" ;;
    performance) want="sport comfort" ;;
    max) want="turbo" ;;
    *) return 0 ;;
  esac
  local modes=()
  read -r -a modes <<< "${want}"
  for v in "${modes[@]}"; do
    if [[ "${avail}" == *" ${v} "* ]]; then printf '%s\n' "${v}"; return 0; fi
  done
}

power_state() {
  local shift pp
  shift="$(rd "${EC}/shift_mode")"
  if [[ "${shift}" == turbo ]]; then printf 'max\n'; return 0; fi
  pp="$(powerprofilesctl get 2>/dev/null || echo balanced)"
  case "${pp}" in
    power-saver) printf 'saver\n' ;;
    performance) printf 'performance\n' ;;
    *) printf 'balanced\n' ;;
  esac
}

power_steps() {
  printf 'saver\nbalanced\nperformance\n'
  if avail_has available_shift_modes turbo; then printf 'max\n'; fi
}

power_apply() {
  local shift ppd state
  case "$1" in
    saver) ppd="power-saver" ;;
    balanced) ppd="balanced" ;;
    performance) ppd="performance" ;;
    max) ppd="performance" ;;
    *) return 1 ;;
  esac
  shift="$(shift_for "$1")"
  if [[ "$1" == max && -n "${shift}" ]]; then
    ec_write shift_mode turbo || true
  elif [[ -n "${shift}" ]]; then
    ec_write shift_mode "${shift}" || true
  fi
  powerprofilesctl set "${ppd}" >/dev/null 2>&1 || true
  state="${DIR}/sakura-state.sh"
  if [[ -x "${state}" && "${SAKURA_QS_QUIET:-0}" != 1 ]]; then
    "${state}" note power_mode "$1" || true
  fi
}

next_of() {  # current, then one step per line on stdin. Read every line:
  # returning early closes the pipe and, with pipefail, aborts the cycle (SIGPIPE).
  local cur="$1" first="" chosen="" step seen=0
  while IFS= read -r step || [[ -n "${step}" ]]; do
    [[ -n "${step}" ]] || continue
    [[ -z "${first}" ]] && first="${step}"
    if [[ "${seen}" == 1 && -z "${chosen}" ]]; then chosen="${step}"; fi
    [[ "${step}" == "${cur}" ]] && seen=1
  done
  if [[ -n "${chosen}" ]]; then printf '%s\n' "${chosen}"; else printf '%s\n' "${first}"; fi
}

icon_for() {
  case "$1" in
    off) printf '%s\n' "${ICON_SRC}/fan-off.svg" ;;
    silent) printf '%s\n' "${ICON_SRC}/fan-silent.svg" ;;
    auto) printf '%s\n' "${ICON_SRC}/fan-auto.svg" ;;
    advanced) printf '%s\n' "${ICON_SRC}/fan-advanced.svg" ;;
    boost) printf '%s\n' "${ICON_SRC}/fan-boost-spin.svg" ;;
    saver) printf '%s\n' "${ICON_SRC}/perf-saver.svg" ;;
    balanced) printf '%s\n' "${ICON_SRC}/perf-balanced.svg" ;;
    performance) printf '%s\n' "${ICON_SRC}/perf-performance.svg" ;;
    max) printf '%s\n' "${ICON_SRC}/perf-max.svg" ;;
  esac
}

tile_selectors() {  # nth-child index -> button, hover, active, checked
  local i="$1" base
  base=".widget-buttons-grid > flowbox > flowboxchild:nth-child(${i}) > button"
  printf '%s, %s:hover, %s:active, %s:checked' "${base}" "${base}" "${base}" "${base}"
}

write_css() {
  local fan_i="$1" power_i="$2" fan_icon="$3" power_icon="$4"
  local fan_url="" power_url=""
  if [[ -n "${fan_icon}" ]]; then
    fan_url="file://$(paint "${fan_icon}" "fan-$(basename "${fan_icon}" .svg)")"
  fi
  if [[ -n "${power_icon}" ]]; then
    power_url="file://$(paint "${power_icon}" "power-$(basename "${power_icon}" .svg)")"
  fi
  {
    printf '%s\n' "/* rewritten by qs-icons.sh */"
    if [[ -n "${fan_i}" && -n "${fan_url}" ]]; then
      cat <<EOF
$(tile_selectors "${fan_i}") {
    background-image: url("${fan_url}");
    background-repeat: no-repeat;
    background-position: center;
    background-size: 22px 22px;
    transition: background-color 150ms ease;
}
.widget-buttons-grid > flowbox > flowboxchild:nth-child(${fan_i}) > button > label {
    opacity: 0;
    font-size: 0;
}
EOF
    fi
    if [[ -n "${power_i}" && -n "${power_url}" ]]; then
      cat <<EOF
$(tile_selectors "${power_i}") {
    background-image: url("${power_url}");
    background-repeat: no-repeat;
    background-position: center;
    background-size: 22px 22px;
    transition: background-color 150ms ease;
}
.widget-buttons-grid > flowbox > flowboxchild:nth-child(${power_i}) > button > label {
    opacity: 0;
    font-size: 0;
}
EOF
    fi
  } > "${CSS}.tmp"
  mv -f "${CSS}.tmp" "${CSS}"
}

refresh() {
  local src fan_i="" power_i="" fan power
  if [[ -r "${CFG}" ]]; then src="${CFG}"; else src="${TPL}"; fi
  [[ -r "${src}" ]] || return 0
  while IFS=' ' read -r label idx; do
    case "${label}" in
      qs-fan) fan_i="${idx}" ;;
      qs-power) power_i="${idx}" ;;
    esac
  done < <(python3 - "${src}" <<'PY'
import json, sys
c = json.load(open(sys.argv[1]))
acts = c.get("widget-config", {}).get("buttons-grid", {}).get("actions", [])
for i, a in enumerate(acts, 1):
    lab = a.get("label", "")
    if lab in ("qs-fan", "qs-power"):
        print(lab, i)
PY
)
  fan="$(fan_state 2>/dev/null || echo auto)"
  power="$(power_state 2>/dev/null || echo balanced)"
  write_css "${fan_i}" "${power_i}" "$(icon_for "${fan}")" "$(icon_for "${power}")"
  if pgrep -x swaync >/dev/null 2>&1; then
    swaync-client -rs >/dev/null 2>&1 || true
  fi
}

fan_cycle() {
  [[ -d "${EC}" ]] || { notify-send -a fan "Fans" "msi-ec is not loaded" -t 1500 || true; return 0; }
  # msi-fan cycle writes fan_mode / cooler_boost, then refreshes this CSS.
  "${DIR}/msi-fan.sh" cycle
}

power_cycle() {
  local cur next
  cur="$(power_state)"
  next="$(power_steps | next_of "${cur}")"
  power_apply "${next}"
  refresh
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -a power -h string:x-canonical-private-synchronous:power "Power" "${next}" -t 1200 || true
  fi
}

case "${1:-refresh}" in
  refresh)      refresh ;;
  fan-cycle)    fan_cycle ;;
  power-cycle)  power_cycle ;;
  power-state)  power_state ;;
  power-set)    power_apply "${2:?saver|balanced|performance|max}" ;;
  *) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
