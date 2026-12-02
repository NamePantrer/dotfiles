#!/usr/bin/env bash
# Wi-Fi menu (click the network icon in the bar).
#
# The network list stays in rofi. The secret is not typed into that list:
# rofi's entry placeholder is "Search", and on rofi 2.1 -password still uses
# that field (see the netis49 screenshot). A Gtk password entry asks instead.
# WPA-Enterprise (802.1X / eduroam-style) asks for identity and password, with
# PEAP+MSCHAPv2 as the default and optional anonymous identity, domain and CA.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
theme="${HOME}/.config/rofi/menu.rasi"
ASK="${DIR}/wifi-ask.py"

pkill -x rofi && exit 0

radio="$(nmcli radio wifi 2>/dev/null | awk 'NR==1{print $1}')"
if [[ "${radio}" != enabled ]]; then
  idx="$(printf '%s\n' "󰖩  Turn Wi-Fi on" | rofi -dmenu -i -format i -p '󰖩' -theme "${theme}" || true)"
  [[ "${idx}" == 0 ]] || exit 0
  nmcli radio wifi on
  notify-send -a wifi "Wi-Fi" "Radio on" -t 1500 || true
  exit 0
fi

ssids=()
secs=()
rows=()
while IFS=: read -r inuse signal security ssid; do
  security="${security//\\:/$'\x1f'}"
  ssid="${ssid//\\:/$'\x1f'}"
  security="${security//\\\\/\\}"
  ssid="${ssid//\\\\/\\}"
  security="${security//$'\x1f'/:}"
  ssid="${ssid//$'\x1f'/:}"
  [[ -n "${ssid}" ]] || continue
  for s in "${ssids[@]}"; do [[ "${s}" == "${ssid}" ]] && continue 2; done
  if   (( signal >= 75 )); then bars="󰤨"; elif (( signal >= 50 )); then bars="󰤥"
  elif (( signal >= 25 )); then bars="󰤢"; else bars="󰤟"; fi
  lock=" "
  [[ -n "${security}" && "${security}" != "--" ]] && lock="󰌾"
  mark=""
  [[ "${inuse}" == "*" ]] && mark="  (connected)"
  ssids+=("${ssid}")
  secs+=("${security}")
  rows+=("${bars} ${lock}  ${ssid}${mark}")
done < <(nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID device wifi list --rescan auto 2>/dev/null || true)

idx="$( { printf '%s\n' "󰖪  Turn Wi-Fi off"; printf '%s\n' "${rows[@]}"; } \
  | rofi -dmenu -i -format i -p '󰖩' -theme "${theme}" || true)"
[[ -n "${idx}" ]] || exit 0
if (( idx == 0 )); then nmcli radio wifi off; exit 0; fi
ssid="${ssids[$((idx - 1))]}"
security="${secs[$((idx - 1))]}"

log_err() {
  local msg="$1"
  mkdir -p "${HOME}/.cache/sakura"
  printf '%s %s\n' "$(date '+%F %T')" "${msg}" >> "${HOME}/.cache/sakura/wifi.log"
}

if nmcli -t -f NAME connection show | grep -Fxq -- "${ssid}"; then
  if nmcli -w 20 connection up id "${ssid}" >/dev/null 2>&1; then
    notify-send -a wifi "Wi-Fi" "Connected to ${ssid}" -t 2000 || true
    exit 0
  fi
fi

enterprise=0
if [[ "${security}" =~ 802\.1[Xx]|EAP|[Ee]nterprise ]]; then enterprise=1; fi

umask 077
tmp="$(mktemp)"
trap 'rm -f "${tmp}"' EXIT

