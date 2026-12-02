#!/usr/bin/env bash
# swaync runs this for every notification (config template "sakura-track").
# It must not fail: a failure would itself become a notification.
set +e
dir="${XDG_RUNTIME_DIR:-/tmp}/sakura"
mkdir -p "${dir}" 2>/dev/null || exit 0
{
  flock -x 9
  printf '%s %s %s\n' "${SWAYNC_ID:-0}" "${SWAYNC_URGENCY:-Normal}" "$(date +%s)"
} 9>>"${dir}/notify.lock" >> "${dir}/notify.events" 2>/dev/null
exit 0
