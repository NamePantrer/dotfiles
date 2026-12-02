# Verification report (v2)

Run on 2026-12-02 on the build box (not the laptop) with `scripts/verify.sh --offline`
and `scripts/check-packages.py`. Result: **all PASS**. The laptop checks (sound, Fn
keys, Bluetooth across a reboot, the Wi-Fi dialog, notification timeouts) still have
to be done on the Bravo 15; see docs/HARDWARE.md.

## scripts/verify.sh

| Check | Result |
|---|---|
| `bash -n` / `sh -n` + `shellcheck -x` on 26 scripts (install.sh, verify.sh, hypr / waybar scripts, sakura-* helpers, audio/Fn/Wi-Fi/state, sakura-bt-restore) | PASS, no findings |
| `zsh -n` on `.zshrc`, `.zprofile`; `py_compile` on sakura-clock, sakura-sysinfo, sakura-zones, sakura-avatar | PASS |
| `luac -p` on `hyprland.lua`, `nvim/init.lua`, `hypr-lint.lua` | PASS |
| `hypr-lint.lua`: every option, `hl.dsp.*` dispatcher, animation, window/layer rule key and bind flag exists in the Hyprland **0.57.0** wiki (`scripts/wiki-0.57/`) | PASS (111 binds) |
| Keybind check (`scripts/check-keybind-conflicts.py`, 117 entries: 111 Hyprland + XKB Alt+Shift + 5 Sakura Monitor kitty keys) | PASS: no duplicates, nothing on Alt+Shift, no stolen Ctrl / Ctrl+Shift app shortcuts, **every bind uses SUPER** (only XF86 keys and Print may skip it), **no submaps**, **no zoom binds** |
| Negative test of the keybind rules (a JSON with a resize submap on bare `H` and `CTRL+Equal` cursor zoom) | FAIL as expected, all three rules fire |
| No `define_submap` in `hyprland.lua` | PASS |
| Browsers on native Wayland: `MOZ_ENABLE_WAYLAND=1`, `ELECTRON_OZONE_PLATFORM_HINT`, `chromium-flags.conf` / `electron-flags.conf` with `--ozone-platform-hint=auto` | PASS |
| JSON (waybar, fastfetch, keybinds.json, swaync template, wallpaper zones) and TOML (starship, satty, matugen, swayosd, greetd, regreet) parse | PASS |
| waybar: 9 modules configured, exactly one network indicator, MSI fan module hidden without msi-ec, temperature = k10temp Tctl | PASS |
| hyprlock / hypridle: every key appears on the matching wiki page; hyprlock sources the matugen palette | PASS |
| 14 matugen templates present, wired into `sakura-theme`, fallback palette shipped, generated files gitignored | PASS |
| waybar / swaync / swayosd / rofi styles use palette colour names only (no hard-coded hex) | PASS |
| Wallpapers 01-24: 1920x1080, 4x4 pixel grid, at most 64 colours, clock zones below the bar | PASS |
| Login: greetd runs ReGreet in cage, quiet kernel args + printk 3, greetd output to the journal | PASS |
| Desktop clock on the bottom layer, click-through, autostarted; no idle drift timer, moves only on a wallpaper change | PASS |
| Fetch greeting: GitHub avatar shipped, zsh-only, disabled in the monitor session; pixel avatar built in a scratch HOME: 64x64, 6 colours all from the matugen palette, transparent background, nearest-neighbour upscale for kitty, 32-row half-block fallback | PASS |
| udev rule: `wheel` may switch msi-ec fan modes without a password | PASS |
| Sakura Monitor tabs Resources / GPUs / Hardware match between session and script; window rule exists | PASS |
| No Cyrillic in any text file | PASS |
| Packages: 166 official names (archlinux.org JSON API), 7 AUR names (AUR RPC v5) | PASS (ffuf is flagged out-of-date in the AUR) |
| Package conflicts inside the planned set of 173 (conflicts vs names + provides) | PASS: 0 pairs. mako and dunst are removed if present |

## Manual checks

| Check | Result |
|---|---|
| `install.sh --dry-run` with a scratch `$HOME` | runs through all 15 stages, exit 0, changes nothing |
| ReGreet 0.5.0 `--demo` in cage-like headless sway with the shipped `regreet.toml` + CSS | renders (see `docs/previews/login-01.jpg`); background comes from CSS, no glycin loader needed |
| waybar, swaync, swayosd, rofi 2, kitty + fastfetch, sakura-clock, sakura-sysinfo rendered with all three preview palettes | render with the palette colours, no hard-coded colours visible |
| `msi-fan.sh` against a fake msi-ec sysfs tree (`MSI_EC_ROOT`) | status JSON with profile + RPM; empty output (module hidden) when the tree is missing |

## Not verifiable on the build box

Live Hyprland, hyprlock, the NVIDIA driver, runtime D3, msi-ec and the keyboard LED need the
laptop. After the first boot:

```bash
hyprctl configerrors                                        # expect nothing
cat /sys/bus/pci/devices/0000:01:00.0/power/runtime_status  # expect: suspended
~/.config/hypr/scripts/gpu-mode.sh status
ls /sys/devices/platform/msi-ec/ && sensors
~/.config/hypr/scripts/msi-fan.sh status                    # profile + RPM JSON
ls /sys/class/leds | grep -i kbd                            # keyboard backlight LED
```
