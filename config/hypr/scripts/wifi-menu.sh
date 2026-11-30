#!/usr/bin/env bash
# Wi-Fi menu (click the network icon in the bar): pick a network, type the
# password if needed. This is the only network UI: nm-applet is not started,
# so the tray never shows a second Wi-Fi icon.
set -euo pipefail
pkill -x rofi && exit 0
theme="${HOME}/.config/rofi/menu.rasi"
ssids=(); rows=()
while IFS=: read -r inuse signal security ssid; do
  [[ -n "${ssid}" ]] || continue
  for s in "${ssids[@]}"; do [[ "${s}" == "${ssid}" ]] && continue 2; done
  if   (( signal >= 75 )); then bars="󰤨"; elif (( signal >= 50 )); then bars="󰤥"
  elif (( signal >= 25 )); then bars="󰤢"; else bars="󰤟"; fi
  lock=" "; [[ -n "${security}" && "${security}" != "--" ]] && lock="󰌾"
  mark=""; [[ "${inuse}" == "*" ]] && mark="  (connected)"
  ssids+=("${ssid}"); rows+=("${bars} ${lock}  ${ssid}${mark}")
done < <(nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID device wifi list --rescan auto 2>/dev/null)

idx="$( { printf '%s\n' "󰖪  Turn Wi-Fi off"; printf '%s\n' "${rows[@]}"; } \
  | rofi -dmenu -i -format i -p '󰖩' -theme "${theme}" || true)"
[[ -n "${idx}" ]] || exit 0
if (( idx == 0 )); then nmcli radio wifi off; exit 0; fi
ssid="${ssids[$((idx - 1))]}"
if nmcli -t -f NAME connection show | grep -Fxq -- "${ssid}"; then
  nmcli connection up id "${ssid}" >/dev/null && exit 0
fi
pass="$(rofi -dmenu -password -p '󰌾' -theme "${theme}" -mesg "Password for ${ssid}" \
  -theme-str 'listview { lines: 0; }' < /dev/null || true)"
if nmcli device wifi connect "${ssid}" ${pass:+password "${pass}"} >/dev/null; then
  notify-send -a wifi "Wi-Fi" "Connected to ${ssid}"
else
  notify-send -a wifi -u critical "Wi-Fi" "Could not connect to ${ssid}"
fi
