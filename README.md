# 桜 Sakura v2 - Hyprland dotfiles for Arch Linux

Pixel-art Japanese wallpapers, and **one colour family taken from the current wallpaper**
(matugen) for everything: bar, control centre, sliders, OSD, launcher, borders, kitty,
GTK/Qt, btop, lock and login screen. Built for an **MSI laptop with a Ryzen 6000-class CPU,
Radeon 680M iGPU (PCI 05:00.0) and RTX 4060 Laptop dGPU (PCI 01:00.0)**, Hyprland 0.57 (Lua config).

![desktop](docs/previews/desktop-01.jpg)

| Control centre (palette from wallpaper 02) | Login screen (ReGreet) |
|---|---|
| ![control centre](docs/previews/control-centre-02.jpg) | ![login](docs/previews/login-01.jpg) |

## Install

The repo must stay where you clone it: configs are **symlinked** into it.

```bash
# from GitHub (once the repo is pushed)
git clone https://github.com/NamePantrer/dotfiles ~/dotfiles
cd ~/dotfiles
./install.sh --dry-run      # preview: prints every command, changes nothing
./install.sh                # install (asks for your sudo password once)
systemctl reboot
```

From a USB stick / tarball instead of GitHub:

```bash
tar xzf /path/to/dotfiles-final.tar.gz -C ~ && cd ~/dotfiles-final
./install.sh --dry-run && ./install.sh
```

Run it as your normal user (sudo via `wheel`), with NetworkManager already online.
It is idempotent (re-run any time), backs up every file it replaces to
`~/.dotfiles-backup-<timestamp>/` (system files to `<file>.sakura-bak-<timestamp>`),
and logs everything to `~/dotfiles-install.log`.

| Option | Effect |
|---|---|
| `--dry-run` | print the plan, change nothing |
| `--skip-packages` | no pacman / yay / AUR / BlackArch; only configs, services, links |
| `--no-aur` | skip yay and AUR packages |
| `--no-msi` | skip the MSI EC driver + MControlCenter |
| `--no-blackarch` | do not add the BlackArch repo |
| `--no-security` | skip the security tool set |
| `BLACKARCH_SHA1=<sha1>` | override the pinned strap.sh checksum |

### What install.sh does (stages)

1. **Preflight** - not root, sudo, pacman, network, detects the iGPU/dGPU PCI addresses.
2. **Conflicts** - removes `pulseaudio`, `jack2`, `gnu-netcat`, `nvidia-open-dkms`, `tlp`, `tlp-rdw` if present.
3. **[multilib]** - enabled in `/etc/pacman.conf` (idempotent, backup kept).
4. **Packages** - `pacman -Syu --needed` with `packages/pacman.txt`, `multilib.txt`, `security.txt` in one transaction (live pacman progress).
5. **Graphics** - NVIDIA runtime PM, `/dev/dri/sakura-igpu|dgpu` names, Hyprland on the Radeon, `mkinitcpio -P`.
6. **Login screen** - greetd runs ReGreet inside `cage` on the iGPU (`/usr/local/bin/sakura-greeter`); old tuigreet / vtrgb files from v1 are retired; tty1 autologin and other display managers disabled.
7. **Quiet boot** - `quiet loglevel=3 ...` on the kernel command line (systemd-boot, GRUB or UKI cmdline), `kernel.printk = 3 3 3 3`, greetd output to the journal: no console text over the login screen.
8. **MSI fans + RAM info** - udev rule so the `wheel` group can switch msi-ec fan modes without a password; `sakura-hwinfo.service` caches `dmidecode -t 17` for the Hardware tab.
9. **yay**, **AUR** (`otf-departure-mono-nerd`, cursors, `msi-ec-dkms-git` + `mcontrolcenter-bin` on MSI), **BlackArch** (repo only, pinned SHA1).
10. **Groups & services** - NetworkManager, bluetooth, power-profiles-daemon, docker, nvidia-powerd, greetd, ...
11. **Dotfiles** - symlinks into `~/.config` and `~/.local/bin`, zsh as login shell.
12. **Wallpaper palette** - `sakura-theme init`: first matugen run, pixel-art avatar for the fetch greeting, 30-minute wallpaper rotation timer.

