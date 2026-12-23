"""Cuts the workshop's furniture out of the painted room, one layer a piece, so the game can light each up on hover.

Run: python tools/art/make_workshop_layers.py [--debug OUT.png] [--outlines OUT.png]
Reads tools/art/sources/workshop_room.png (the room, painted in one piece at its full width) and the paintings in
tools/art/sources/workshop/ made by make_workshop.sh; writes game/assets/art/workshop/room.png, a picture per piece,
and layers.json with where each sits.

The room is painted at its full width in one go, so there are no margins to build and nothing is joined: the game
frames the middle of it (SIDE in from each side and TOP down from the top) and the rest shows on a wider window.
Each piece is cut against the painting it was added to, not against the empty room, so a piece whose patch overlaps
one painted earlier takes only what it added itself.
"""
import json
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "tools/art/sources"
D = SRC / "workshop"
OUT = ROOT / "game/assets/art/workshop"
SCALE = 2
PAD = 2
# Where the game's 480 by 270 view sits in the painting; the rest of it shows only on a wider window.
SIDE, TOP = 52, 16
THRESHOLD = 26
# Each piece: the painting it was added in, and the one before it.
PIECES = [
    ("board", "step1", "step0"),
    ("scrolls", "step2", "step1"),
    ("shelves", "step3", "step2"),
    ("bench", "step4", "step3"),
    ("plants", "up_plants", "step6"),
    ("amphorae", "up_amphorae", "step6"),
    ("lamps", "up_lamps", "step6"),
    ("bed", "step6", "step5"),
    ("table", "step5", "step4"),
]
# The lamps' flames, and how far the glow painted round each reaches.
FLAMES = [(134, 30), (203, 33)]
FLAME_REACH = 7
# The view outdoors, which the lamps' light never reaches: the doorway and the window.
OUTDOORS = [(95, 40, 134, 133), (215, 38, 252, 82)]


def silhouette(painted, before, area):
    diff = np.abs(painted.astype(np.int16) - before.astype(np.int16)).max(axis=2)
    keep = ((diff > THRESHOLD) & area).astype(np.uint8)
    keep = cv2.morphologyEx(keep, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
    n, labels, stats, _ = cv2.connectedComponentsWithStats(keep, 8)
    largest = max([stats[i][4] for i in range(1, n)], default=0)
    for i in range(1, n):
        if stats[i][4] < max(12, largest * 0.08):
            keep[labels == i] = 0
    # Holes inside a piece are pixels that happen to match the wall; they belong to the piece.
    flood = keep.copy()
    h, w = flood.shape
    cv2.floodFill(flood, np.zeros((h + 2, w + 2), np.uint8), (0, 0), 1)
    keep = keep | (1 - flood)
    return (keep > 0) & area


def sky_and_sun(room):
    """Where the sky shows through the doorway and the window, cut out so the game draws its own; and how sunlit each
    pixel is, from 0 to 255, so the painted sunlight can fade at night."""
    # as int16: in uint8 "r + 20" wraps round for a bright pixel and almost everything then reads as sky
    wide = room.astype(np.int16)
    r, g, b = wide[..., 0], wide[..., 1], wide[..., 2]
    sky = ((b > r + 20) & (b > 120)).astype(np.uint8)
    sky = (cv2.morphologyEx(sky, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8)) > 0) & (0.299 * r + 0.587 * g + 0.114 * b > 90)
    light = 0.299 * r + 0.587 * g + 0.114 * b
    rows = np.arange(room.shape[0])[:, None]
    # The wall ends where the floor starts; the two are lit to different brightness, so each has its own scale.
    wall = np.clip((light - 196.0) / 32.0, 0.0, 1.0)
    floor = np.clip((light - 150.0) / 32.0, 0.0, 1.0) * (r > 170)
    sun = np.where(rows < 118, wall, floor)
    for x0, y0, x1, y1 in OUTDOORS:
        sun[y0:y1, x0:x1] = 0
    sun[:4] = 0
    return sky, sun * 255


def flames_mask(painted, before):
    ys, xs = np.mgrid[0:painted.shape[0], 0:painted.shape[1]]
    lit = np.zeros(painted.shape[:2], bool)
    bright = painted.astype(np.int16).sum(axis=2)
    for fx, fy in FLAMES:
        near = (xs - fx) ** 2 + (ys - fy) ** 2 <= FLAME_REACH ** 2
        lit |= near & (bright > 500) & (bright - before.astype(np.int16).sum(axis=2) > 30)
    return lit


