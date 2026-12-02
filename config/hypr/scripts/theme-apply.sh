#!/usr/bin/env bash
# Applies the Sakura GTK/libadwaita settings via gsettings (idempotent).
# Called from autostart.sh after the palette restore. Safe to run by hand.
set -uo pipefail
command -v gsettings >/dev/null 2>&1 || exit 0
s=org.gnome.desktop.interface
gsettings set "$s" color-scheme 'prefer-dark'
gsettings set "$s" gtk-theme 'adw-gtk3-dark'
gsettings set "$s" icon-theme 'Papirus-Dark'
if [[ -d /usr/share/icons/BreezeX-RosePine-Linux ]]; then
  gsettings set "$s" cursor-theme 'BreezeX-RosePine-Linux'
fi
gsettings set "$s" cursor-size 24
gsettings set "$s" font-name 'Inter 11'
gsettings set "$s" document-font-name 'Inter 11'
gsettings set "$s" monospace-font-name 'BlexMono Nerd Font 11'
gsettings set org.gnome.desktop.wm.preferences button-layout ':' 2>/dev/null
exit 0
