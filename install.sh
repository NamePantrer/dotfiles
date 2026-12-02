#!/usr/bin/env bash
# Sakura v2 - Hyprland dotfiles installer for Arch Linux
# (MSI laptop: Ryzen 6000 + Radeon 680M iGPU + RTX 4060 Laptop dGPU).
#
# Run as your normal user (sudo via wheel), from the repo directory:
#   ./install.sh --dry-run     # show what would happen, change nothing
#   ./install.sh               # do it
#
# Idempotent: re-running is safe. Everything is logged to ~/dotfiles-install.log.
set -euo pipefail

# ─── options ──────────────────────────────────────────────────────────────
DRY_RUN=0
SKIP_PACKAGES=0
NO_AUR=0
NO_MSI=0
NO_BLACKARCH=0
NO_SECURITY=0
# SHA1 of https://blackarch.org/strap.sh as published on blackarch.org/downloads.html
# (checked 2026-11-30). Override if BlackArch publishes a new one:
#   BLACKARCH_SHA1=<new sha1> ./install.sh
BLACKARCH_SHA1="${BLACKARCH_SHA1:-d338a4bb95d9e09f97508da68ac9e17d963b85f6}"

usage() {
  cat <<'USAGE'
Usage: ./install.sh [options]

  --dry-run         Print every action instead of running it (nothing is changed)
  --skip-packages   Skip all package stages (pacman, yay, AUR, BlackArch);
                    only system config, services and dotfile links
  --no-aur          Do not build yay / AUR packages
  --no-msi          Do not install the MSI EC driver + MControlCenter
  --no-blackarch    Do not add the BlackArch repository
  --no-security     Do not install the security tool set (packages/security.txt)
  -h, --help        Show this help

Environment: BLACKARCH_SHA1=<sha1> overrides the pinned strap.sh checksum.
USAGE
}

for arg in "$@"; do
  case "${arg}" in
    --dry-run)       DRY_RUN=1 ;;
    --skip-packages) SKIP_PACKAGES=1 ;;
    --no-aur)        NO_AUR=1 ;;
    --no-msi)        NO_MSI=1 ;;
    --no-blackarch)  NO_BLACKARCH=1 ;;
    --no-security)   NO_SECURITY=1 ;;
    -h|--help)       usage; exit 0 ;;
    *) echo "Unknown option: ${arg}" >&2; usage >&2; exit 1 ;;
  esac
done

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="${HOME}/.dotfiles-backup-${TIMESTAMP}"
CONFIG_DIR="${XDG_CONFIG_HOME:-${HOME}/.config}"
LOG_FILE="${HOME}/dotfiles-install.log"
WARNINGS=()

# ─── logging ──────────────────────────────────────────────────────────────
exec 3>&1 4>&2   # keep the real terminal for live package progress
exec > >(tee -a "${LOG_FILE}") 2>&1
P=$'\033[38;2;245;194;216m'; L=$'\033[38;2;235;111;146m'; G=$'\033[38;2;246;193;119m'
F=$'\033[38;2;156;207;216m'; M=$'\033[38;2;110;106;134m'; B=$'\033[1m'; R=$'\033[0m'
STAGE_NO=0
stage() { STAGE_NO=$((STAGE_NO + 1)); printf '\n%s%s━━ 桜 [%02d] %s ━━%s\n' "${B}" "${P}" "${STAGE_NO}" "$*" "${R}"; }
info()  { printf '  %s•%s %s\n' "${F}" "${R}" "$*"; }
ok()    { printf '  %s✓%s %s\n' "${F}" "${R}" "$*"; }
skip()  { printf '  %s– %s%s\n' "${M}" "$*" "${R}"; }
warn()  { printf '  %s! %s%s\n' "${G}" "$*" "${R}"; WARNINGS+=("$*"); }
die()   { printf '%s✗ %s%s\n' "${L}" "$*" "${R}" >&2; exit 1; }

# run CMD... : execute, or only print it with --dry-run
run() {
  if (( DRY_RUN )); then
    printf '  %s[dry-run]%s %s\n' "${M}" "${R}" "$*"
  else
    "$@"
  fi
}

printf '\n%s%s桜 Sakura dotfiles installer%s  %s%s  (log: %s)%s\n' "${B}" "${P}" "${R}" "${M}" "$(date '+%F %T')" "${LOG_FILE}" "${R}"
(( DRY_RUN )) && printf '%s   DRY RUN: nothing will be changed.%s\n' "${G}" "${R}"

# live CMD... : run on the real terminal (pty) so pacman/yay progress bars
# are visible; output is still appended to the log via script(1).
live() {
  if (( DRY_RUN )); then
    printf '  %s[dry-run]%s %s\n' "${M}" "${R}" "$*"
    return 0
  fi
  local cmd; printf -v cmd '%q ' "$@"
  if command -v script >/dev/null 2>&1 && [[ -t 3 ]]; then
    script -qefa -c "${cmd}" "${LOG_FILE}" <&0 >&3 2>&4
  else
    "$@" >&3 2>&4
  fi
}

# read a package list: strip comments, print one name per line
read_list() { sed -e 's/#.*//' "$1" | tr -s ' \t' '\n' | sed '/^$/d'; }

