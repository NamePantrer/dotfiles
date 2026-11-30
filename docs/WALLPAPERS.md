# Wallpapers: pixel-art Japan

Six original scenes, 1920x1080 (the laptop panel's native size), in `config/hypr/wallpapers/`:

| File | Scene | Palette it produces (matugen) |
|---|---|---|
| `01-sakura-torii.png` | torii gate and cherry tree at dusk | pink (also the fallback palette) |
| `02-neon-alley.png` | rainy neon alley, Tokyo skyline | periwinkle blue |
| `03-fuji-sunset.png` | Mount Fuji and pagoda at sunset | peach / orange |
| `04-bamboo-shrine.png` | bamboo forest shrine | green |
| `05-winter-pagoda.png` | snowy pagoda under a full moon | ice blue |
| `06-autumn-temple.png` | temple and red bridge in autumn | warm orange |

## How they were made

The scenes were AI-generated for this repo (no third-party photos or artwork), then turned
into true pixel art with `scripts/pixelize.py`: downscale to a 480x270 logical grid, quantize
to 48 colours (median cut, no dithering), scale back up 4x with nearest neighbour, so every
logical pixel is a crisp 4x4 block. `scripts/verify.sh` checks the size and the block grid.

## Desktop clock safe zones

`zones.json` lists, per wallpaper, hand-picked areas (fractions of the screen) where the
desktop clock may sit without covering the scene's subject (torii, Fuji, pagoda, ...). The
clock stays still in the first zone of the current wallpaper (no idle drift); only when the
wallpaper changes does it slide (1.5 s) to the first zone of the new one. It picks a dark or
light tone from the brightness under it. For a wallpaper without an entry, `sakura-zones` finds calm areas automatically
(low edge density, away from the most salient region).

## Use your own

1. `scripts/pixelize.py my.jpg config/hypr/wallpapers/07-my-scene.png` (optional, for the
   pixel look; any PNG/JPG works).
2. `sakura-theme set config/hypr/wallpapers/07-my-scene.png` - sets it and re-colours
   everything. `SUPER+SHIFT+W` opens the picker; the picker's last entry toggles the
   30-minute random rotation (`sakura-wallpaper.timer`).
