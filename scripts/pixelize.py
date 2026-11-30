#!/usr/bin/env python3
"""Turn a painted image into true pixel art at 1920x1080.

Downscale to a 480x270 logical grid, quantize to a small palette
(no dithering), then scale back up 4x with nearest neighbour so every
logical pixel is a crisp 4x4 block.
Usage: pixelize.py SRC DST [--colors 48] [--grid 480x270]
"""
import argparse
from PIL import Image, ImageEnhance

ap = argparse.ArgumentParser()
ap.add_argument("src"); ap.add_argument("dst")
ap.add_argument("--colors", type=int, default=48)
ap.add_argument("--grid", default="480x270")
ap.add_argument("--out", default="1920x1080")
a = ap.parse_args()
gw, gh = map(int, a.grid.split("x")); ow, oh = map(int, a.out.split("x"))
im = Image.open(a.src).convert("RGB")
# cover-crop to 16:9
w, h = im.size; t = gw / gh
if w / h > t:
    nw = int(h * t); im = im.crop(((w - nw) // 2, 0, (w - nw) // 2 + nw, h))
elif w / h < t:
    nh = int(w / t); im = im.crop((0, (h - nh) // 2, w, (h - nh) // 2 + nh))
small = im.resize((gw, gh), Image.Resampling.BOX)
small = ImageEnhance.Color(small).enhance(1.08)
q = small.quantize(colors=a.colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
q.resize((ow, oh), Image.Resampling.NEAREST).save(a.dst, optimize=True)