pkg_installed() { pacman -Qq "$1" >/dev/null 2>&1; }

# install_file SRC DEST [MODE]: copy a system file as root, only when it differs;
# a differing existing file is kept as DEST.sakura-bak-<timestamp>.
# Returns 0 if DEST changed, 1 if it was already identical.
install_file() {
  local src="$1" dest="$2" mode="${3:-644}"
  if [[ -f "${dest}" ]] && cmp -s "${src}" "${dest}"; then
    skip "unchanged: ${dest}"
    return 1
  fi
  if [[ -e "${dest}" ]]; then
    run sudo cp -a "${dest}" "${dest}.sakura-bak-${TIMESTAMP}"
    info "backup: ${dest}.sakura-bak-${TIMESTAMP}"
  fi
  run sudo install -Dm"${mode}" "${src}" "${dest}"
  ok "installed: ${dest}"
  return 0
}

# link SRC DEST: symlink a dotfile, backing up whatever was there before
link() {
  local src="$1" dest="$2"
  [[ -e "${src}" ]] || die "missing in repo: ${src}"
  if [[ -L "${dest}" && "$(readlink -f "${dest}")" == "$(readlink -f "${src}")" ]]; then
    skip "already linked: ${dest/#${HOME}/\~}"
    return 0
  fi
  if [[ -e "${dest}" || -L "${dest}" ]]; then
    local rel="${dest#"${HOME}"/}"
    run mkdir -p "$(dirname "${BACKUP_DIR}/${rel}")"
    run mv "${dest}" "${BACKUP_DIR}/${rel}"
    info "backup: ${dest/#${HOME}/\~} -> ${BACKUP_DIR/#${HOME}/\~}/${rel}"
  fi
  run mkdir -p "$(dirname "${dest}")"
  run ln -s "${src}" "${dest}"
  ok "linked: ${dest/#${HOME}/\~}"
}

# seed SRC DEST: copy a config the app rewrites itself (btop, qt*ct) only if absent;
# __HOME__ is replaced by the real home directory.
seed() {
  local src="$1" dest="$2"
  if [[ -e "${dest}" && ! -L "${dest}" ]]; then
    skip "kept existing (app-managed): ${dest/#${HOME}/\~}"
    return 0
  fi
  [[ -L "${dest}" ]] && run rm -f "${dest}"
  run mkdir -p "$(dirname "${dest}")"
  if (( DRY_RUN )); then
    printf '  %s[dry-run]%s write %s from %s\n' "${M}" "${R}" "${dest}" "${src}"
  else
    sed "s|__HOME__|${HOME}|g" "${src}" > "${dest}"
  fi
  ok "seeded: ${dest/#${HOME}/\~}"
}

