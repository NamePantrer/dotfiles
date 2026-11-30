# Verification report

Run on 2026-11-30 (build box, not the laptop) with `scripts/verify.sh` plus the manual
checks listed at the end. Result: **all PASS**.

## scripts/verify.sh

| Check | Result |
|---|---|
| `bash -n` / `sh -n` + `shellcheck -x` on 13 scripts (install.sh, verify.sh, sakura-sysinfo, hypr + waybar scripts) | PASS, no findings |
| `zsh -n` on `.zshrc`, `.zprofile` | PASS |
| `luac -p` on `hyprland.lua`, `nvim/init.lua`, `hypr-lint.lua` | PASS |
| `hypr-lint.lua`: every `hl.config` option, `hl.dsp.*` dispatcher, animation leaf, curve, window/layer rule key, bind flag, gesture key and submap exit checked against the Hyprland **0.57.0** wiki lists in `scripts/wiki-0.57/` | PASS (101 binds) |
| Keybind conflicts (`scripts/check-keybind-conflicts.py`, 107 entries: 101 Hyprland + XKB Alt+Shift + 5 Sakura Monitor kitty keys) | PASS: no duplicates, nothing on Alt+Shift, no stolen Ctrl / Ctrl+Shift app shortcuts, `alt+1/2/3` and `ctrl+shift+left/right` reach kitty, `SUPER+ALT+Print` = satty and `SUPER+M` = monitor present |
| JSON: waybar `config.jsonc`, fastfetch `config.jsonc`, `keybinds.json` | PASS |
| TOML: starship, satty, greetd, tuigreet | PASS |
| waybar: 15 modules all configured; cpu/memory -> `monitor.sh 1`, dGPU -> `monitor.sh 2`, temperature -> `monitor.sh 3`; temperature bound to k10temp `0000:00:18.3` / `temp1_input` | PASS |
| hyprlock / hypridle / hyprpaper: every key appears on the matching wiki page; hyprpaper uses the 0.8 `wallpaper {}` block (no `preload`) | PASS |
| Sakura Monitor: tabs Resources / GPUs / Hardware match between `monitor.session` and `monitor.sh`; window rule for `sakura-monitor` exists | PASS |
| No Cyrillic in any text file | PASS |
| Packages: 153 official names via `archlinux.org/packages/search/json` (core/extra/multilib), 6 AUR names via AUR RPC v5 | PASS (ffuf is flagged out-of-date in the AUR) |
| Package conflicts inside the planned set of 159 (conflicts vs names + provides) | PASS: 0 pairs |

## Manual checks

| Check | Result |
|---|---|
| tuigreet **0.11.2** (same version as Arch `greetd-tuigreet`) built from source and run with `--mock --config system/etc/tuigreet/config.toml` + the greetd CLI flags | config parsed (`--dump-config` shows the Sakura theme), greeter renders with title, greeting, clock and ANSI colors 1/5/6/8/13 on 0 |
| fastfetch config vs the official JSON schema | 0 errors |
| starship config vs the official JSON schema | 0 errors |
| `install.sh --dry-run` with a scratch `$HOME` | runs through all 11 stages, changes nothing |
| `sakura-sysinfo` once-mode on the build box | runs; sections without matching hardware stay empty |
| BlackArch `strap.sh` SHA1 `d338a4bb95d9e09f97508da68ac9e17d963b85f6` | matches blackarch.org/downloads.html and the downloaded file |
| Removed from the official repos: `iptables-nft` (now `iptables`), `gnu-netcat` | not used; `openbsd-netcat` installed instead |

## Not verifiable on the build box

Live Hyprland / waybar / kitty rendering, the NVIDIA driver, runtime D3 and msi-ec need the
laptop. After the first boot:

```bash
hyprctl configerrors                                        # expect nothing
cat /sys/bus/pci/devices/0000:01:00.0/power/runtime_status  # expect: suspended
~/.config/hypr/scripts/gpu-mode.sh status
ls /sys/devices/platform/msi-ec/ && sensors
```
