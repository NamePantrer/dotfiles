# Wallpapers

Twenty-four scenes, 1920x1080 (the laptop panel's native size), in `config/hypr/wallpapers/`.
`sakura-theme set/next/random/pick` runs matugen on the file that was just shown, so the
bar, control centre, OSD, launcher, borders, kitty, GTK/Qt, btop, lock and the login
screen all take one palette from that picture. A new file in this directory is picked up
by the switcher with no other wiring; add a `zones.json` entry if the clock should avoid
a particular part of it.

Licence for every file is also in `config/hypr/wallpapers/LICENCE`.

| File | Scene | Source / licence |
|---|---|---|
| `01-sakura-torii.png` | torii gate and cherry tree at dusk | original, made for this repo |
| `02-neon-alley.png` | rainy neon alley, Tokyo skyline | original, made for this repo |
| `03-fuji-sunset.png` | Mount Fuji and pagoda at sunset | original, made for this repo |
| `04-bamboo-shrine.png` | bamboo forest shrine | original, made for this repo |
| `05-winter-pagoda.png` | snowy pagoda under a full moon | original, made for this repo |
| `06-autumn-temple.png` | temple and red bridge in autumn | original, made for this repo |
| `07-night-train.png` | night train on a bridge under the moon | original, made for this repo |
| `08-rain-shrine.png` | rainy shrine and red torii | original, made for this repo |
| `09-onsen-steam.png` | snowy onsen and steam | original, made for this repo |
| `10-star-ferry.png` | boat under the milky way | original, made for this repo |
| `11-fox-mask.png` | fox mask and a tunnel of torii | original, made for this repo |
| `12-tea-house.png` | tea house in a bamboo grove | original, made for this repo |
| `13-koi-pond.png` | koi pond and red bridge | original, made for this repo |
| `14-snow-torii.png` | snowy torii tunnel | original, made for this repo |
| `15-neon-ramen.png` | neon ramen shop in the rain | original, made for this repo |
| `16-violet-bridge.png` | moonlit bridge and pagoda | original, made for this repo |
| `17-ember-forest.png` | campfire in a pine forest | original, made for this repo |
| `18-lantern-street.png` | lanterns over a wet street | original, made for this repo |
| `19-sea-sunrise.png` | sea stacks at sunrise | original, made for this repo |
| `20-dusk-cat.png` | dusk alley and a cat | original, made for this repo |
| `21-festival-gold.png` | festival stalls under fireworks | original, made for this repo |
| `22-mist-ridge.png` | ridgelines in the mist | original, made for this repo |
| `23-library-window.png` | library window open on the night | original, made for this repo |
| `24-comet-roof.png` | comet over rooftops and a pagoda | original, made for this repo |

`01`–`06` were painted for this repository (no third-party picture) and snapped to the
pixel grid with `scripts/pixelize.py`: downscale to 480x270, quantize to 48 colours
(median cut, no dithering), scale back up 4x with nearest neighbour.

`07`–`24` are pixel art generated for this repository on that same grid. Same terms as
`01`–`06`: original, no third-party image, redistribution allowed with these dotfiles.

## Desktop clock safe zones

`zones.json` lists, per wallpaper, areas (fractions of the screen) where the desktop
clock may sit without covering the subject. For `07`–`24` those areas are sky or another
empty, low-detail part of the picture, clear of the train, torii, moon, boat, and so on.
The clock stays in the first zone of the current wallpaper and only slides (1.5 s) when
the wallpaper changes. It picks a dark or light tone from the brightness under it. A
wallpaper with no entry falls through to `sakura-zones` (low edge density, away from the
most salient region).

## Use your own

1. `scripts/pixelize.py my.jpg config/hypr/wallpapers/25-my-scene.png` (optional, for the
   pixel look; any PNG/JPG works).
2. `sakura-theme set config/hypr/wallpapers/25-my-scene.png` sets it and recolours
   everything. `SUPER+SHIFT+W` opens the picker; the picker's last entry toggles the
   30-minute random rotation (`sakura-wallpaper.timer`).
