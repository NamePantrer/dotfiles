# 桜 Sakura - Hyprland dotfiles for Arch Linux

Rosé Pine + petal pink, rounded corners, soft fade/pop animations and one floating
"pill" waybar. Built for an **MSI laptop with a Ryzen 6000-class CPU, Radeon 680M iGPU
(PCI 05:00.0) and RTX 4060 Laptop dGPU (PCI 01:00.0)**, MT7921K Wi-Fi, RTL8111 Ethernet.

![preview](docs/preview-sakura.png)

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
2. **Conflicts** - removes `pulseaudio`, `jack2`, `gnu-netcat`, `nvidia-open-dkms`, `tlp`, `tlp-rdw` if present (their replacements come next).
3. **[multilib]** - enabled in `/etc/pacman.conf` (idempotent, backup kept).
4. **Packages** - `pacman -Syu --needed` with `packages/pacman.txt`, `multilib.txt`, `security.txt` in one transaction.
5. **Graphics** - `/etc/modprobe.d/nvidia.conf` (`nvidia_drm modeset=1 fbdev=1`, `NVreg_DynamicPowerManagement=0x03`), NVIDIA runtime-PM udev rules, `/dev/dri/sakura-igpu|dgpu` udev names for `AQ_DRM_DEVICES`, mkinitcpio: `kms` hook out, `amdgpu` in MODULES, `mkinitcpio -P`.
6. **Login** - greetd + tuigreet (Sakura colors via `setvtrgb`), tty1 autologin and other display managers disabled. `~/.zprofile` no longer starts Hyprland.
7. **yay** - built from the AUR.
8. **AUR** - `ffuf`, `burpsuite`, `rose-pine-cursor`, `rose-pine-hyprcursor`; on MSI also `msi-ec-dkms-git` + `mcontrolcenter-bin`. Failures are logged, not fatal.
9. **BlackArch** - official `strap.sh`, only if its SHA1 matches the pinned value; adds the repo only (no tool groups). Falls back to `blackarch/ffuf` / `blackarch/burpsuite` if the AUR build failed.
10. **Groups & services** - you join `wireshark` and `docker`; enables NetworkManager, bluetooth, power-profiles-daemon, docker, nvidia-powerd, nvidia-persistenced, greetd; `sensors-detect --auto`.
11. **Dotfiles** - symlinks into `~/.config`, zsh as login shell.

## What's inside

| Area | Tool | Notes |
|---|---|---|
| Compositor | Hyprland 0.57 (`config/hypr/hyprland.lua`, Lua config) | renders on the Radeon; RTX sleeps (D3cold) until `prime-run` |
| Bar | waybar | kanji workspaces, CPU / Tctl / RAM / dGPU state; clicks open the Sakura Monitor |
| Launcher | wofi | `SUPER+Space` |
| Terminal | kitty | BlexMono Nerd Font, rounded powerline tabs |
| Notifications | mako | |
| Lock / idle | hyprlock, hypridle | dim 2.5 min, lock 5 min, screen off 5.5 min, suspend 30 min (battery only) |
| Wallpaper | hyprpaper 0.8 | 5 sakura photos, random every 15 min ([credits](docs/WALLPAPERS.md)) |
| Login | greetd + tuigreet | Sakura palette on the console |
| Screenshots | grim + slurp + satty | `Print`, `SUPER+ALT+Print` opens the satty editor |
| Monitor | kitty session `sakura-monitor` | tabs **Resources** (btop), **GPUs** (status, nvtop on demand), **Hardware** (`sakura-sysinfo`) |
| Theming | adw-gtk3-dark + Sakura accents, qt5ct/qt6ct, Papirus-Dark, BreezeX-RosePine cursor, rose-pine-hyprcursor | |
| Shell | zsh, starship, fzf, zoxide, eza, bat | |
| Editor | Neovim + lazy.nvim | rose-pine (petal accent), lualine, telescope, treesitter, gitsigns, which-key, autopairs |
| Also themed | btop, fastfetch | |

### Sakura Monitor

`SUPER+M`, or a click on CPU / temperature / memory / dGPU in waybar, opens (or focuses)
one floating, centered 70% kitty window with three tabs:

* **Resources** - btop (Sakura theme, Radeon GPU panel)
* **GPUs** - live iGPU stats and RTX power state from sysfs; press `n` for nvtop (wakes the RTX)
* **Hardware** - `sakura-sysinfo --watch`: CPU, temperatures, GPUs, battery health, MSI EC fans, disks, network, lm_sensors

Switch tabs with `ctrl+shift+←/→` or `alt+1/2/3`.

### GPU modes

* Default: Hyprland opens only the Radeon (`AQ_DRM_DEVICES=/dev/dri/sakura-igpu`), so the RTX can power off.
* External monitor on an NVIDIA-wired port: `~/.config/hypr/scripts/gpu-mode.sh hybrid`, log out and in.
* Games / CUDA on the RTX: `prime-run <app>`; in Steam set launch options to `prime-run %command%`.

## Keybinds

Full list: [docs/KEYBINDS.md](docs/KEYBINDS.md) (`SUPER+F1` on screen). Most used:

| Keys | Action |
|---|---|
| `SUPER+Return` | kitty |
| `SUPER+Space` | app launcher |
| `SUPER+E` / `SUPER+B` | Thunar / Firefox |
| `SUPER+M` | Sakura Monitor |
| `SUPER+V` | clipboard history |
| `SUPER+Q` | close window |
| `SUPER+1..0` / `SUPER+SHIFT+1..0` | workspace / move window |
| `SUPER+R` | resize mode (arrows / hjkl, `Esc` to leave) |
| `SUPER+L` / `SUPER+Escape` | lock / power menu |
| `Print` / `SUPER+ALT+Print` | area screenshot / screenshot + satty |
| `ALT+SHIFT` | US / RU layout |

## Repo layout

```
install.sh                 installer
config/                    -> ~/.config (hypr, waybar, wofi, kitty, mako, nvim, btop, fastfetch, gtk, qt, satty, starship)
home/                      -> ~ (.zshrc, .zprofile, .local/bin/sakura-sysinfo)
system/etc/                -> /etc (greetd, tuigreet, modprobe.d, udev, systemd drop-in)
packages/                  package lists (pacman, multilib, security, aur, aur-msi, remove-conflicts)
scripts/verify.sh          all checks (shellcheck, luac, hypr-lint, keybinds, JSON/TOML, packages, language)
scripts/hypr-lint.lua      validates hyprland.lua against the Hyprland 0.57 wiki (scripts/wiki-0.57)
docs/                      KEYBINDS.md, HARDWARE.md, VERIFY-REPORT.md, WALLPAPERS.md
```

## Checks

```bash
scripts/verify.sh            # needs shellcheck, lua5.4, python3; ~2 min with the online package check
scripts/verify.sh --offline  # skip archlinux.org / AUR queries
```

Latest results: [docs/VERIFY-REPORT.md](docs/VERIFY-REPORT.md). Hardware notes and known
risks: [docs/HARDWARE.md](docs/HARDWARE.md).
