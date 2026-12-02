#!/usr/bin/env python3
"""Draw the extra Sakura wallpapers.

Original pixel art for this repository, dedicated under CC0-1.0
(see config/hypr/wallpapers/LICENCE). Each scene is painted on a
480x270 grid with a small fixed palette, then scaled exactly 4x with
nearest-neighbour so every logical pixel is a crisp 4x4 block at
1920x1080. Nothing here is traced from a third-party image.

Re-run from the repo root:

    python3 scripts/generate-wallpapers.py
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "config" / "hypr" / "wallpapers"
ZONES = OUT / "zones.json"
W, H = 480, 270
ZONE = {"w": 0.25, "h": 0.1667}


def Z(x: float, y: float = 0.055) -> dict:
    return {"x": x, "y": y, **ZONE}


class Pix:
    def __init__(self, palette: list[tuple[int, int, int]]):
        self.pal = palette
        self.im = Image.new("RGB", (W, H), palette[0])
        self.px = self.im.load()

    def __call__(self, i: int) -> tuple[int, int, int]:
        return self.pal[i]

    def fill(self, i: int) -> None:
        c = self.pal[i]
        for y in range(H):
            for x in range(W):
                self.px[x, y] = c

    def rect(self, x: int, y: int, w: int, h: int, i: int) -> None:
        c = self.pal[i]
        x0, y0 = max(0, x), max(0, y)
        x1, y1 = min(W, x + w), min(H, y + h)
        for yy in range(y0, y1):
            for xx in range(x0, x1):
                self.px[xx, yy] = c

    def hline(self, x: int, y: int, w: int, i: int) -> None:
        self.rect(x, y, w, 1, i)

    def vline(self, x: int, y: int, h: int, i: int) -> None:
        self.rect(x, y, 1, h, i)

    def bands(self, y0: int, y1: int, colors: list[int]) -> None:
        n = len(colors)
        span = max(1, y1 - y0)
        for y in range(y0, min(H, y1)):
            self.rect(0, y, W, 1, colors[min(n - 1, (y - y0) * n // span)])

    def disc(self, cx: int, cy: int, r: int, i: int) -> None:
        c = self.pal[i]
        r2 = r * r
        for y in range(cy - r, cy + r + 1):
            if not 0 <= y < H:
                continue
            for x in range(cx - r, cx + r + 1):
                if 0 <= x < W and (x - cx) ** 2 + (y - cy) ** 2 <= r2:
                    self.px[x, y] = c

    def dot(self, x: int, y: int, i: int) -> None:
        if 0 <= x < W and 0 <= y < H:
            self.px[x, y] = self.pal[i]

    def tri(self, x: int, y: int, h: int, i: int, left: bool = True) -> None:
        """Right triangle of height h, growing downward from (x, y)."""
        for row in range(h):
            span = row + 1
            self.rect(x if left else x - span, y + row, span, 1, i)

    def save(self, name: str) -> None:
        big = Image.new("RGB", (W * 4, H * 4))
        src, dst = self.im.load(), big.load()
        for y in range(H):
            for x in range(W):
                c = src[x, y]
                x4, y4 = x * 4, y * 4
                for dy in range(4):
                    for dx in range(4):
                        dst[x4 + dx, y4 + dy] = c
        colors = big.getcolors(1 << 16) or []
        if len(colors) > 64:
            raise SystemExit(f"{name}: {len(colors)} colours (max 64)")
        big.save(OUT / name, optimize=True)
        print(f"  {name}: {len(colors)} colours")


def stars(p: Pix, pts: list[tuple[int, int]], i: int = 3) -> None:
    for x, y in pts:
        p.dot(x, y, i)
        p.dot(x + 1, y, i)


def moon(p: Pix, x: int, y: int, r: int, body: int, bite: int) -> None:
    p.disc(x, y, r, body)
    p.disc(x + r // 2, y - r // 5, r - 2, bite)


# --- scenes -----------------------------------------------------------------
# Palettes are ordered so index 0 is the colour used as the base fill.
# Clock zones sit in open sky, away from the subject.

def night_train() -> tuple[Pix, list[dict]]:
    p = Pix([(12, 16, 48), (22, 28, 78), (38, 46, 110), (232, 220, 170),
             (70, 78, 120), (20, 22, 36), (255, 196, 120), (140, 150, 190)])
    p.bands(0, 168, [0, 1, 2])
    p.rect(0, 168, W, H - 168, 5)
    p.rect(0, 188, W, 8, 4)
    moon(p, 390, 48, 18, 3, 1)
    stars(p, [(40, 30), (80, 55), (140, 24), (200, 48), (250, 20), (310, 36), (60, 90)])
    p.rect(40, 150, 400, 28, 5)          # train body
    p.rect(60, 138, 70, 16, 4)           # cabin
    for x in range(70, 420, 36):
        p.rect(x, 158, 16, 10, 6)
    p.disc(90, 178, 8, 4)
    p.disc(200, 178, 8, 4)
    p.disc(340, 178, 8, 4)
    p.disc(420, 178, 8, 4)
    return p, [Z(0.05), Z(0.36)]


def rain_shrine() -> tuple[Pix, list[dict]]:
    p = Pix([(28, 36, 48), (48, 60, 74), (70, 86, 98), (210, 200, 170),
             (90, 40, 36), (40, 48, 40), (230, 150, 60), (18, 22, 30)])
    p.bands(0, 200, [0, 1, 2])
    p.rect(0, 200, W, 70, 5)
    for x in range(8, W, 14):
        for y in range(20, 200, 18):
            p.vline(x, y + (x % 5), 8, 7)
    p.rect(200, 120, 16, 90, 4)          # torii posts
    p.rect(300, 120, 16, 90, 4)
    p.rect(176, 112, 164, 12, 4)
    p.rect(190, 100, 136, 8, 4)
    p.rect(248, 150, 20, 28, 6)          # lantern
    p.rect(244, 146, 28, 6, 3)
    return p, [Z(0.05), Z(0.62)]


def onsen_steam() -> tuple[Pix, list[dict]]:
    p = Pix([(48, 28, 24), (78, 46, 36), (120, 78, 52), (230, 170, 90),
             (200, 210, 200), (30, 40, 48), (90, 110, 120), (24, 16, 16)])
    p.bands(0, 150, [7, 0, 1])
    p.rect(0, 150, W, 120, 5)            # water
    p.rect(0, 168, W, 6, 6)
    p.rect(40, 90, 90, 70, 2)            # bath house
    p.rect(55, 108, 22, 22, 3)
    p.rect(90, 108, 22, 22, 3)
    p.tri(40, 70, 22, 1)
    p.rect(300, 100, 14, 60, 2)
    p.rect(292, 96, 30, 8, 3)            # lantern
    for y, x in ((40, 180), (55, 210), (30, 250), (48, 280)):
        p.disc(x, y, 10, 4)
        p.disc(x + 6, y + 4, 7, 4)
    return p, [Z(0.55, 0.06), Z(0.28, 0.05)]


def star_ferry() -> tuple[Pix, list[dict]]:
    p = Pix([(8, 14, 40), (16, 28, 64), (28, 48, 90), (240, 220, 160),
             (40, 50, 70), (220, 180, 80), (12, 16, 28), (180, 190, 210)])
    p.bands(0, 180, [0, 1, 2])
    p.rect(0, 180, W, 90, 4)
    p.hline(0, 196, W, 6)
    p.hline(0, 220, W, 1)
    moon(p, 80, 46, 16, 3, 1)
    stars(p, [(160, 30), (200, 50), (240, 22), (300, 40), (360, 28), (420, 55), (180, 80), (400, 90)], 3)
    p.rect(180, 150, 160, 28, 6)         # hull
    p.tri(180, 150, 28, 6, left=False)
    p.rect(250, 124, 8, 28, 5)
    p.tri(258, 110, 20, 5, left=False)
    p.rect(230, 158, 18, 8, 3)
    return p, [Z(0.40), Z(0.68)]


def fox_mask() -> tuple[Pix, list[dict]]:
    p = Pix([(16, 10, 18), (40, 16, 24), (180, 40, 36), (240, 200, 140),
             (20, 12, 16), (255, 230, 200), (90, 24, 28), (60, 30, 36)])
    p.bands(0, H, [0, 1])
    moon(p, 70, 50, 20, 5, 0)
    # mask
    p.disc(250, 140, 48, 2)
    p.tri(210, 100, 40, 2)
    p.tri(290, 100, 40, 2, left=False)
    p.disc(230, 132, 8, 4)
    p.disc(270, 132, 8, 4)
    p.dot(228, 132, 0)
    p.dot(268, 132, 0)
    p.rect(246, 150, 8, 14, 0)
    p.rect(220, 168, 60, 6, 6)
    p.rect(236, 40, 8, 50, 7)            # stand
    p.rect(220, 36, 40, 6, 3)
    return p, [Z(0.55, 0.06), Z(0.72, 0.08)]


def tea_house() -> tuple[Pix, list[dict]]:
    p = Pix([(150, 186, 140), (90, 130, 80), (46, 78, 48), (70, 48, 30),
             (230, 190, 110), (30, 50, 36), (200, 160, 80), (240, 230, 180)])
    p.bands(0, 120, [0, 1])
    p.rect(0, 120, W, 150, 2)
    for x in range(16, W, 28):
        p.rect(x, 40, 6, 160, 5)         # bamboo
        p.rect(x - 8, 70, 20, 4, 1)
        p.rect(x - 6, 110, 18, 4, 1)
    p.rect(250, 100, 120, 70, 3)         # house
    p.tri(250, 78, 24, 6)
    p.rect(250, 78, 120, 8, 6)
    p.rect(290, 122, 28, 28, 4)          # lit window
    p.rect(286, 118, 36, 6, 7)
    return p, [Z(0.06, 0.06)]


def koi_pond() -> tuple[Pix, list[dict]]:
    p = Pix([(150, 200, 196), (40, 110, 120), (20, 70, 84), (220, 90, 60),
             (240, 180, 80), (30, 40, 42), (230, 230, 220), (16, 50, 60)])
    p.bands(0, 90, [0, 1])
    p.rect(0, 90, W, 180, 2)
    for y in (110, 140, 170, 210, 240):
        p.hline(0, y, W, 7)
    p.rect(80, 70, 320, 8, 5)            # bridge
    p.rect(100, 78, 8, 30, 5)
    p.rect(360, 78, 8, 30, 5)
    p.disc(180, 180, 14, 3)              # koi
    p.tri(194, 172, 16, 3, left=False)
    p.disc(300, 210, 12, 4)
    p.tri(288, 202, 14, 4)
    p.disc(220, 150, 6, 6)
    return p, [Z(0.06), Z(0.70)]


def snow_torii() -> tuple[Pix, list[dict]]:
    p = Pix([(186, 206, 220), (150, 176, 196), (230, 236, 240), (176, 48, 52),
             (120, 140, 160), (90, 40, 44), (255, 255, 255), (70, 90, 110)])
    p.bands(0, 180, [0, 1])
    p.rect(0, 180, W, 90, 2)
    p.disc(400, 40, 14, 6)
    for x, y in ((30, 40), (80, 70), (140, 36), (200, 60), (260, 30)):
        p.dot(x, y, 6)
    p.rect(150, 90, 18, 110, 3)
    p.rect(300, 90, 18, 110, 3)
    p.rect(128, 82, 212, 14, 3)
    p.rect(140, 70, 188, 10, 5)
    p.rect(128, 78, 212, 6, 2)           # snow on the lintel
    return p, [Z(0.05), Z(0.36)]


def neon_ramen() -> tuple[Pix, list[dict]]:
    p = Pix([(18, 10, 28), (40, 16, 48), (255, 70, 140), (70, 230, 220),
             (255, 200, 120), (24, 16, 32), (90, 40, 70), (200, 210, 220)])
    p.bands(0, 160, [0, 1])
    p.rect(0, 160, W, 110, 5)
    p.rect(60, 70, 150, 100, 6)          # shop
    p.rect(80, 100, 40, 36, 4)
    p.rect(140, 100, 40, 36, 3)
    p.rect(70, 48, 130, 16, 2)           # sign
    p.rect(78, 54, 50, 6, 7)
    p.rect(250, 40, 8, 130, 1)           # pole
    p.rect(258, 50, 70, 28, 2)
    p.rect(266, 58, 40, 6, 4)
    for y in range(40, 150, 10):
        p.hline(200, y, 30, 7)           # steam
    return p, [Z(0.62, 0.05)]


def violet_bridge() -> tuple[Pix, list[dict]]:
    p = Pix([(36, 20, 64), (64, 36, 110), (110, 70, 160), (230, 220, 190),
             (40, 24, 60), (20, 16, 40), (180, 140, 200), (90, 60, 120)])
    p.bands(0, 150, [0, 1, 2])
    p.rect(0, 150, W, 120, 5)
    p.hline(0, 168, W, 6)
    moon(p, 400, 48, 16, 3, 1)
    # arch
    p.rect(80, 140, 320, 10, 4)
    for i, x in enumerate(range(90, 390, 20)):
        rise = 28 - abs(i - 7) * 3
        p.vline(x, 140 - max(rise, 4), max(rise, 4), 7)
    p.disc(240, 200, 10, 3)              # reflection
    p.hline(200, 214, 80, 6)
    return p, [Z(0.06), Z(0.34)]


def ember_forest() -> tuple[Pix, list[dict]]:
    p = Pix([(10, 16, 14), (18, 32, 24), (8, 14, 12), (220, 90, 30),
             (255, 170, 60), (40, 24, 16), (90, 50, 20), (30, 20, 14)])
    p.bands(0, 120, [0, 1])
    p.rect(0, 170, W, 100, 5)
    p.rect(0, 200, W, 20, 3)             # ember ground
    p.rect(0, 214, W, 8, 4)
    for x, h in ((40, 150), (70, 180), (110, 130), (300, 170), (340, 140), (390, 190), (430, 120)):
        p.rect(x, 210 - h, 16, h, 2)
        p.tri(x - 6, 210 - h - 24, 28, 1)
    p.disc(200, 196, 16, 4)
    p.disc(230, 190, 8, 3)
    stars(p, [(180, 30), (220, 18), (250, 40)], 4)
    return p, [Z(0.36, 0.05), Z(0.55, 0.05)]


def lantern_street() -> tuple[Pix, list[dict]]:
    p = Pix([(24, 12, 20), (48, 20, 28), (200, 40, 36), (255, 170, 70),
             (90, 30, 32), (16, 8, 12), (255, 210, 140), (60, 24, 28)])
    p.bands(0, 140, [5, 0, 1])
    p.rect(0, 180, W, 90, 4)
    p.rect(0, 200, W, 10, 7)
    moon(p, 420, 40, 12, 6, 0)
    for i, x in enumerate(range(36, 450, 52)):
        p.vline(x + 10, 70, 110, 4)
        p.rect(x, 86, 28, 22, 2)
        p.rect(x + 4, 92, 20, 10, 3)
        p.rect(x + 6, 108, 4, 16, 7)
    return p, [Z(0.05), Z(0.30)]


def sea_sunrise() -> tuple[Pix, list[dict]]:
    p = Pix([(255, 166, 120), (255, 120, 90), (90, 150, 190), (20, 70, 120),
             (255, 210, 150), (40, 50, 70), (255, 230, 190), (16, 40, 70)])
    p.bands(0, 150, [4, 0, 1])
    p.rect(0, 150, W, 120, 3)
    p.hline(0, 150, W, 6)
    p.hline(0, 170, W, 2)
    p.disc(240, 120, 28, 6)              # sun
    p.rect(0, 128, W, 22, 0)             # sun sits on the horizon band
    p.disc(240, 118, 26, 6)
    p.rect(300, 120, 36, 90, 5)          # stack
    p.rect(312, 100, 18, 30, 5)
    p.rect(80, 140, 50, 50, 7)
    p.rect(90, 128, 20, 20, 5)
    return p, [Z(0.05), Z(0.62, 0.06)]


def dusk_cat() -> tuple[Pix, list[dict]]:
    p = Pix([(40, 24, 64), (70, 40, 96), (250, 190, 120), (20, 14, 28),
             (90, 60, 110), (255, 220, 180), (30, 20, 40), (160, 120, 170)])
    p.bands(0, 160, [0, 1])
    p.rect(0, 180, W, 90, 6)
    p.rect(40, 80, 70, 110, 3)           # walls
    p.rect(300, 60, 90, 130, 3)
    p.rect(320, 90, 28, 36, 2)           # window
    p.rect(48, 100, 20, 28, 4)
    # cat
    p.rect(200, 168, 36, 16, 3)
    p.rect(220, 156, 18, 16, 3)
    p.tri(220, 148, 10, 3)
    p.tri(232, 148, 10, 3, left=False)
    p.dot(226, 162, 5)
    p.dot(232, 162, 5)
    p.hline(236, 174, 28, 3)             # tail
    stars(p, [(140, 30), (180, 50), (250, 24)], 5)
    return p, [Z(0.08), Z(0.55, 0.05)]


def festival_gold() -> tuple[Pix, list[dict]]:
    p = Pix([(10, 16, 48), (24, 32, 80), (230, 180, 60), (255, 220, 130),
             (40, 24, 30), (16, 20, 40), (180, 60, 50), (90, 110, 160)])
    p.bands(0, 130, [0, 1])
    p.rect(0, 190, W, 80, 5)
    stars(p, [(40, 24), (90, 40), (400, 30), (440, 55)], 3)
    p.hline(20, 70, 440, 4)
    for x in range(40, 450, 36):
        p.vline(x, 70, 16, 4)
        p.rect(x - 10, 86, 22, 16, 2)
        p.rect(x - 6, 90, 14, 8, 3)
    for x in range(70, 420, 28):
        p.rect(x, 200, 10, 28, 4)        # crowd
        p.rect(x, 196, 10, 6, 6 if x % 56 == 0 else 7)
    return p, [Z(0.06), Z(0.36)]


def mist_ridge() -> tuple[Pix, list[dict]]:
    p = Pix([(210, 220, 224), (170, 190, 200), (120, 150, 168), (80, 110, 130),
             (230, 234, 236), (60, 80, 90), (255, 255, 255), (100, 120, 130)])
    p.bands(0, 100, [4, 0])
    p.rect(0, 200, W, 70, 5)
    # ridges
    for x in range(0, W, 2):
        peak = 150 - int(40 * abs(((x / W) * 2 - 0.7)))
        p.vline(x, peak, 200 - peak, 3)
    for x in range(0, W, 2):
        peak = 175 - int(24 * abs(((x / W) * 2 - 1.3)))
        p.vline(x, max(peak, 120), 210 - max(peak, 120), 2)
    p.disc(380, 48, 12, 6)
    for x in range(0, W, 6):
        p.hline(x, 188, 3, 4)            # mist
    return p, [Z(0.06), Z(0.30)]


def library_window() -> tuple[Pix, list[dict]]:
    p = Pix([(12, 16, 32), (28, 36, 58), (70, 48, 30), (220, 160, 80),
             (40, 28, 20), (16, 20, 36), (240, 200, 140), (90, 70, 48)])
    p.bands(0, H, [0, 1])
    stars(p, [(30, 30), (70, 60), (420, 40), (450, 80)], 6)
    p.rect(90, 36, 300, 200, 4)          # frame
    p.rect(106, 52, 268, 168, 2)         # interior
    for y in range(64, 200, 28):
        p.rect(120, y, 100, 16, 7)       # shelves
        p.rect(124, y + 2, 10, 12, 3)
        p.rect(140, y + 2, 14, 12, 6)
        p.rect(160, y + 2, 8, 12, 3)
        p.rect(250, y, 100, 16, 7)
        p.rect(254, y + 2, 12, 12, 6)
        p.rect(274, y + 2, 10, 12, 3)
    p.rect(214, 150, 36, 70, 5)          # chair back
    p.rect(200, 80, 20, 28, 6)           # lamp glow
    p.disc(210, 74, 8, 3)
    return p, [Z(0.02, 0.05)]


def comet_roof() -> tuple[Pix, list[dict]]:
    p = Pix([(8, 10, 36), (16, 24, 64), (40, 48, 90), (255, 230, 180),
             (20, 22, 40), (255, 180, 90), (70, 80, 110), (12, 14, 28)])
    p.bands(0, 160, [0, 1, 2])
    p.rect(0, 160, W, 110, 4)
    # rooftops
    for x, w, h in ((0, 90, 70), (90, 70, 50), (160, 100, 80), (260, 80, 46), (340, 70, 64), (410, 70, 40)):
        p.rect(x, 220 - h, w, h, 7)
        p.rect(x + 8, 220 - h + 12, 8, 10, 6)
        p.rect(x + 24, 220 - h + 20, 8, 8, 3)
    # comet
    p.disc(300, 48, 6, 3)
    for i, dx in enumerate(range(8, 70, 4)):
        p.rect(300 - dx, 48 + i // 3, 4, 2, 5 if i < 6 else 6)
    stars(p, [(40, 28), (80, 50), (140, 24), (200, 40), (380, 30), (430, 55)], 3)
    return p, [Z(0.04), Z(0.16)]


SCENES: list[tuple[str, object]] = [
    ("07-night-train.png", night_train),
    ("08-rain-shrine.png", rain_shrine),
    ("09-onsen-steam.png", onsen_steam),
    ("10-star-ferry.png", star_ferry),
    ("11-fox-mask.png", fox_mask),
    ("12-tea-house.png", tea_house),
    ("13-koi-pond.png", koi_pond),
    ("14-snow-torii.png", snow_torii),
    ("15-neon-ramen.png", neon_ramen),
    ("16-violet-bridge.png", violet_bridge),
    ("17-ember-forest.png", ember_forest),
    ("18-lantern-street.png", lantern_street),
    ("19-sea-sunrise.png", sea_sunrise),
    ("20-dusk-cat.png", dusk_cat),
    ("21-festival-gold.png", festival_gold),
    ("22-mist-ridge.png", mist_ridge),
    ("23-library-window.png", library_window),
    ("24-comet-roof.png", comet_roof),
]


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    zones = json.loads(ZONES.read_text(encoding="utf-8"))
    for name, fn in SCENES:
        pix, zs = fn()
        pix.save(name)
        zones[name] = {"curated": True, "zones": zs}
    ZONES.write_text(json.dumps(zones, indent=2) + "\n", encoding="utf-8")
    print(f"zones: {ZONES}")


if __name__ == "__main__":
    main()
