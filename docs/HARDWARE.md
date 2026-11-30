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
| Power | `power-profiles-daemon` (not tlp), `nvidia-powerd` | power profile button in the control centre (`SUPER+N`); the MSI fan profile switches it too |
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
* `sakura-sysinfo` (Hardware / GPUs tabs) only reads `power/runtime_status` from sysfs for the RTX.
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

### Fan profile and Cooler Boost (`config/hypr/scripts/msi-fan.sh`)

| Profile | `shift_mode` | `fan_mode` | power-profiles-daemon |
|---|---|---|---|
| silent | `eco` (or `comfort`) | `silent` (or `auto`) | power-saver |
| balanced | `comfort` | `auto` | balanced |
| performance | `sport` / `turbo` | `auto` (or `advanced`) | performance |

Only values listed in `available_shift_modes` / `available_fan_modes` are written, so models
with fewer modes still work. Cooler Boost writes `cooler_boost` on/off.

* **Bar**: the fan icon in the status pill (left click: next profile, right click: Cooler
  Boost, middle click: MControlCenter). Tooltip: profile, CPU/GPU fan %, RPM when a hwmon
  reports `fan*_input`, EC temperatures, Cooler Boost state.
* **Control centre** (`SUPER+N`): fan profile button + Cooler Boost toggle.
* **Keys**: `SUPER+ALT+F` next profile, `SUPER+ALT+B` Cooler Boost.
* **No password**: `/etc/udev/rules.d/90-sakura-msi-ec.rules` gives the `wheel` group write
  access to `shift_mode`, `fan_mode` and `cooler_boost` when the platform device appears.
* **No msi-ec** (unsupported EC firmware): the bar module prints nothing (hidden), the two
  control-centre buttons are dropped when `sakura-theme init` renders the swaync config, and
  the keys only show a notification.
* GUI for everything else (fan curves, battery threshold, USB power share): MControlCenter.

### Keyboard backlight

`kbd-backlight.sh` finds the first `*kbd_backlight` LED (`msi::kbd_backlight` on MSI) through
`brightnessctl`, which goes through systemd-logind (no root, no udev rule). Fn keys
(`XF86KbdBrightnessUp/Down`, `XF86KbdLightOnOff`) and `SUPER+ALT+K` (on/off) show the level as
a notification; the control centre has a slider for it. Per-key RGB models: **OpenRGB**
(`openrgb` in extra) is optional and not installed by default.

## Login screen

greetd on VT1 starts `/usr/local/bin/sakura-greeter`: **ReGreet** (GTK4) inside the `cage`
kiosk compositor, on the Radeon only (`WLR_DRM_DEVICES=/dev/dri/sakura-igpu`, the RTX stays
asleep). It is a graphical surface, so kernel or systemd messages can no longer be printed
over it; on top of that the install adds `quiet loglevel=3 systemd.show_status=auto
rd.udev.log_level=3 vt.global_cursor_default=0` to the kernel command line,
`kernel.printk = 3 3 3 3`, and sends greetd's own output to the journal.

The wallpaper and colours follow the desktop: `sakura-theme` copies the current wallpaper and
the matugen-generated `regreet.css` to `/var/lib/sakura-greeter/` (owned by you, readable by
the greeter user). The wallpaper is drawn by the CSS (`background-image`), not by ReGreet's
image loader, so the optional glycin loaders are not needed. If cage or ReGreet is missing
the script falls back to tuigreet on a cleared console.

## Known risks

* **ffuf** in the AUR is flagged out-of-date; if it fails to build, install.sh takes it from
  BlackArch.
* **msi-ec**: support depends on this laptop's exact EC firmware; check `fw_version` above.
* **nvidia-powerd** only works on boards with Dynamic Boost; elsewhere the unit may show as failed (harmless: `sudo systemctl disable nvidia-powerd`).
* **BlackArch strap.sh** SHA1 is pinned; when BlackArch updates the script, install.sh skips
  the repo with a warning (re-run with `BLACKARCH_SHA1=<new value from blackarch.org/downloads.html>`).
  strap.sh asks interactively before running `pacman -Su`.
* **Wallpapers** are 1920x1080 pixel art (the panel's native size); on a larger external
  screen awww scales them with nearest-neighbour filtering, so pixels stay sharp but large.
* **Kernel command line**: install.sh edits `/etc/kernel/cmdline`, systemd-boot entries or
  `/etc/default/grub` (backups kept) and regenerates the GRUB config / UKI; check
  `cat /proc/cmdline` after the first reboot.
* **msi-ec sysfs permissions** are applied by udev when the module binds; if the module loads
  before the rule exists (first boot after install), run `sudo udevadm trigger -s platform`
  or reboot.
* **DepartureMono** (clock, lock and login screen font) comes from the AUR
  (`otf-departure-mono-nerd`); without it the clock falls back to Terminess Nerd Font.
* Removing the `kms` hook is the Arch wiki recommendation for NVIDIA; the original file is
  kept as `/etc/mkinitcpio.conf.sakura-bak`.
