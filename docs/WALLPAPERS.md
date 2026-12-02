# Wallpapers

Twenty-four scenes, 1920x1080 (the laptop panel's native size), in `config/hypr/wallpapers/`.
`sakura-theme set/next/random/pick` runs matugen on the file that was just shown, so the
bar, control centre, OSD, launcher, borders, kitty, GTK/Qt, btop, lock and the login
screen all take one palette from that picture. A new file in this directory is picked up
by the switcher with no other wiring; add a `zones.json` entry if the clock should avoid
a particular part of it.

Licence for every file is also in `config/hypr/wallpapers/LICENCE`.

| File | Scene | Palette it is built around | Source / licence |
|---|---|---|---|
| `01-sakura-torii.png` | torii gate and cherry tree at dusk | pink (also the fallback palette) | original, made for this repo |
| `02-neon-alley.png` | rainy neon alley, Tokyo skyline | periwinkle blue | original, made for this repo |
| `03-fuji-sunset.png` | Mount Fuji and pagoda at sunset | peach / orange | original, made for this repo |
| `04-bamboo-shrine.png` | bamboo forest shrine | green | original, made for this repo |
| `05-winter-pagoda.png` | snowy pagoda under a full moon | ice blue | original, made for this repo |
| `06-autumn-temple.png` | temple and red bridge in autumn | warm orange | original, made for this repo |
| `07-night-train.png` | night train, moon | indigo | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `08-rain-shrine.png` | torii in the rain | blue-grey | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `09-onsen-steam.png` | bath house and steam | cedar / amber | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `10-star-ferry.png` | boat under stars | navy / gold | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `11-fox-mask.png` | fox mask on a stand | vermilion | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `12-tea-house.png` | tea house in bamboo | matcha | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `13-koi-pond.png` | koi under a bridge | teal | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `14-snow-torii.png` | red torii in snow | ice / red | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `15-neon-ramen.png` | ramen shop at night | magenta / cyan | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `16-violet-bridge.png` | arched bridge, moon | violet | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `17-ember-forest.png` | trees over embers | green / orange | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `18-lantern-street.png` | a street of lanterns | red-orange | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `19-sea-sunrise.png` | sea stacks at sunrise | peach / sea blue | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `20-dusk-cat.png` | cat in a dusk alley | purple | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `21-festival-gold.png` | lanterns over a crowd | gold / navy | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `22-mist-ridge.png` | ridgelines in mist | pale blue | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `23-library-window.png` | lit library window | lamp amber | `scripts/generate-wallpapers.py`, CC0-1.0 |
| `24-comet-roof.png` | comet over rooftops | deep blue / gold | `scripts/generate-wallpapers.py`, CC0-1.0 |

`01`–`06` were painted for this repository (no third-party picture) and snapped to the
pixel grid with `scripts/pixelize.py`: downscale to 480x270, quantize to 48 colours
(median cut, no dithering), scale back up 4x with nearest neighbour. They may be
redistributed with these dotfiles.

`07`–`24` are drawn by `scripts/generate-wallpapers.py` directly on that 480x270 grid
(a fixed palette per scene, no downloaded art) and scaled 4x the same way. They are
dedicated to the public domain under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
Re-run the script from the repo root to regenerate them; it also refreshes their
`zones.json` entries and leaves `01`–`06` alone.

## Desktop clock safe zones

`zones.json` lists, per wallpaper, areas (fractions of the screen) where the desktop
clock may sit without covering the subject. The clock stays in the first zone of the
current wallpaper and only slides (1.5 s) when the wallpaper changes. It picks a dark
or light tone from the brightness under it. A wallpaper with no entry falls through to
`sakura-zones` (low edge density, away from the most salient region).

## Use your own

1. `scripts/pixelize.py my.jpg config/hypr/wallpapers/25-my-scene.png` (optional, for the
   pixel look; any PNG/JPG works).
2. `sakura-theme set config/hypr/wallpapers/25-my-scene.png` sets it and recolours
   everything. `SUPER+SHIFT+W` opens the picker; the picker's last entry toggles the
   30-minute random rotation (`sakura-wallpaper.timer`).