def save_padded(rgba, w, h, path):
    # A clear margin round each piece leaves room for the outline drawn when the mouse is over it.
    im = Image.fromarray(rgba).resize((w * SCALE, h * SCALE), Image.NEAREST)
    padded = Image.new("RGBA", (im.width + 2 * PAD, im.height + 2 * PAD), (0, 0, 0, 0))
    padded.paste(im, (PAD, PAD))
    padded.save(path)


def basket_front():
    """The basket's woven front wall, everything below the blanket, drawn over the dog so it lies inside the basket."""
    bed = np.asarray(Image.open(OUT / "bed.png").convert("RGBA")).copy()
    rgb = bed[..., :3].astype(np.int16)
    # The blanket's reds are far redder than the wicker's darkest browns, which a looser test takes for blanket.
    blanket = (rgb[..., 1] < 70) & (rgb[..., 0] - rgb[..., 1] > 95) & (bed[..., 3] > 0)
    if not blanket.any():
        Image.fromarray(bed).save(OUT / "bed_front.png")
        return
    rows = np.nonzero(blanket.any(axis=1))[0]
    middle = int(rows.mean())
    ys = np.arange(bed.shape[0])[:, None]
    lowest = np.where(blanket.any(axis=0), bed.shape[0] - 1 - np.argmax(blanket[::-1], axis=0), middle)
    padded = np.pad(lowest, 4, mode="edge")
    lowest = np.array([int(np.median(padded[x:x + 9])) for x in range(lowest.size)])
    bed[..., 3] = np.where(ys > lowest[None, :], bed[..., 3], 0)
    Image.fromarray(bed).save(OUT / "bed_front.png")


def main():
    room = np.asarray(Image.open(SRC / "workshop_room.png").convert("RGB"))
    OUT.mkdir(parents=True, exist_ok=True)
    h, w = room.shape[:2]
    sky, sun = sky_and_sun(room)
    rgba = np.dstack([room, np.where(sky, 0, 255).astype(np.uint8)])
    size = (w * SCALE, h * SCALE)
    Image.fromarray(rgba).resize(size, Image.NEAREST).save(OUT / "room.png")
    outside = np.zeros(sun.shape, np.uint8)
    for x0, y0, x1, y1 in OUTDOORS:
        outside[y0:y1, x0:x1] = 255
    Image.fromarray(np.dstack([sun.astype(np.uint8), outside, np.zeros(sun.shape, np.uint8)])).resize(
        size, Image.NEAREST).save(OUT / "room_sun.png")

    layers = {"room": [-SIDE * SCALE, -TOP * SCALE, size[0], size[1]]}
    debug = room.copy()
    for name, step, base in PIECES:
        painted = np.asarray(Image.open(D / f"{step}.png").convert("RGB"))
        before = np.asarray(Image.open(D / f"{base}.png").convert("RGB"))
        area = np.asarray(Image.open(D / f"mask_{name}.png").convert("L")) > 127
        keep = silhouette(painted, before, area)
        ys, xs = np.nonzero(keep)
        x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
        piece = np.zeros((y1 - y0, x1 - x0, 4), np.uint8)
        piece[..., :3] = painted[y0:y1, x0:x1]
        piece[..., 3] = keep[y0:y1, x0:x1] * 255
        if name == "lamps":
            # The flames and the glow round them go in a layer of their own, so the game shows them only while the
            # lamps are lit; unlit, the bare ceiling shows round each lamp.
            lit = flames_mask(painted, before) & keep
            flame = piece.copy()
            flame[..., 3] = lit[y0:y1, x0:x1] * 255
            save_padded(flame, x1 - x0, y1 - y0, OUT / "lamps_flame.png")
            piece[..., 3] = (keep & ~lit)[y0:y1, x0:x1] * 255
        save_padded(piece, x1 - x0, y1 - y0, OUT / f"{name}.png")
        layers[name] = [int(x0 - SIDE) * SCALE - PAD, int(y0 - TOP) * SCALE - PAD,
                        int(x1 - x0) * SCALE + 2 * PAD, int(y1 - y0) * SCALE + 2 * PAD]
        debug[keep] = painted[keep]
        print(f"{name}: {int(keep.sum())} pixels at {layers[name]}")
    (OUT / "layers.json").write_text(json.dumps(layers, indent=1))
    basket_front()
    if "--debug" in sys.argv:
        Image.fromarray(debug).resize((w * 3, h * 3), Image.NEAREST).save(sys.argv[sys.argv.index("--debug") + 1])


if __name__ == "__main__":
    main()
