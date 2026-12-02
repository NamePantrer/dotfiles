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
| Audio | `sof-firmware`, `alsa-ucm-conf`, PipeWire (`-pulse`, `-alsa`, `-jack`), WirePlumber | ALC256 analog on the Rembrandt HDA controller (`05:00.6`, card `Generic_1`). DMIC is the separate ACP card. See below. |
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

### Fans and power (`msi-fan.sh` and the control-centre power tile)

The fan tile, the bar fan icon and the saved fan state all read `fan_mode` and
`cooler_boost`. The power tile is the only writer of `shift_mode`, and it also sets
the power profile.

| Power tile | `shift_mode` | power-profiles-daemon |
|---|---|---|
| saver | `eco` (or `comfort`) | power-saver |
| balanced | `comfort` | balanced |
| performance | `sport` (or `comfort`) | performance |
| max | `turbo` | performance |

The fan tile cycles `off` (if listed), `silent`, `auto`, `advanced` (if listed), then
Cooler Boost. It does not write `shift_mode`.

* **Bar**: the fan icon in the status pill (left click: next fan mode, right click: Cooler
  Boost, middle click: MControlCenter). Tooltip: fan mode, CPU/GPU fan %, RPM when a hwmon
  reports `fan*_input`, EC temperatures, Cooler Boost state.
* **Control centre** (`SUPER+N`): fan tile, power tile, Cooler Boost toggle.
* **Keys**: `SUPER+ALT+F` next fan mode, `SUPER+ALT+B` Cooler Boost.
* **No password**: `/etc/udev/rules.d/90-sakura-msi-ec.rules` gives the `wheel` group write
  access to `shift_mode`, `fan_mode` and `cooler_boost` when the platform device appears.
* **No msi-ec** (unsupported EC firmware): the bar module prints nothing (hidden), the two
  control-centre buttons are dropped when `sakura-theme init` renders the swaync config, and
  the keys only show a notification.
* GUI for everything else (fan curves, battery threshold, USB power share): MControlCenter.

### Keyboard backlight

The LED on this board is `msiacpi::kbd_backlight` (three steps, driven by msi-ec).
`brightnessctl` 0.5.1 `-m` prints `device,class,current,percent,max`, so the device name is
the first field. `kbd-backlight.sh` / `fn-actions.sh` use that, and fall back to
`msiacpi::kbd_backlight`. systemd-logind lets the
session change it; `systemd-backlight@leds:msiacpi::kbd_backlight` stores the level across
reboot. The Bravo 15 manual puts this on **Fn+PgUp / Fn+PgDn** (`XF86KbdBrightnessUp/Down`),
not on an F-key. `SUPER+ALT+K` toggles it. The control centre has a slider. Per-key RGB:
**OpenRGB** is optional and not installed.

## Speakers (ALC256)

Card `Generic_1` at `05:00.6` is the Realtek ALC256. PipeWire's default sink is
`alsa_output.pci-0000_05_00.6.HiFi__Speaker__sink`. Two mutes stack:

* the PipeWire sink mute, which WirePlumber saves;
* the ALSA **Master / Speaker / Headphone** playback switches. They come up `[off]`.
  The UCM HiFi boot sequence turns Speaker off, and a volume change does not clear a mute,
  so the speakers stay silent no matter where the slider sits.

`audio-route.sh` (started from the Hyprland autostart) unmutes that sink once on the first
login after this update, because the mute captured on this machine was that bug. It then
remembers the mute bit in `~/.local/state/sakura/speaker-muted` and, on every login and
whenever the card is reconfigured, sets the ALSA switches to match it. WirePlumber still
owns the volume. Headphone jack sense selects Speaker vs Headphone; `SAKURA_JACK=off`
forces the internal speakers if the jack is stuck reporting "plugged".