find_gpu_pci() {   # $1 = PCI vendor id -> "0000:bb:dd.f" of its display controller
  local d
  for d in /sys/bus/pci/devices/*; do
    [[ "$(cat "${d}/vendor" 2>/dev/null)" == "$1" ]] || continue
    case "$(cat "${d}/class" 2>/dev/null)" in
      0x0300*|0x0302*|0x0380*) basename "${d}"; return 0 ;;
    esac
  done
  return 1
}

# ══════════════════════════════════════════════════════════════════════════
stage "Preflight checks"
(( EUID == 0 )) && die "Do not run this as root. Log in as your normal user and run ./install.sh"
command -v sudo >/dev/null 2>&1 || die "sudo is required (install sudo and add yourself to the wheel group)."
if ! command -v pacman >/dev/null 2>&1; then
  (( DRY_RUN )) || die "pacman not found: this installer is for Arch Linux."
  warn "pacman not found (dry run continues anyway)"
fi
info "repo:   ${REPO_DIR}"
info "user:   ${USER}   home: ${HOME}"
info "model:  $(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?') $(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
IGPU_PCI="$(find_gpu_pci 0x1002 || true)"
DGPU_PCI="$(find_gpu_pci 0x10de || true)"
info "iGPU (AMD):    ${IGPU_PCI:-not found}"
info "dGPU (NVIDIA): ${DGPU_PCI:-not found}"
if (( ! DRY_RUN )); then
  sudo -v || die "sudo authentication failed."
  # keep the sudo timestamp fresh during long builds
  ( while true; do sudo -n true 2>/dev/null; sleep 50; kill -0 "$$" 2>/dev/null || exit; done ) &
  SUDO_KEEPALIVE=$!
  trap 'kill "${SUDO_KEEPALIVE}" 2>/dev/null || true' EXIT
fi
if curl -fsS --max-time 8 -o /dev/null https://archlinux.org; then
  ok "network: archlinux.org reachable"
else
  (( SKIP_PACKAGES )) || warn "archlinux.org not reachable: package stages will probably fail"
fi

# ══════════════════════════════════════════════════════════════════════════
if (( ! SKIP_PACKAGES )); then
  stage "Remove packages that conflict with this setup"
  mapfile -t CONFLICTS < <(read_list "${REPO_DIR}/packages/remove-conflicts.txt")
  for p in "${CONFLICTS[@]}"; do
    if pkg_installed "${p}"; then
      # -Rdd: the replacement (pipewire-pulse, pipewire-jack, openbsd-netcat,
      # nvidia-open, power-profiles-daemon) is installed in the next stages and
      # satisfies the same dependencies.
      if [[ "${p}" == tlp ]]; then run sudo systemctl disable tlp.service || true; fi
      run sudo pacman -Rdd --noconfirm "${p}"
      ok "removed ${p}"
    else
      skip "${p} not installed"
    fi
  done

  # ════════════════════════════════════════════════════════════════════════
  stage "Enable [multilib] in /etc/pacman.conf"
  if grep -q '^\[multilib\]' /etc/pacman.conf 2>/dev/null; then
    skip "[multilib] already enabled"
  else
    [[ -f /etc/pacman.conf.sakura-bak ]] || run sudo cp -a /etc/pacman.conf /etc/pacman.conf.sakura-bak
    if grep -q '^#\[multilib\]' /etc/pacman.conf 2>/dev/null; then
      run sudo sed -i '/^#\[multilib\]/{s/^#//;n;s/^#//}' /etc/pacman.conf
    else
      if (( DRY_RUN )); then
        printf '  %s[dry-run]%s append [multilib] to /etc/pacman.conf\n' "${M}" "${R}"
      else
        printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' | sudo tee -a /etc/pacman.conf >/dev/null
      fi
    fi
    ok "[multilib] enabled (backup: /etc/pacman.conf.sakura-bak)"
  fi

  # ════════════════════════════════════════════════════════════════════════
  stage "System upgrade + official packages (one transaction)"
  mapfile -t PKGS < <(
    read_list "${REPO_DIR}/packages/pacman.txt"
    read_list "${REPO_DIR}/packages/multilib.txt"
    (( NO_SECURITY )) || read_list "${REPO_DIR}/packages/security.txt"
  )
  info "${#PKGS[@]} packages (already installed ones are skipped by --needed)"
  # pacman: parallel downloads + colored progress bars
  if ! grep -q '^ParallelDownloads' /etc/pacman.conf 2>/dev/null; then
    run sudo sed -i 's/^#\?ParallelDownloads.*/ParallelDownloads = 5/' /etc/pacman.conf
  fi
  grep -q '^Color' /etc/pacman.conf 2>/dev/null || run sudo sed -i 's/^#Color/Color/' /etc/pacman.conf
  grep -q '^ILoveCandy' /etc/pacman.conf 2>/dev/null || run sudo sed -i '/^Color/a ILoveCandy' /etc/pacman.conf
  live sudo pacman -Syu --needed --noconfirm "${PKGS[@]}"
  ok "official packages installed"
  if [[ -f "${REPO_DIR}/packages/optional.txt" ]]; then
    mapfile -t OPT < <(read_list "${REPO_DIR}/packages/optional.txt")
    if ((${#OPT[@]})); then
      if live sudo pacman -S --needed --noconfirm "${OPT[@]}"; then
        ok "optional packages: ${OPT[*]}"
      else
        warn "optional packages not installed (${OPT[*]}); the desktop still runs without them"
      fi
    fi
  fi
else
  stage "Packages"
  skip "--skip-packages: pacman / AUR / BlackArch stages skipped"
fi

# ══════════════════════════════════════════════════════════════════════════
stage "Graphics: NVIDIA runtime PM, Hyprland on the Radeon, initramfs"
REBUILD_INITRAMFS=0
install_file "${REPO_DIR}/system/etc/modprobe.d/nvidia.conf" /etc/modprobe.d/nvidia.conf && REBUILD_INITRAMFS=1
install_file "${REPO_DIR}/system/etc/udev/rules.d/80-nvidia-pm.rules" /etc/udev/rules.d/80-nvidia-pm.rules || true

# Stable /dev/dri/sakura-igpu + sakura-dgpu names for AQ_DRM_DEVICES; adapt the
# PCI addresses if this machine differs from the expected 05:00.0 / 01:00.0.
GPU_RULES="$(mktemp)"
sed -e "s/0000:05:00.0/${IGPU_PCI:-0000:05:00.0}/" -e "s/0000:01:00.0/${DGPU_PCI:-0000:01:00.0}/" \
  "${REPO_DIR}/system/etc/udev/rules.d/61-sakura-gpu.rules" > "${GPU_RULES}"
[[ -n "${IGPU_PCI}" && "${IGPU_PCI}" != 0000:05:00.0 ]] && info "iGPU is at ${IGPU_PCI} (rule adapted)"
[[ -n "${DGPU_PCI}" && "${DGPU_PCI}" != 0000:01:00.0 ]] && info "dGPU is at ${DGPU_PCI} (rule adapted)"
[[ -z "${IGPU_PCI}" ]] && warn "AMD iGPU not found in sysfs: Hyprland will fall back to its default GPU choice"
if install_file "${GPU_RULES}" /etc/udev/rules.d/61-sakura-gpu.rules; then
  run sudo udevadm control --reload
  run sudo udevadm trigger --subsystem-match=drm --action=change
fi
rm -f "${GPU_RULES}"

# mkinitcpio: drop the generic "kms" hook (keeps nouveau out of the initramfs, as
# the Arch wiki recommends for nvidia) and load amdgpu early instead. nvidia
# itself is NOT loaded early, which keeps suspend/hibernate reliable.
if [[ -f /etc/mkinitcpio.conf ]]; then
  if grep -Eq '^HOOKS=.*[ (]kms[ )]' /etc/mkinitcpio.conf || ! grep -Eq '^MODULES=.*amdgpu' /etc/mkinitcpio.conf; then
    [[ -f /etc/mkinitcpio.conf.sakura-bak ]] || run sudo cp -a /etc/mkinitcpio.conf /etc/mkinitcpio.conf.sakura-bak
    run sudo sed -i -E '/^HOOKS=/ s/([ (])kms([ )])/\1\2/; /^HOOKS=/ s/  +/ /g; /^HOOKS=/ s/\( /(/' /etc/mkinitcpio.conf
    if ! grep -Eq '^MODULES=.*amdgpu' /etc/mkinitcpio.conf; then
      run sudo sed -i -E '/^MODULES=/ s/\(/(amdgpu /; /^MODULES=/ s/ \)/)/' /etc/mkinitcpio.conf
    fi
    ok "mkinitcpio.conf: kms hook removed, amdgpu in MODULES (backup: .sakura-bak)"
    REBUILD_INITRAMFS=1
  else
    skip "mkinitcpio.conf already adjusted"
  fi
fi
if (( REBUILD_INITRAMFS )); then
  run sudo mkinitcpio -P
  ok "initramfs rebuilt"
else
  skip "initramfs up to date"
fi

# ══════════════════════════════════════════════════════════════════════════
stage "Login screen: greetd + ReGreet in cage (pixel shrine)"
install_file "${REPO_DIR}/system/etc/greetd/config.toml" /etc/greetd/config.toml || true
install_file "${REPO_DIR}/system/etc/greetd/regreet.toml" /etc/greetd/regreet.toml || true
install_file "${REPO_DIR}/system/etc/greetd/regreet.css" /etc/greetd/regreet.css || true
install_file "${REPO_DIR}/system/usr/local/bin/sakura-greeter" /usr/local/bin/sakura-greeter 755 || true
if install_file "${REPO_DIR}/system/etc/systemd/system/greetd.service.d/10-sakura.conf" \
     /etc/systemd/system/greetd.service.d/10-sakura.conf; then
  run sudo systemctl daemon-reload
fi
# v1 leftovers (tuigreet theme, console palette) are no longer used
for f in /etc/greetd/sakura.vtrgb /etc/tuigreet/config.toml; do
  if [[ -e "${f}" ]]; then run sudo mv "${f}" "${f}.sakura-disabled"; info "retired ${f}"; fi
done
# ReGreet keeps its state in /var/lib/regreet (tmpfiles from greetd-regreet);
# /var/lib/sakura-greeter holds the background + CSS that sakura-theme syncs
# from the desktop, so the login screen matches the last wallpaper.
run sudo systemd-tmpfiles --create regreet.conf 2>/dev/null || true
if getent passwd greeter >/dev/null; then
  if [[ -d /var/lib/sakura-greeter && -O /var/lib/sakura-greeter ]]; then
    skip "/var/lib/sakura-greeter exists"
  else
    run sudo install -d -m 0755 -o "${USER}" -g "$(id -gn)" /var/lib/sakura-greeter
    ok "created /var/lib/sakura-greeter (owned by ${USER}, readable by greeter)"
  fi
  if [[ ! -s /var/lib/sakura-greeter/background.png ]]; then
    run install -m 0644 "${REPO_DIR}/config/hypr/wallpapers/01-sakura-torii.png" /var/lib/sakura-greeter/background.png
  fi
else
  if (( SKIP_PACKAGES || DRY_RUN )); then
    warn "user 'greeter' missing (is greetd installed?)"
  else
    die "user 'greeter' missing after installing greetd"
  fi
fi
# old login paths: getty autologin on tty1 and other display managers
for f in /etc/systemd/system/getty@tty1.service.d/*.conf; do
  [[ -f "${f}" ]] || continue
  if grep -q -- '--autologin' "${f}"; then
    run sudo mv "${f}" "${f}.sakura-disabled"
    ok "disabled tty1 autologin: ${f} -> ${f}.sakura-disabled"
  fi
done
for dm in sddm gdm lightdm ly lxdm; do
  if systemctl is-enabled --quiet "${dm}.service" 2>/dev/null; then
    run sudo systemctl disable "${dm}.service"
    ok "disabled ${dm}"
  fi
done
run sudo systemctl enable greetd.service
ok "greetd enabled (starts on next boot; the old tty1 Hyprland autostart in ~/.zprofile is replaced)"

# ══════════════════════════════════════════════════════════════════════════
stage "Quiet boot: no kernel/systemd text over the login screen"
install_file "${REPO_DIR}/system/etc/sysctl.d/20-sakura-quiet-console.conf" /etc/sysctl.d/20-sakura-quiet-console.conf || true
QUIET_ARGS="quiet loglevel=3 systemd.show_status=auto rd.udev.log_level=3 vt.global_cursor_default=0"
add_cmdline() {   # add_cmdline FILE PREFIX: append missing QUIET_ARGS to the line starting with PREFIX
  local file="$1" prefix="$2" line new a
  line="$(grep -m1 "^${prefix}" "${file}" || true)"
  [[ -n "${line}" ]] || return 1
  new="${line}"
  for a in ${QUIET_ARGS}; do
    grep -qw -- "${a%%=*}" <<<"${line}" && continue
    if [[ "${prefix}" == GRUB_CMDLINE_LINUX_DEFAULT= ]]; then new="${new%\"} ${a}\""; else new="${new} ${a}"; fi
  done
  [[ "${new}" == "${line}" ]] && return 1
  run sudo sed -i "0,/^${prefix}/s|^${prefix}.*|${new//|/\\|}|" "${file}"
  return 0
}
BOOT_CHANGED=0
if [[ -d /boot/loader/entries ]] && compgen -G "/boot/loader/entries/*.conf" >/dev/null; then
  for e in /boot/loader/entries/*.conf; do
    if add_cmdline "${e}" "options"; then ok "systemd-boot: quiet options added to ${e}"; BOOT_CHANGED=1; fi
  done
elif [[ -f /etc/default/grub ]]; then
  if add_cmdline /etc/default/grub "GRUB_CMDLINE_LINUX_DEFAULT="; then
    run sudo grub-mkconfig -o /boot/grub/grub.cfg && ok "GRUB: quiet options added"
    BOOT_CHANGED=1
  fi
elif [[ -f /etc/kernel/cmdline ]]; then
  if add_cmdline /etc/kernel/cmdline ""; then ok "UKI: quiet options added to /etc/kernel/cmdline"; REBUILD_INITRAMFS=1; BOOT_CHANGED=1; fi
else
  warn "bootloader not detected: add '${QUIET_ARGS}' to the kernel command line yourself"
fi
(( BOOT_CHANGED )) || skip "kernel command line already quiet"
if (( REBUILD_INITRAMFS )) && [[ -f /etc/kernel/cmdline ]]; then run sudo mkinitcpio -P; fi

# ══════════════════════════════════════════════════════════════════════════
stage "MSI fans + RAM info (no password needed)"
UDEV_RELOAD=0
if install_file "${REPO_DIR}/system/etc/udev/rules.d/90-sakura-msi-ec.rules" /etc/udev/rules.d/90-sakura-msi-ec.rules; then
  UDEV_RELOAD=1
fi
if install_file "${REPO_DIR}/system/etc/udev/rules.d/91-sakura-msi-leds.rules" /etc/udev/rules.d/91-sakura-msi-leds.rules; then
  UDEV_RELOAD=1
fi
if (( UDEV_RELOAD )); then
  run sudo udevadm control --reload
  [[ -d /sys/devices/platform/msi-ec ]] && run sudo udevadm trigger --action=add /sys/devices/platform/msi-ec
  run sudo udevadm trigger --subsystem-match=leds --action=add || true
fi
if install_file "${REPO_DIR}/system/etc/systemd/system/sakura-hwinfo.service" /etc/systemd/system/sakura-hwinfo.service; then
  run sudo systemctl daemon-reload
fi
if command -v dmidecode >/dev/null 2>&1; then
  run sudo systemctl enable --now sakura-hwinfo.service || warn "sakura-hwinfo.service failed (RAM vendor/part number will be missing)"
fi
id -nG "${USER}" | grep -qw wheel || warn "${USER} is not in group wheel: fan profile switching will need sudo"

# ══════════════════════════════════════════════════════════════════════════
AUR_FAILED=()
if (( ! SKIP_PACKAGES && ! NO_AUR )); then
  stage "yay (AUR helper)"
  if command -v yay >/dev/null 2>&1; then
    skip "yay already installed ($(yay --version | head -n1))"
  else
    YAY_TMP="$(mktemp -d /tmp/yay-build.XXXXXX)"
    run git clone --depth 1 https://aur.archlinux.org/yay.git "${YAY_TMP}/yay"
    if (( DRY_RUN )); then
      run makepkg -si --noconfirm --needed -r
    else
      (cd "${YAY_TMP}/yay" && live makepkg -si --noconfirm --needed -r)
    fi
    rm -rf "${YAY_TMP}"
    ok "yay installed"
  fi

  # ════════════════════════════════════════════════════════════════════════
  stage "AUR packages"
  YAY_OPTS=(--needed --noconfirm --answerclean None --answerdiff None --answeredit None --removemake)
  mapfile -t AUR < <(read_list "${REPO_DIR}/packages/aur.txt")
  if (( NO_SECURITY )); then
    mapfile -t AUR < <(printf '%s\n' "${AUR[@]}" | grep -vxE 'ffuf|burpsuite')
  fi
  VENDOR="$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || true)"
  if (( NO_MSI )); then
    skip "MSI EC tools skipped (--no-msi)"
  elif [[ "${VENDOR}" == *Micro-Star* || "${VENDOR}" == MSI* ]]; then
    info "MSI laptop detected: adding msi-ec driver + MControlCenter"
    mapfile -t -O "${#AUR[@]}" AUR < <(read_list "${REPO_DIR}/packages/aur-msi.txt")
  else
    skip "not an MSI (sys_vendor='${VENDOR}'): MSI EC tools skipped"
  fi
  for p in "${AUR[@]}"; do
    if pkg_installed "${p}"; then skip "${p} already installed"; continue; fi
    info "building ${p}"
    if live yay -S "${YAY_OPTS[@]}" "${p}"; then
      ok "${p}"
    else
      AUR_FAILED+=("${p}")
      warn "AUR build failed: ${p} (continuing)"
    fi
  done
fi

# ══════════════════════════════════════════════════════════════════════════
if (( ! SKIP_PACKAGES && ! NO_BLACKARCH )); then
  stage "BlackArch repository (repo only, no tool groups)"
  if grep -q '^\[blackarch\]' /etc/pacman.conf 2>/dev/null; then
    skip "[blackarch] already configured"
  else
    STRAP="$(mktemp /tmp/strap.XXXXXX.sh)"
    if curl -fsSL --max-time 60 -o "${STRAP}" https://blackarch.org/strap.sh; then
      GOT="$(sha1sum "${STRAP}" | cut -d' ' -f1)"
      if [[ "${GOT}" == "${BLACKARCH_SHA1}" ]]; then
        ok "strap.sh SHA1 verified (${GOT})"
        info "strap.sh may ask to run 'pacman -Su': answer y"
        live sudo bash "${STRAP}" || warn "BlackArch strap.sh failed"
      else
        warn "strap.sh SHA1 mismatch (got ${GOT}, expected ${BLACKARCH_SHA1}): BlackArch skipped. Check https://blackarch.org/downloads.html and re-run with BLACKARCH_SHA1=<sha1>"
      fi
    else
      warn "could not download strap.sh: BlackArch skipped"
    fi
    rm -f "${STRAP}"
  fi
  # fallback for AUR tools that failed to build
  for p in "${AUR_FAILED[@]}"; do
    case "${p}" in
      ffuf|burpsuite)
        if grep -q '^\[blackarch\]' /etc/pacman.conf 2>/dev/null; then
          if live sudo pacman -S --needed --noconfirm "blackarch/${p}"; then ok "${p} installed from BlackArch instead"; else warn "${p} also failed from BlackArch"; fi
        fi ;;
    esac
  done
fi

# ══════════════════════════════════════════════════════════════════════════
stage "Groups and services"
for g in wireshark docker; do
  if ! getent group "${g}" >/dev/null; then
    skip "group ${g} does not exist (package not installed?)"
  elif id -nG "${USER}" | tr ' ' '\n' | grep -qx "${g}"; then
    skip "already in group ${g}"
  else
    run sudo usermod -aG "${g}" "${USER}"
    ok "added ${USER} to ${g} (active after re-login)"
  fi
done

enable_unit() {   # enable_unit UNIT [--now]
  if ! systemctl list-unit-files "$1" 2>/dev/null | grep -q "^$1"; then
    skip "$1 not present"
  elif systemctl is-enabled --quiet "$1" 2>/dev/null; then
    skip "$1 already enabled"
  else
    run sudo systemctl enable "${@:2}" "$1"
    ok "enabled $1"
  fi
}
# systemd-networkd + NetworkManager fight over interfaces: keep NetworkManager
if systemctl is-enabled --quiet systemd-networkd.service 2>/dev/null; then
  run sudo systemctl disable systemd-networkd.service systemd-networkd.socket || true
  ok "disabled systemd-networkd (NetworkManager manages the network)"
fi
enable_unit NetworkManager.service --now
enable_unit bluetooth.service --now
# bluez AutoEnable defaults to true and powers every adapter it finds, which
# clears the soft-block systemd-rfkill just restored. Last power state then
# never survives a reboot. AutoEnable=false, and sakura-bt-restore powers the
# adapter only when rfkill left it unblocked.
BT_CONF=/etc/bluetooth/main.conf
if [[ -f "${BT_CONF}" ]]; then
  if grep -q '^AutoEnable=false' "${BT_CONF}"; then
    skip "bluetooth AutoEnable=false already set"
  else
    run sudo cp -a "${BT_CONF}" "${BT_CONF}.sakura-bak-${TIMESTAMP}"
    if grep -Eq '^#?AutoEnable=' "${BT_CONF}"; then
      run sudo sed -i 's/^#\?AutoEnable=.*/AutoEnable=false/' "${BT_CONF}"
    elif grep -q '^\[Policy\]' "${BT_CONF}"; then
      run sudo sed -i '/^\[Policy\]/a AutoEnable=false' "${BT_CONF}"
    elif (( DRY_RUN )); then
      printf '  %s[dry-run]%s append AutoEnable=false to %s\n' "${M}" "${R}" "${BT_CONF}"
    else
      printf '\n[Policy]\nAutoEnable=false\n' | sudo tee -a "${BT_CONF}" >/dev/null
    fi
    ok "bluetooth AutoEnable=false (last rfkill state is restored on boot)"
  fi
else
  warn "no ${BT_CONF}: Bluetooth power will not persist until bluez is installed"
fi
install_file "${REPO_DIR}/system/usr/local/bin/sakura-bt-restore" /usr/local/bin/sakura-bt-restore 755 || true
if install_file "${REPO_DIR}/system/etc/systemd/system/sakura-bt-restore.service" /etc/systemd/system/sakura-bt-restore.service; then
  run sudo systemctl daemon-reload
fi
enable_unit sakura-bt-restore.service
enable_unit power-profiles-daemon.service --now
enable_unit docker.service
enable_unit nvidia-powerd.service          # Dynamic Boost; harmless if unsupported
enable_unit nvidia-persistenced.service    # Arch unit runs with --no-persistence-mode, D3 still works
# Unblock only when nothing has been saved yet. A later install must not turn
# Wi-Fi or Bluetooth back on after the user switched them off.
if [[ -d /var/lib/systemd/rfkill ]] && compgen -G '/var/lib/systemd/rfkill/*' >/dev/null; then
  skip "rfkill state already saved; not changing Wi-Fi or Bluetooth"
elif command -v rfkill >/dev/null 2>&1; then
  run sudo rfkill unblock wifi || true
  run sudo rfkill unblock bluetooth || true
fi
# lm_sensors: detect sensor chips once (writes /etc/conf.d/lm_sensors)
if command -v sensors-detect >/dev/null 2>&1; then
  if [[ -s /etc/conf.d/lm_sensors ]]; then
    skip "sensors-detect already done"
  else
    run sudo sensors-detect --auto >/dev/null && ok "sensors-detect --auto done"
    enable_unit lm_sensors.service
  fi
fi
# user services
for u in pipewire.socket pipewire-pulse.socket wireplumber.service hyprpolkitagent.service; do
  if systemctl --user list-unit-files "${u}" 2>/dev/null | grep -q "^${u}"; then
    if systemctl --user is-enabled --quiet "${u}" 2>/dev/null; then skip "user: ${u} already enabled"; else run systemctl --user enable "${u}"; ok "user: enabled ${u}"; fi
  fi
done

# ══════════════════════════════════════════════════════════════════════════
stage "Dotfiles (symlinks, old files backed up to ${BACKUP_DIR/#${HOME}/\~})"
for d in hypr waybar swaync swayosd rofi matugen sakura kitty nvim fastfetch satty environment.d wireplumber; do
  link "${REPO_DIR}/config/${d}" "${CONFIG_DIR}/${d}"
done
link "${REPO_DIR}/config/starship.toml"          "${CONFIG_DIR}/starship.toml"
link "${REPO_DIR}/config/chromium-flags.conf"    "${CONFIG_DIR}/chromium-flags.conf"
link "${REPO_DIR}/config/chromium-flags.conf"    "${CONFIG_DIR}/brave-flags.conf"
link "${REPO_DIR}/config/electron-flags.conf"    "${CONFIG_DIR}/electron-flags.conf"
link "${REPO_DIR}/config/btop/themes"            "${CONFIG_DIR}/btop/themes"
link "${REPO_DIR}/config/gtk-3.0/settings.ini"   "${CONFIG_DIR}/gtk-3.0/settings.ini"
link "${REPO_DIR}/config/gtk-3.0/gtk.css"        "${CONFIG_DIR}/gtk-3.0/gtk.css"
link "${REPO_DIR}/config/gtk-4.0/settings.ini"   "${CONFIG_DIR}/gtk-4.0/settings.ini"
link "${REPO_DIR}/config/gtk-4.0/gtk.css"        "${CONFIG_DIR}/gtk-4.0/gtk.css"
link "${REPO_DIR}/config/qt5ct/colors"           "${CONFIG_DIR}/qt5ct/colors"
link "${REPO_DIR}/config/qt6ct/colors"           "${CONFIG_DIR}/qt6ct/colors"
# apps that rewrite their own config file get a copy, not a link
seed "${REPO_DIR}/config/btop/btop.conf"   "${CONFIG_DIR}/btop/btop.conf"
seed "${REPO_DIR}/config/qt5ct/qt5ct.conf" "${CONFIG_DIR}/qt5ct/qt5ct.conf"
seed "${REPO_DIR}/config/qt6ct/qt6ct.conf" "${CONFIG_DIR}/qt6ct/qt6ct.conf"
link "${REPO_DIR}/home/.zshrc"                   "${HOME}/.zshrc"
link "${REPO_DIR}/home/.zprofile"                "${HOME}/.zprofile"
for b in "${REPO_DIR}"/home/.local/bin/*; do
  link "${b}" "${HOME}/.local/bin/$(basename "${b}")"
done
for u in "${REPO_DIR}"/config/systemd/user/*; do
  link "${u}" "${CONFIG_DIR}/systemd/user/$(basename "${u}")"
done
run chmod +x "${REPO_DIR}"/config/hypr/scripts/*.sh "${REPO_DIR}"/home/.local/bin/* "${REPO_DIR}"/config/hypr/scripts/*.py
# mako and dunst ship XDG autostart entries. swaync is the daemon; hide the
# others even if a package removal was skipped, so they cannot grab the bus.
run mkdir -p "${CONFIG_DIR}/autostart"
for a in mako dunst; do
  dest="${CONFIG_DIR}/autostart/${a}.desktop"
  if [[ -f "${dest}" ]] && grep -q '^Hidden=true' "${dest}"; then
    skip "autostart already hidden: ${a}"
  elif (( DRY_RUN )); then
    printf '  %s[dry-run]%s hide %s autostart\n' "${M}" "${R}" "${a}"
  else
    printf '[Desktop Entry]\nType=Application\nName=%s\nHidden=true\n' "${a}" > "${dest}"
    ok "hid ${a} autostart (swaync is the notification daemon)"
  fi
done
systemctl --user mask mako.service dunst.service >/dev/null 2>&1 || true
# blueman-applet is not started. If it is opened later, it must not power
# Bluetooth on over the rfkill state.
BLU="${CONFIG_DIR}/blueman/blueman.cfg"
run mkdir -p "${CONFIG_DIR}/blueman"
if [[ ! -f "${BLU}" ]]; then
  run cp "${REPO_DIR}/config/blueman/blueman.cfg" "${BLU}"
  ok "blueman will not auto-power Bluetooth"
elif grep -q '^auto-power-on=false' "${BLU}"; then
  skip "blueman auto-power-on already false"
elif (( DRY_RUN )); then
  printf '  %s[dry-run]%s set blueman auto-power-on=false\n' "${M}" "${R}"
else
  printf '\n[PowerManager]\nauto-power-on=false\n' >> "${BLU}"
  ok "blueman auto-power-on=false"
fi
# v1 leftovers that would fight the new setup
for old in "${CONFIG_DIR}/wofi" "${CONFIG_DIR}/mako"; do
  if [[ -L "${old}" && ! -e "${old}" ]]; then run rm -f "${old}"; info "removed dangling link ${old/#${HOME}/\~}"; fi
done

# ══════════════════════════════════════════════════════════════════════════
stage "Wallpaper palette (matugen) + colour files"
if (( DRY_RUN )); then
  printf '  %s[dry-run]%s %s\n' "${M}" "${R}" "sakura-theme init + matugen on the current wallpaper"
else
  PATH="${HOME}/.local/bin:${PATH}" "${HOME}/.local/bin/sakura-theme" init || warn "sakura-theme init failed"
  wp="$(PATH="${HOME}/.local/bin:${PATH}" "${HOME}/.local/bin/sakura-theme" current)"
  if command -v matugen >/dev/null 2>&1 && [[ -n "${wp}" ]]; then
    if matugen image "${wp}" -c "${CONFIG_DIR}/matugen/config.toml" -m dark --source-color-index 0 -q; then
      ok "palette generated from $(basename "${wp}")"
      mkdir -p "${HOME}/.local/state/sakura"
      printf '%s\n' "${wp}" > "${HOME}/.local/state/sakura/wallpaper"
      cp -f "${HOME}/.cache/sakura/regreet.css" /var/lib/sakura-greeter/regreet.css 2>/dev/null || true
      cp -f "${wp}" /var/lib/sakura-greeter/background.png 2>/dev/null || true
    else
      warn "matugen failed: the shipped fallback palette is used"
    fi
  fi
  PATH="${HOME}/.local/bin:${PATH}" "${HOME}/.local/bin/sakura-avatar" >/dev/null 2>&1 || warn "fastfetch avatar not generated (python-pillow missing?)"
fi
if systemctl --user is-enabled --quiet sakura-wallpaper.timer 2>/dev/null; then
  skip "wallpaper rotation already enabled"
else
  run systemctl --user daemon-reload || true
  run systemctl --user enable sakura-wallpaper.timer || warn "could not enable sakura-wallpaper.timer"
  ok "random wallpaper every 30 min (toggle in the picker: SUPER+SHIFT+W)"
fi
run systemctl --user daemon-reload || true
if systemctl --user is-enabled --quiet sakura-state.service 2>/dev/null; then
  skip "sakura-state.service already enabled"
else
  run systemctl --user enable sakura-state.service || warn "could not enable sakura-state.service (saves webcam, fan profile, DND and touchpad on logout)"
  ok "settings save on logout (webcam, fan profile, DND, touchpad)"
fi
run mkdir -p "${HOME}/Pictures/Screenshots"
command -v xdg-user-dirs-update >/dev/null 2>&1 && run xdg-user-dirs-update

ZSH_PATH="$(command -v zsh || true)"
if [[ -z "${ZSH_PATH}" ]]; then
  warn "zsh not installed: login shell unchanged"
elif [[ "$(getent passwd "${USER}" | cut -d: -f7)" == "${ZSH_PATH}" ]]; then
  skip "zsh is already the login shell"
else
  run chsh -s "${ZSH_PATH}" || warn "chsh failed; run: chsh -s ${ZSH_PATH}"
  ok "login shell -> zsh"
fi

# ══════════════════════════════════════════════════════════════════════════
stage "Done"
if (( ${#WARNINGS[@]} )); then
  printf '  %sWarnings:%s\n' "${G}" "${R}"
  printf '    - %s\n' "${WARNINGS[@]}"
else
  ok "no warnings"
fi
cat <<DONE

  Next:
    1. Reboot:                     systemctl reboot
    2. Log in on the Sakura greeter (ReGreet starts Hyprland).
    3. SUPER+F1 shows all keybinds, SUPER+M opens the Sakura Monitor,
       SUPER+N quick settings, SUPER+SHIFT+W wallpaper picker.
    4. Check the dGPU sleeps:      cat /sys/bus/pci/devices/${DGPU_PCI:-0000:01:00.0}/power/runtime_status
       Run a game on the RTX:      prime-run %command%   (Steam launch options)
    5. MSI EC (if installed):      ls /sys/devices/platform/msi-ec/   (missing = EC firmware not supported)

  Log:     ${LOG_FILE}
  Backups: ${BACKUP_DIR} (only created if something was replaced)
DONE
