#!/usr/bin/env bash
# The bar process for sakura-waybar.service.
# systemd restarts this unit on failure. When the Wayland socket is already
# gone the session is over, so exit 0 and do not respawn into a dead display.
waybar &
pid=$!
wait "${pid}"
code=$?
disp="${WAYLAND_DISPLAY:-}"
if [[ -z "${disp}" || ! -S "${XDG_RUNTIME_DIR:-}/${disp}" ]]; then
  exit 0
fi
exit "${code}"
