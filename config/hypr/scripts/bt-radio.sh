#!/usr/bin/env bash
# Bluetooth radio. Off must soft-block, or sakura-bt-restore turns it back on
# at the next boot (it trusts rfkill, not bluetoothctl power).
#
#   bt-radio.sh on|off|state
set -uo pipefail

blocked() { rfkill list bluetooth 2>/dev/null | grep -q 'Soft blocked: yes'; }

case "${1:-state}" in
  on)
    rfkill unblock bluetooth >/dev/null 2>&1 || true
    sleep 0.3
    bluetoothctl power on >/dev/null 2>&1 || true
    ;;
  off)
    bluetoothctl power off >/dev/null 2>&1 || true
    rfkill block bluetooth >/dev/null 2>&1 || true
    ;;
  state)
    if blocked; then
      printf 'false\n'
    elif bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'; then
      printf 'true\n'
    else
      printf 'false\n'
    fi
    ;;
  *) echo "usage: bt-radio.sh on|off|state" >&2; exit 1 ;;
esac
