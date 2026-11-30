#!/usr/bin/env bash
# Screenshots: area | output | full | edit (satty)
# Saved to ~/Pictures/Screenshots and copied to the clipboard.
set -euo pipefail

mode="${1:-area}"
dir="${XDG_PICTURES_DIR:-${HOME}/Pictures}/Screenshots"
mkdir -p "${dir}"
file="${dir}/$(date +%Y-%m-%d_%H-%M-%S).png"

# Selection frame in Sakura colors
slurp_args=(-d -b '191724aa' -c 'f5c2d8ff' -s 'eb6f9222' -w 2)

notify() {
  notify-send -a "screenshot" -i "${file}" "Screenshot" "$1" || true
}

case "${mode}" in
  area)
    geom="$(slurp "${slurp_args[@]}")" || exit 0
    grim -g "${geom}" "${file}"
    ;;
  output)
    out="$(hyprctl -j monitors | jq -r '.[] | select(.focused) | .name')"
    grim -o "${out}" "${file}"
    ;;
  full)
    grim "${file}"
    ;;
  edit)
    geom="$(slurp "${slurp_args[@]}")" || exit 0
    # satty: Enter copies to clipboard, Ctrl+S saves into ${dir}
    grim -g "${geom}" -t ppm - \
      | satty --filename - \
              --output-filename "${dir}/satty-%Y-%m-%d_%H-%M-%S.png" \
              --copy-command wl-copy \
              --early-exit
    exit 0
    ;;
  *)
    echo "usage: $0 [area|output|full|edit]" >&2
    exit 1
    ;;
esac

wl-copy --type image/png < "${file}"
notify "${file/#${HOME}/\~} copied to clipboard"