No `snd-hda-intel model=` quirk is shipped. The codec is already bound and the switches
explain the silence in the diagnostics; a wrong model breaks the jack. The NVIDIA HDA
device shares `snd_hda_intel`, so `power_save=0` is not set globally (it can keep the RTX
awake). If the speakers die only after the codec suspends, test
`echo 0 | sudo tee /sys/module/snd_hda_intel/parameters/power_save` and say so before
making it permanent.

Verify:

```bash
wpctl status                         # default sink is HiFi__Speaker, not MUTED
amixer -c Generic_1 sget Master      # [on]
amixer -c Generic_1 sget Speaker     # [on] with nothing in the jack
speaker-test -c 2 -t wav -l 1
```

Delete `~/.local/state/sakura/audio-migrated` and log in again to repeat the one-time unmute.

## Fn keys (MS-158N)

Input devices: `AT Translated Set 2 keyboard` and `MSI WMI hotkeys`. The in-tree `msi-wmi`
keymap sends brightness, volume and mute (`0xD0`–`0xD4` → `XF86MonBrightness*`,
`XF86AudioRaiseVolume`, `XF86AudioLowerVolume`, `XF86AudioMute`). It **drops** webcam
`0x57`, WLAN `0x5f`, Bluetooth `0x56` and touchpad `0x08` (`KE_IGNORE`), and any other
scancode is logged and discarded (`Unknown key pressed - 0xNN` in `dmesg`) with no evdev
event. Userspace cannot bind a key the kernel never emits. Hyprland still has the usual
`XF86*` binds (`fn-actions.sh`) so a combo that does arrive is handled, with a swayosd pill
where one fits (volume, brightness, keyboard light, mic, touchpad, webcam, airplane).

C7VE manual (same chassis generation), hotkey row. **Fn+Esc** toggles Fn lock; the LED on
Esc is on when F1–F12 are the hotkeys by themselves:

| Action | Manual | Keysym the bind expects |
|---|---|---|
| Mute | F1 | `XF86AudioMute` |
| Volume down / up | F2 / F3 | `XF86AudioLowerVolume` / `XF86AudioRaiseVolume` |
| Touchpad | next key (F4 on this row) | `XF86TouchpadToggle` (WMI 0x08 is dropped) |
| Microphone | next | `XF86AudioMicMute` (not in the WMI map; AT keyboard only) |
| Webcam | Fn+F6 in the English manual | `XF86WebCam` (WMI 0x57 is dropped). Toggles `/sys/devices/platform/msi-ec/webcam` |
| MSI Center | F7 on the older manual | `XF86Tools` → `mcontrolcenter` if that key arrives |
| Airplane | Fn+F10 | `XF86RFKill` (both radios) or `XF86WLAN` / `XF86Bluetooth` |
| Keyboard light | Fn+PgUp / Fn+PgDn | `XF86KbdBrightnessUp` / `Down` |
| Screen brightness | brightness keys | `XF86MonBrightnessUp` / `Down` (`amdgpu_bl1`) |

`platform::mute` and `platform::micmute` follow the speaker and microphone mute.
The webcam control-centre button does the same sysfs write. `webcam_block` is set with it
so the EC does not turn the camera back on by itself.

Confirm a combo before changing a keysym. Do not bind Page Up / Page Down: if Fn+PgUp
arrives as `Prior`, it is the real Page Up key and a bind would break it.

```bash
wev
# press the combo; the keysym is on the keysym line
sudo evtest
# choose "AT Translated Set 2 keyboard", then "MSI WMI hotkeys"
sudo dmesg -w | grep -i 'msi_wmi\|Unknown key'
```

Silence in `wev` plus `Unknown key pressed` in dmesg means the keymap dropped it. The bind
in `config/hypr/hyprland.lua` is already there for the symbol in the table; making a dropped
WMI code appear needs a kernel keymap change, not another Hyprland line.

## What survives a reboot

Runtime state (open windows, apps) is not restored. Settings are:

