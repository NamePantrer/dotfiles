#!/usr/bin/env bash
# Clipboard history (SUPER+V): cliphist + wofi
set -euo pipefail
sel="$(cliphist list | wofi --dmenu --insensitive --prompt 'Clipboard' --cache-file /dev/null || true)"
[[ -n "${sel}" ]] || exit 0
printf '%s' "${sel}" | cliphist decode | wl-copy
