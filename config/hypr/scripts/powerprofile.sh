#!/usr/bin/env bash
# Cycle power-profiles-daemon: power-saver -> balanced -> performance
set -euo pipefail
command -v powerprofilesctl >/dev/null || exit 0
case "$(powerprofilesctl get)" in
  power-saver) next=balanced ;;
  balanced)    next=performance ;;
  *)           next=power-saver ;;
esac
powerprofilesctl set "${next}" && notify-send -a power "Power profile" "${next}" -t 1500