| Setting | Where it is stored | What we do |
|---|---|---|
| Wi-Fi radio | NetworkManager `NetworkManager.state` | `nmcli radio` writes it. install.sh does not unblock rfkill once a state file exists |
| Bluetooth power | systemd-rfkill | `AutoEnable=false` so bluez does not force it on; `sakura-bt-restore.service` powers the adapter only if it was left unblocked. blueman's `auto-power-on` is false |
| Volume, sink mute, mic mute | WirePlumber (`~/.local/state/wireplumber`) | `speaker-muted` is reapplied because UCM turns the ALSA switches off. See Speakers |
| Screen brightness | `systemd-backlight@backlight:amdgpu_bl1` | nothing else writes it at login |
| Keyboard backlight | `systemd-backlight@leds:msiacpi::kbd_backlight` | same |
| Power profile | power-profiles-daemon | fan restore does not overwrite it |
| Wallpaper and palette | `~/.local/state/sakura/wallpaper` (not `~/.cache`) | `sakura-theme restore` puts that picture back and reruns matugen if the palette does not match |
| Fan profile, Cooler Boost, webcam, touchpad, notification DND | `~/.local/state/sakura/settings` | saved when the toggle runs, and again on logout (`sakura-state.service`). Restored from autostart |

Verify: change one of each, `systemctl reboot`, and check it stuck. Bluetooth:
`rfkill list bluetooth` and `bluetoothctl show`. Wi-Fi: `nmcli radio wifi`. Brightness:
`brightnessctl -d amdgpu_bl1 get` and `brightnessctl -d 'msiacpi::kbd_backlight' get`.
Fans: `cat /sys/devices/platform/msi-ec/shift_mode`. DND: `swaync-client -D`.

## Wi-Fi prompt

The rofi theme's entry placeholder is the word Search, and that is the field the old
menu typed the password into (`-password` on rofi 2.1 does not replace it). The network
list is still rofi. The secret is a Gtk entry with visibility off (`wifi-ask.py`).

A security string containing `802.1X`, `EAP` or `Enterprise` opens identity + password,
defaulting to **PEAP + MSCHAPv2** (the usual university / eduroam shape). The expander
sets TTLS instead, an anonymous identity, a domain suffix match, and a CA file. An empty
CA uses the system store (`802-1x.system-ca-certs yes`). The connection is created with
`nmcli connection add` (or `modify` if that SSID was already saved) and then brought up.
WPA2/WPA3 personal still uses `nmcli device wifi connect` with the masked password.
Passwords are not written to the notification; a redacted error goes to
`~/.cache/sakura/wifi.log`.

## Control centre sliders and the music tile

The built-in swaync backlight widget writes the level and a file monitor immediately
pushes the previous value back into the scale, so the knob jumps home and the panel
flickers. The volume widget does the same when something calls `wpctl` or `amixer`
on every PipeWire event. The sliders are now the generic slider widget: it writes
on drag and reads only when the panel opens. `audio-route.sh` still fixes the ALC256
mute switches once at login and when the card itself reloads. A volume-only event
does not write the level back.

The music tile stays visible when `autohide` is false. `playerctld` (pulled in by
`playerctl`) registers a player with no track, so the note icon sat there with
nothing playing. Autohide is on, and `playerctld` is blacklisted. A real player
with metadata still shows.

The fan tile cycles off (only if the EC lists it) / silent / auto / boost. Boost
uses `fan-boost-spin.svg`. The power tile cycles saver / balanced / performance /
max. max writes `shift_mode=turbo`.

## Notifications

swaync is the daemon (it owns the notification bus). mako and dunst are removed by
install.sh, their autostart entries are hidden, and the user units are masked, so they
cannot start beside it.

Popups: normal 6 s, low 4 s, critical 10 s (critical used to be 0, which means "forever").
swaync pauses that timer while the pointer is on the popup. `notify-guard.py` is the
backstop: at most **4** popups, anything still visible a few seconds later is closed, and
a **Clear all** pill sits under the stack (one click runs `swaync-client -C`). The control
centre's Clear button is unchanged.

```bash
notify-send test "hello"
# it leaves by itself; a fifth one drops the oldest; Clear all dismisses the stack
```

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
