#!/usr/bin/env python3
"""trace-avatar - trace the GitHub avatar into a coarse character grid (dev tool).

Prints the cup silhouette and colour regions of config/fastfetch/avatar.png on a
38x21 cell grid (one letter per cell: R red, G green, B blue/purple, W cream,
g grey, . dark inside, space outside). This is the reference the hand-cleaned
config/fastfetch/avatar-art.json was drawn from; it is not used at runtime.

Steps: crop to the cup, threshold the neon outline, flood-fill the outside from
the image border, keep the component under the cup centre (drops the matrix
rain and the floating blobs), open the mask, then classify each cell by hue.

Usage: scripts/trace-avatar.py [avatar.png]   (needs python-pillow, python-numpy)
"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

COLS, ROWS = 38, 21
CROP = (0.20, 0.11, 0.86, 0.87)        # cup bounding box as fractions of the avatar


def cup_mask(crop):
    v = np.asarray(crop.convert("HSV"))[..., 2]
    bright = Image.fromarray(((v > 115) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))
    w, h = bright.size
    seeds = [(x, y) for x in range(0, w, 3) for y in (0, h - 1)] + [(x, y) for y in range(0, h, 3) for x in (0, w - 1)]
    for s in seeds:
        if bright.getpixel(s) == 0:
            ImageDraw.floodfill(bright, s, 100)
    inside = Image.fromarray(((np.asarray(bright) != 100) * 255).astype(np.uint8)).copy()
    ImageDraw.floodfill(inside, (w // 2, int(h * 0.6)), 128)
    cup = Image.fromarray(((np.asarray(inside) == 128) * 255).astype(np.uint8))
    return cup.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MaxFilter(5))


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else "config/fastfetch/avatar.png"
    im = Image.open(src).convert("RGB")
    w, h = im.size
    crop = im.crop(tuple(int(f * s) for f, s in zip(CROP, (w, h, w, h))))
    mask = np.asarray(cup_mask(crop)).astype(float) / 255
    hsv = np.asarray(crop.convert("HSV")).astype(float) / 255
    cw, ch = crop.size[0] / COLS, crop.size[1] / ROWS
    for r in range(ROWS):
        line = ""
        for q in range(COLS):
            ys, ye, xs, xe = int(r * ch), int((r + 1) * ch), int(q * cw), int((q + 1) * cw)
            m = mask[ys:ye, xs:xe]
            if m.mean() < 0.5:
                line += " "
                continue
            px = hsv[ys:ye, xs:xe][m > 0.5]
            hh, ss, vv = px[:, 0], px[:, 1], px[:, 2]
            share = {
                "R": (((hh < 0.05) | (hh > 0.93)) & (ss > 0.45) & (vv > 0.35)).mean(),
                "G": ((hh > 0.18) & (hh < 0.45) & (ss > 0.4) & (vv > 0.35)).mean(),
                "B": ((hh > 0.5) & (hh < 0.88) & (ss > 0.35) & (vv > 0.35)).mean(),
                "W": ((ss < 0.3) & (vv > 0.62)).mean(),
                "g": ((ss < 0.3) & (vv > 0.3) & (vv <= 0.62)).mean(),
            }
            k = max(share, key=share.get)
            line += k if share[k] > 0.25 else "."
        print(line.rstrip())
    return 0


if __name__ == "__main__":
    sys.exit(main())
