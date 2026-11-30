Lists extracted from the versioned Hyprland 0.57.0 wiki (https://wiki.hypr.land/0.57.0/) on 2026-11-30.
Used by scripts/hypr-lint.lua to validate hyprland.lua without a running Hyprland:
config-options.txt (category.option), dispatchers.txt, animation-leaves.txt,
window-rule-keys.txt, layer-rule-keys.txt, bind-flags.txt, gesture-keys.txt.

hyprlock.txt, hypridle.txt, hyprpaper.txt are plain-text copies of the matching
wiki pages (hypr-ecosystem/user/*). scripts/verify.sh checks that every
`key = value` used in config/hypr/hypr{lock,idle,paper}.conf appears there.