if (( enterprise )); then
  if ! python3 "${ASK}" eap "${ssid}" "${tmp}"; then
    log_err "wifi-ask eap failed for ${ssid}"
    notify-send -a wifi "Wi-Fi" "Password prompt failed for ${ssid}" -t 3000 || true
    exit 0
  fi
  [[ "$(jq -r '.ok' "${tmp}")" == true ]] || exit 0
  identity="$(jq -r '.identity // empty' "${tmp}")"
  pass="$(jq -r '.password // empty' "${tmp}")"
  eap="$(jq -r '.eap // "peap"' "${tmp}")"
  anon="$(jq -r '.anonymous // empty' "${tmp}")"
  domain="$(jq -r '.domain // empty' "${tmp}")"
  ca="$(jq -r '.ca // empty' "${tmp}")"
  [[ -n "${identity}" && -n "${pass}" ]] || { notify-send -a wifi "Wi-Fi" "Identity and password are both required" -t 2500 || true; exit 0; }
  args=(
    connection.autoconnect yes
    802-11-wireless.ssid "${ssid}"
    802-11-wireless.mode infrastructure
    802-11-wireless-security.key-mgmt wpa-eap
    802-1x.eap "${eap}"
    802-1x.phase2-auth mschapv2
    802-1x.identity "${identity}"
    802-1x.password "${pass}"
    802-1x.password-flags 0
  )
  if [[ -n "${anon}" ]]; then args+=(802-1x.anonymous-identity "${anon}"); fi
  if [[ -n "${domain}" ]]; then args+=(802-1x.domain-suffix-match "${domain}"); fi
  if [[ -n "${ca}" && -r "${ca}" ]]; then
    args+=(802-1x.ca-cert "${ca}" 802-1x.system-ca-certs no)
  else
    args+=(802-1x.system-ca-certs yes)
  fi
  if nmcli -t -f NAME connection show | grep -Fxq -- "${ssid}"; then
    err="$(nmcli connection modify "${ssid}" "${args[@]}" 2>&1)" || { log_err "${err//"${pass}"/***}"; notify-send -a wifi -u critical "Wi-Fi" "Could not update ${ssid}"; exit 0; }
  else
    err="$(nmcli connection add type wifi con-name "${ssid}" ssid "${ssid}" "${args[@]}" 2>&1)" || { log_err "${err//"${pass}"/***}"; notify-send -a wifi -u critical "Wi-Fi" "Could not add ${ssid}"; exit 0; }
  fi
  if err="$(nmcli -w 40 connection up id "${ssid}" 2>&1)"; then
    notify-send -a wifi "Wi-Fi" "Connected to ${ssid}" -t 2000 || true
  else
    log_err "${err//"${pass}"/***}"
    notify-send -a wifi -u critical "Wi-Fi" "Could not connect to ${ssid}"
  fi
  exit 0
fi

# Open, OWE, or a PSK / SAE passphrase.
if [[ -z "${security}" || "${security}" == "--" || "${security}" == OWE ]]; then
  if nmcli -w 25 device wifi connect "${ssid}" >/dev/null 2>&1; then
    notify-send -a wifi "Wi-Fi" "Connected to ${ssid}" -t 2000 || true
  else
    notify-send -a wifi -u critical "Wi-Fi" "Could not connect to ${ssid}"
  fi
  exit 0
fi

if ! python3 "${ASK}" psk "${ssid}" "${tmp}"; then
  log_err "wifi-ask psk failed for ${ssid}"
  notify-send -a wifi "Wi-Fi" "Password prompt failed for ${ssid}" -t 3000 || true
  exit 0
fi
[[ "$(jq -r '.ok' "${tmp}")" == true ]] || exit 0
pass="$(jq -r '.password // empty' "${tmp}")"
[[ -n "${pass}" ]] || exit 0
if err="$(nmcli -w 25 device wifi connect "${ssid}" password "${pass}" 2>&1)"; then
  notify-send -a wifi "Wi-Fi" "Connected to ${ssid}" -t 2000 || true
else
  log_err "${err//"${pass}"/***}"
  notify-send -a wifi -u critical "Wi-Fi" "Could not connect to ${ssid}"
fi
