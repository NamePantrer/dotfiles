#!/bin/sh
# exit 0 = running on battery (ok to suspend), 1 = on AC power
for ac in /sys/class/power_supply/A*/online /sys/class/power_supply/*AC*/online; do
  [ -r "$ac" ] || continue
  [ "$(cat "$ac")" = "1" ] && exit 1
done
exit 0
