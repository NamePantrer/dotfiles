#!/usr/bin/env bash
# Sakura system monitor: one floating kitty window with three tabs
#   1 Resources (btop) · 2 GPUs (status, nvtop on demand) · 3 Hardware (sakura-sysinfo)
# Usage: monitor.sh [1|2|3]  - focus the window if it is already open
#                              (optionally switch tab), otherwise launch it.
set -euo pipefail

class="sakura-monitor"
tab="${1:-}"
sock="${XDG_RUNTIME_DIR:-/tmp}/sakura-monitor.sock"
titles=("" "Resources" "GPUs" "Hardware")

focus_tab() {
  local t="${titles[$1]:-}"
  [[ -n "${t}" ]] || return 0
  kitty @ --to "unix:${sock}" focus-tab --match "title:^${t}\$" >/dev/null 2>&1 || true
}

is_open() {
  hyprctl -j clients | jq -e --arg c "${class}" 'any(.[]; .class == $c)' >/dev/null
}

if is_open; then
  hyprctl dispatch "hl.dsp.focus({ window = \"class:^(${class})\$\" })" >/dev/null
  if [[ -n "${tab}" && -S "${sock}" ]]; then
    focus_tab "${tab}"
  fi
  exit 0
fi

rm -f "${sock}"
args=(
  --class "${class}"
  --title "Sakura Monitor"
  --listen-on "unix:${sock}"
  -o allow_remote_control=socket-only
  -o "map=alt+1 goto_tab 1"
  -o "map=alt+2 goto_tab 2"
  -o "map=alt+3 goto_tab 3"
  --session "${HOME}/.config/kitty/monitor.session"
)
kitty "${args[@]}" >/dev/null 2>&1 &
disown

if [[ -n "${tab}" ]]; then
  # wait (max 3 s) for kitty to create its socket, then jump to the requested tab
  for _ in $(seq 30); do
    [[ -S "${sock}" ]] && break
    sleep 0.1
  done
  focus_tab "${tab}"
fi
