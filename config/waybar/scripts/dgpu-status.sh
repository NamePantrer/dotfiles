#!/bin/sh
# RTX 4060 status for waybar WITHOUT waking the card: sysfs runtime PM only
# (nvidia-smi / NVML wake the dGPU, so they are not used here).
dev="/sys/bus/pci/devices/0000:01:00.0"
if [ ! -r "$dev/power/runtime_status" ]; then
  # the PCI address may differ: look for an NVIDIA VGA/3D controller
  for d in /sys/bus/pci/devices/*; do
    if [ "$(cat "$d/vendor" 2>/dev/null)" = "0x10de" ] && \
       case "$(cat "$d/class" 2>/dev/null)" in 0x0300*|0x0302*) true ;; *) false ;; esac; then
      dev="$d"; break
    fi
  done
fi
st="$(cat "$dev/power/runtime_status" 2>/dev/null || echo missing)"
case "$st" in
  suspended) printf '{"text":"󰾲","class":"suspended","tooltip":"RTX 4060: suspended (D3cold)\\nclick: GPUs tab"}\n' ;;
  active)    printf '{"text":"󰾲 on","class":"active","tooltip":"RTX 4060: active\\nwho uses it: lsof +c0 /dev/nvidia*\\nclick: GPUs tab"}\n' ;;
  missing)   printf '{"text":"","class":"missing","tooltip":"dGPU not found"}\n' ;;
  *)         printf '{"text":"󰾲 %s","class":"active","tooltip":"RTX 4060: %s"}\n' "$st" "$st" ;;
esac
