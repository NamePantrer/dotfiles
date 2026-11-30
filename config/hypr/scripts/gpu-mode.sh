#!/usr/bin/env bash
# Display GPU mode:
#   igpu   - Hyprland only uses the Radeon 680M, the RTX sleeps (default, battery)
#   hybrid - Hyprland also opens the RTX 4060: needed for an external monitor
#            on a port wired to NVIDIA (the RTX then stays awake)
#   status - current mode and dGPU power state
set -euo pipefail
marker="${HOME}/.config/hypr/.use-dgpu-outputs"
case "${1:-status}" in
  igpu)   rm -f "${marker}"; echo "Mode: igpu. Log out and back in to apply." ;;
  hybrid) touch "${marker}"; echo "Mode: hybrid. Log out and back in to apply." ;;
  status)
    if [[ -e "${marker}" ]]; then echo "Mode: hybrid"; else echo "Mode: igpu"; fi
    echo "AQ_DRM_DEVICES=${AQ_DRM_DEVICES:-<unset>}"
    for dev in /dev/dri/sakura-igpu /dev/dri/sakura-dgpu; do
      printf '%-24s -> %s\n' "${dev}" "$(readlink -f "${dev}" 2>/dev/null || echo 'missing')"
    done
    st="/sys/bus/pci/devices/0000:01:00.0/power/runtime_status"
    [[ -r "${st}" ]] && echo "RTX 4060 runtime_status: $(cat "${st}") (suspended = powered off)"
    ;;
  *) echo "usage: $0 [igpu|hybrid|status]" >&2; exit 1 ;;
esac
