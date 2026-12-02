#!/usr/bin/env bash
# waybar_signal N
#
# Ask a running waybar to refresh the module that listens for SIGRTMIN+N.
# Two conditions, both required:
#
#   * that waybar process has been alive for at least ~5 seconds
#     (/proc/<pid>/stat starttime). A younger bar has not installed its
#     custom-module handlers yet, and the default action of a realtime
#     signal is to terminate the process.
#   * every "signal" in the waybar config belongs to a module that is
#     actually on the bar, and N is one of those signals. A signal whose
#     module is not loaded has no handler either, so it would also kill
#     the bar.
#
# Anything else is a no-op. Callers must not send the signal themselves.
#
#   waybar-signal.sh 9
#   source waybar-signal.sh && waybar_signal 9

waybar_config_path() {
  if [[ -n "${WAYBAR_CONFIG:-}" && -f "${WAYBAR_CONFIG}" ]]; then
    printf '%s\n' "${WAYBAR_CONFIG}"
    return 0
  fi
  local base="${XDG_CONFIG_HOME:-${HOME}/.config}/waybar" f
  for f in "${base}/config.jsonc" "${base}/config" "${base}/config.json"; do
    [[ -f "${f}" ]] && { printf '%s\n' "${f}"; return 0; }
  done
  return 1
}

# seconds since the process started, from field 22 of /proc/<pid>/stat
waybar_age() {
  local pid="$1" clk up stat rest start
  [[ -r "/proc/${pid}/stat" ]] || return 1
  clk="$(getconf CLK_TCK 2>/dev/null)" || return 1
  [[ -r /proc/uptime ]] || return 1
  read -r up _ < /proc/uptime || return 1
  stat="$(<"/proc/${pid}/stat")"
  rest="${stat#*)}"
  start="$(awk '{ print $20 }' <<<"${rest}")"
  [[ "${start}" =~ ^[0-9]+$ ]] || return 1
  awk -v up="${up}" -v start="${start}" -v clk="${clk}" 'BEGIN { printf "%.3f\n", up - (start / clk) }'
}

waybar_signal_ready() {
  local age min="${WAYBAR_SIGNAL_MIN_AGE:-5}"
  age="$(waybar_age "$1")" || return 1
  awk -v age="${age}" -v min="${min}" 'BEGIN { exit !(age + 0 >= min + 0) }'
}

# 0 when N is safe to send: every configured signal sits on a visible module, and N is one of them.
waybar_signal_allowed() {
  local cfg n="${1:-}"
  [[ "${n}" =~ ^[0-9]+$ ]] || return 1
  cfg="$(waybar_config_path)" || return 1
  python3 - "${cfg}" "${n}" <<'PY'
import json, sys

def strip_jsonc(text):
    out, i, n, in_str = [], 0, len(text), False
    while i < n:
        c = text[i]
        if in_str:
            out.append(c)
            if c == "\\" and i + 1 < n:
                out.append(text[i + 1]); i += 2; continue
            if c == '"':
                in_str = False
        elif c == '"':
            in_str = True
            out.append(c)
        elif text.startswith("//", i):
            while i < n and text[i] != "\n":
                i += 1
            continue
        elif text.startswith("/*", i):
            j = text.find("*/", i + 2)
            if j < 0:
                break
            i = j + 2
            continue
        else:
            out.append(c)
        i += 1
    return "".join(out)

def listed(cfg):
    names = []
    def walk(keys):
        for key in keys or []:
            if not isinstance(key, str):
                continue
            names.append(key)
            block = cfg.get(key)
            if isinstance(block, dict):
                walk(block.get("modules"))
    for side in ("modules-left", "modules-center", "modules-right"):
        walk(cfg.get(side))
    return names

path, want = sys.argv[1], int(sys.argv[2])
try:
    cfg = json.loads(strip_jsonc(open(path, encoding="utf-8").read()))
except (OSError, ValueError):
    sys.exit(1)
on = set(listed(cfg))
on_bar, off_bar = set(), set()
for key, block in cfg.items():
    if not isinstance(block, dict) or "signal" not in block:
        continue
    try:
        sig = int(block["signal"])
    except (TypeError, ValueError):
        sys.exit(1)
    if key in on:
        on_bar.add(sig)
    else:
        off_bar.add(sig)
if off_bar or want not in on_bar:
    sys.exit(1)
sys.exit(0)
PY
}

waybar_signal() {
  local n="${1:-}" pid
  local pids=()
  [[ "${n}" =~ ^[0-9]+$ ]] || return 0
  waybar_signal_allowed "${n}" || return 0
  mapfile -t pids < <(pgrep -x waybar || true)
  ((${#pids[@]})) || return 0
  for pid in "${pids[@]}"; do
    [[ -n "${pid}" ]] || continue
    waybar_signal_ready "${pid}" || continue
    kill -s "RTMIN+${n}" "${pid}" 2>/dev/null || true
  done
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  waybar_signal "${1:-}"
fi
