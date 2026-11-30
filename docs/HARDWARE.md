# Hardware notes

Target: MSI laptop, AMD Ryzen 6000-class (Rembrandt) CPU, Radeon 680M iGPU at
`0000:05:00.0`, GeForce RTX 4060 Laptop at `0000:01:00.0`, MediaTek MT7921K Wi-Fi,
Realtek RTL8111 Ethernet. Stock `linux` kernel + `linux-headers`.

## Drivers and firmware

| Part | Packages | Notes |
|---|---|---|
| CPU | `amd-ucode` | microcode loaded by the boot loader / initramfs automatically |
| Radeon 680M | `mesa`, `vulkan-radeon`, `lib32-*`, `libva-utils` | renders Hyprland; VA-API via radeonsi |
| RTX 4060 | `nvidia-open`, `nvidia-utils`, `lib32-nvidia-utils`, `nvidia-settings`, `nvidia-prime`, `opencl-nvidia` | PRIME render offload with `prime-run` |
| Wi-Fi / BT | `linux-firmware`, `bluez`, `bluez-utils`, `blueman` | MT7921K uses the in-kernel `mt7921e` driver |
| Audio | `sof-firmware`, PipeWire (`-pulse`, `-alsa`, `-jack`), WirePlumber | |
| Power | `power-profiles-daemon` (not tlp), `nvidia-powerd` | click the power-profile icon in waybar to cycle profiles |
| Sensors | `lm_sensors` (`sensors-detect --auto`), `nvtop`, `rocm-smi-lib` (btop AMD GPU panel) | |

## NVIDIA power management

* `/etc/modprobe.d/nvidia.conf`: `nvidia_drm modeset=1 fbdev=1` (already the Arch default,
  kept explicit) and `NVreg_DynamicPowerManagement=0x03` (fine-grained runtime D3).
* `/etc/udev/rules.d/80-nvidia-pm.rules`: `power/control=auto` for the NVIDIA VGA, audio,
  USB and UCSI functions (NVIDIA README, RTD3 chapter).
* `nvidia-persistenced` is enabled; the Arch unit runs it with `--no-persistence-mode`, which
  keeps driver state without blocking D3 (Arch wiki, PRIME / RTD3).
* nvidia is **not** loaded from the initramfs (keeps suspend/hibernate reliable). The `kms`
  mkinitcpio hook is removed so nouveau never loads early; `amdgpu` is in `MODULES` instead.
* Check: `cat /sys/bus/pci/devices/0000:01:00.0/power/runtime_status` should say `suspended`
  when nothing uses the RTX. `lsof +c0 /dev/nvidia*` shows who keeps it awake.

## Hyprland on the Radeon (AQ_DRM_DEVICES)

`/dev/dri/by-path/...` names contain `:`, which `AQ_DRM_DEVICES` uses as its separator, so
`61-sakura-gpu.rules` creates `/dev/dri/sakura-igpu` and `/dev/dri/sakura-dgpu` from the PCI
addresses (install.sh rewrites them if this machine differs). `hyprland.lua` sets
`AQ_DRM_DEVICES=/dev/dri/sakura-igpu` by default, and adds the dGPU when
`~/.config/hypr/.use-dgpu-outputs` exists (`gpu-mode.sh hybrid`), e.g. for an HDMI port wired
to the RTX. If the iGPU node is missing, Hyprland falls back to its own GPU choice.

## Temperatures without waking the RTX

* waybar temperature: `hwmon-path-abs = /sys/devices/pci0000:00/0000:00:18.3/hwmon`,
  `input-filename = temp1_input` (k10temp Tctl), stable across boots.
* waybar dGPU module and `sakura-sysinfo` only read `power/runtime_status` from sysfs.
* btop shows only the Radeon by default: its NVIDIA panel uses NVML, which wakes the RTX.
  The GPUs tab starts nvtop only on request (`n`), or right away if the RTX is already awake.

## MSI EC (fans, cooler boost, shift mode)

`msi-ec-dkms-git` (BeardOverflow/msi-ec) + `mcontrolcenter-bin` are installed only when
`/sys/class/dmi/id/sys_vendor` says Micro-Star. msi-ec supports Rembrandt-R MSI models with
the 680M + RTX 4060 (e.g. Bravo 15 C7V* EC `158NIMS1.x`, Bravo 17 C7VE `17LNIMS1.1`,
Alpha 17 C7VF/C7VG `17KKIMS1.1`); the module refuses to load on unknown EC firmware, so it is
harmless elsewhere. After reboot:

```bash
ls /sys/devices/platform/msi-ec/            # present = supported
cat /sys/devices/platform/msi-ec/fw_version
```

MControlCenter also relies on `ec_sys write_support=1` (its package configures that).

## Login screen

greetd on VT1 with tuigreet. The Linux console only has 16 colors, so tuigreet uses ANSI
names and `/etc/greetd/sakura.vtrgb` (loaded by a `greetd.service` drop-in through
`setvtrgb`) remaps those 16 slots to the Sakura palette. Text is Latin-1 only because the
console font has no CJK glyphs. tuigreet remembers the last user and session in
`/var/cache/tuigreet`.

## Known risks

* **ffuf** in the AUR is flagged out-of-date; if it fails to build, install.sh takes it from
  BlackArch.
* **msi-ec**: support depends on this laptop's exact EC firmware; check `fw_version` above.
* **nvidia-powerd** only works on boards with Dynamic Boost; elsewhere the unit may show as failed (harmless: `sudo systemctl disable nvidia-powerd`).
* **BlackArch strap.sh** SHA1 is pinned; when BlackArch updates the script, install.sh skips
  the repo with a warning (re-run with `BLACKARCH_SHA1=<new value from blackarch.org/downloads.html>`).
  strap.sh asks interactively before running `pacman -Su`.
* **Wallpapers** are downscaled to 3840 px wide to keep the repo small.
* Removing the `kms` hook is the Arch wiki recommendation for NVIDIA; the original file is
  kept as `/etc/mkinitcpio.conf.sakura-bak`.
