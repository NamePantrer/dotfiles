#!/usr/bin/env bash
# Dev tool: regenerate config/sakura/fallback/ (the palette used before matugen
# has run once) from wallpaper 01 with the real matugen templates.
# Usage: scripts/make-fallback-palette.sh   (needs matugen 4.x)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
repo="$(pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT
mkdir -p "${tmp}/.config/hypr/wallpapers" "${tmp}/.cache/sakura"
cp -r config/matugen "${tmp}/.config/"
cp config/hypr/wallpapers/01-sakura-torii.png "${tmp}/.config/hypr/wallpapers/"
HOME="${tmp}" matugen image "${tmp}/.config/hypr/wallpapers/01-sakura-torii.png" \
  -c "${tmp}/.config/matugen/config.toml" -m dark --source-color-index 0 -q
out="${repo}/config/sakura/fallback"
rm -rf "${out}"; mkdir -p "${out}"
while IFS= read -r f; do
  rel="${f#"${tmp}"/}"; rel="${rel#.config/}"; rel="${rel#.cache/}"
  case "${rel}" in matugen/*|hypr/wallpapers/*) continue ;; esac
  sed "s|${tmp}|@HOME@|g" "${f}" > "${out}/${rel//\//__}"
done < <(find "${tmp}" -type f)
# the shipped login-screen CSS (used until the first wallpaper sync) comes from the same run
cp "${out}/sakura__regreet.css" system/etc/greetd/regreet.css
ls "${out}"