## What's inside

| Area | Tool | Notes |
|---|---|---|
| Compositor | Hyprland 0.57 (`config/hypr/hyprland.lua`) | renders on the Radeon; RTX sleeps (D3cold) until `prime-run` |
| Palette | matugen 4 (`config/matugen`) | `sakura-theme set/next/random/pick` re-colours every app from the wallpaper |
| Wallpapers | awww (ex swww) | 24 pixel-art scenes, 1920x1080, picker (`SUPER+SHIFT+W`), rotation timer ([details](docs/WALLPAPERS.md)) |
| Bar | waybar | end4-style pills, Material Symbols (thin), one network icon, MSI fan profile module |
| Control centre | swaync | Wi-Fi / Bluetooth / mic / fan profile / Cooler Boost / power profile / wallpaper / lock, volume, screen and keyboard backlight sliders, notifications |
| OSD | swayosd | volume / brightness / caps lock pill |
| Launcher / menus | rofi 2 (Wayland) | apps, wallpaper grid, power menu, Wi-Fi, clipboard, keybind cheat sheet |
| Desktop clock | `sakura-clock` (GTK3 layer-shell) | DepartureMono pixel clock on the wallpaper layer (below windows, click-through); stays in one safe zone and slides to a new one only when the wallpaper changes |
| Terminal | kitty + fastfetch | greeting with a 64x64 pixel-art version of the GitHub avatar in six colours of the current matugen palette (rebuilt on every wallpaper change), shown sharp through the kitty graphics protocol; half-block fallback elsewhere (interactive shells only) |
| Lock / idle | hyprlock, hypridle | same "pixel shrine" design as the login screen |
| Login | greetd + ReGreet (cage) | wallpaper + palette of the last desktop session |
| Monitor | kitty session `sakura-monitor` | tabs **Resources** (btop), **GPUs** (load graphs), **Hardware** (`sakura-sysinfo` cards) |
| MSI | msi-ec + MControlCenter | fan profile / Cooler Boost from bar, control centre and keys; keyboard backlight slider and keys |
| Shell / editor | zsh, starship, fzf, zoxide, eza, bat, Neovim | |

### Sakura Monitor

`SUPER+M`, or a click on CPU / temperature / memory in waybar, opens (or focuses) one
floating kitty window (62% x 72% of the screen, never smaller than 900x560) with three tabs:

* **Resources** - btop with only CPU, memory and processes (fits any window size)
* **GPUs** - one card per GPU with a load graph; the RTX is shown asleep and is never woken by the tab (`n` opens nvtop)
* **Hardware** - tidy cards in one or two columns: system, CPU, both GPUs, memory modules, storage, display, network, audio, battery health, MSI EC cooling

Switch tabs with `ctrl+shift+←/→` or `alt+1/2/3`.

### GPU modes

* Default: Hyprland opens only the Radeon (`AQ_DRM_DEVICES=/dev/dri/sakura-igpu`), so the RTX can power off.
* External monitor on an NVIDIA-wired port: `~/.config/hypr/scripts/gpu-mode.sh hybrid`, log out and in.
* Games / CUDA on the RTX: `prime-run <app>`; in Steam set launch options to `prime-run %command%`.

## Keybinds

Full list: [docs/KEYBINDS.md](docs/KEYBINDS.md) (`SUPER+F1` on screen). Every bind holds SUPER,
except media/XF86 keys and `Print`, so nothing can fire while you type (checked by
`scripts/check-keybind-conflicts.py`). Most used:

| Keys | Action |
|---|---|
| `SUPER+Return` | kitty |
| `SUPER+Space` | app launcher |
| `SUPER+E` / `SUPER+B` | Thunar / Firefox |
| `SUPER+M` | Sakura Monitor |
| `SUPER+N` | control centre |
| `SUPER+SHIFT+W` / `SUPER+ALT+W` | wallpaper picker / next wallpaper |
| `SUPER+ALT+F` / `SUPER+ALT+B` / `SUPER+ALT+K` | fan profile / Cooler Boost / keyboard light |
| `SUPER+V` | clipboard history |
| `SUPER+Q` | close window |
| `SUPER+1..0` / `SUPER+SHIFT+1..0` | workspace / move window |
| `SUPER+minus` / `SUPER+equal` (+`SHIFT` for height) | resize the focused window |
| `SUPER+L` / `SUPER+Escape` | lock / power menu |
| `Print` / `SUPER+ALT+Print` | area screenshot / screenshot + satty |
| `ALT+SHIFT` | US / RU layout |

## This laptop (MSI Bravo 15 C7VF)

After pulling, run `./install.sh` and reboot so the system pieces land: Bluetooth
`AutoEnable=false`, the rfkill restore service, msi-ec udev rules (webcam + mute LEDs),
and removal of mako/dunst. Configs are symlinks, so the Hyprland session picks the rest
up at the next login. Detail and the exact check for each item: [docs/HARDWARE.md](docs/HARDWARE.md).

* **Speakers.** ALC256 Master/Speaker/Headphone switches were coming up muted, and the
  PipeWire sink stayed muted when the volume moved. The first login unmutes once; mute
  after that is remembered, and the switches are put back after every boot.
* **Fn keys.** Volume, brightness, keyboard light (Fn+PgUp/PgDn), mic, touchpad, webcam,
  airplane and MSI Center are bound to the `XF86*` symbols those keys emit, with a swayosd
  pill. `wev` shows the symbol. Combos the `msi-wmi` driver drops (webcam `0x57`, WLAN
  `0x5f`, Bluetooth `0x56`, touchpad `0x08`) never reach Hyprland; the manual mapping and
  the `dmesg` check are in the hardware notes.
* **Settings.** Wi-Fi radio, Bluetooth, volume and mute, both backlights, the power
  profile and the current wallpaper already have a system store and are left there.
  Webcam, fan profile, Cooler Boost, touchpad and notification Do Not Disturb are saved
  on change and again on logout, then restored at login. Open apps are not restored.
* **Wi-Fi.** The password is a masked Gtk field, not the rofi Search box. Enterprise
  (802.1X) asks for identity and password, PEAP+MSCHAPv2 by default, with optional
  anonymous identity, domain and CA.
* **Notifications.** swaync only. Popups time out (critical included), at most four at
  once, and a Clear all pill sits under the stack.
* **Idle.** Dim and keyboard light at 30 min, lock at 31 min, screen off at 31.5 min,
  suspend on battery at 60 min.

## Troubleshooting

* **No wallpaper / no desktop clock after login**: see `~/.cache/sakura/autostart.log`
  and `~/.cache/sakura/clock.log`. `sakura-theme restore` re-applies the current
  wallpaper and palette; `sakura-theme next` switches to the next one.
* **No fetch greeting in kitty**: `fastfetch` alone shows config errors;
  `~/.cache/sakura/fastfetch.err` keeps the last one.

## Repo layout

```
install.sh                 installer
config/                    -> ~/.config (hypr, waybar, swaync, swayosd, rofi, matugen, kitty, fastfetch, btop, gtk, qt, nvim, satty, starship)
config/sakura/fallback/    palette files used before matugen has run once
home/                      -> ~ (.zshrc, .zprofile, .local/bin/sakura-*)
system/                    -> /etc and /usr/local/bin (greetd + ReGreet, quiet console, udev, systemd units)
packages/                  package lists (pacman, multilib, security, aur, aur-msi, remove-conflicts)
scripts/verify.sh          all checks (shellcheck, luac, hypr-lint, keybinds, JSON/TOML, palette, wallpapers, packages, language)
scripts/hypr-lint.lua      validates hyprland.lua against the Hyprland 0.57 wiki (scripts/wiki-0.57)
docs/                      KEYBINDS.md, HARDWARE.md, VERIFY-REPORT.md, WALLPAPERS.md, previews/
```

## Checks

```bash
scripts/verify.sh            # needs shellcheck, lua5.4, python3; ~2 min with the online package check
scripts/verify.sh --offline  # skip archlinux.org / AUR queries
```

Latest results: [docs/VERIFY-REPORT.md](docs/VERIFY-REPORT.md). Hardware notes and known
risks: [docs/HARDWARE.md](docs/HARDWARE.md).
