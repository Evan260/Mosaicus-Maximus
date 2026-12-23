"""Traces the workshop's clickable pieces by hand, so their hover outline and click area follow the furniture itself.

Run: python tools/art/make_workshop_shapes.py [--preview OUT.png]
Writes game/assets/art/workshop/<piece>_shape.png beside each piece the game outlines; workshop.gd uses a piece's shape
for its outline and click area when there is one. --preview draws every traced piece over the room as the game lights
it on hover, eight times over, to check a shape against the painting before the game uses it.

A piece's own picture is cut out of the painted room by what changed when it was painted in, and the painting also
changed the floor and the shadows round it, so its edge wanders over floor and shadow. The outline follows the
picture's edge unless the piece has a shape here. Each shape is rectangles (or the basket's oval) in the piece's own painted pixels (half its
stored size, from its top-left corner, the end of each range not included), set against the painting: every straight
edge of the furniture is one rectangle side, and a slanted one is a step per painted row.
Rerun this after make_workshop_layers.py, since a piece cut again may sit differently in its picture.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "game/assets/art/workshop"
SCALE = 2
# The colour the game's outline is drawn in (glow_outline.gdshader's edge).
EDGE = (255, 219, 128)
SHAPES = {
    "board": [
        (1, 1, 43, 33),     # the frame; the strips right of it and under it are its shadow on the wall
    ],
    "scrolls": [
        (1, 1, 25, 30),     # the rack and the tops of its posts; the row under it is its shadow
    ],
    "shelves": [
        (1, 1, 36, 77),     # the cabinet, top to base; right of it is its shadow on the wall and floor
    ],
    "bench": [
        (2, 3, 51, 12),     # the top with its tools, and its front edge
        (4, 12, 48, 22),    # the legs and the shelf between them; the dark right of them is shadow on the wall
        (4, 22, 8, 24),     # the feet
        (44, 22, 49, 24),
    ],
    "table": [
        # The top, its left side sloping in toward the back a step a row
        (11, 9, 67, 10), (10, 10, 67, 11), (9, 11, 67, 12), (9, 12, 68, 13), (8, 13, 68, 14), (7, 14, 69, 15),
        (7, 15, 70, 16), (6, 16, 70, 17), (6, 17, 71, 18), (5, 18, 71, 19), (5, 19, 72, 21),
        (3, 21, 73, 22), (2, 22, 74, 23), (1, 23, 75, 26), (2, 26, 74, 27),    # its front edge
        (6, 27, 70, 28), (10, 28, 69, 31),    # the rail under it
        (9, 31, 16, 44),                      # the left legs and their feet
        (59, 31, 66, 44),                     # the right legs
    ],
    # The basket is clicked, never outlined: an oval round its rim.
    "bed": [
        ("ellipse", 2, 1, 76, 29),
    ],
}


def shape_image(name, size):
    """The piece's shape at its stored size, opaque inside."""
    mask = np.zeros((size[1], size[0]), np.uint8)
    for part in SHAPES[name]:
        if part[0] == "ellipse":
            x0, y0, x1, y1 = part[1:]
            ys, xs = np.mgrid[0:y1 - y0, 0:x1 - x0]
            cx, cy = (x1 - x0 - 1) / 2, (y1 - y0 - 1) / 2
            inside = ((xs - cx) / ((x1 - x0) / 2)) ** 2 + ((ys - cy) / ((y1 - y0) / 2)) ** 2 <= 1
            mask[y0 * SCALE:y1 * SCALE, x0 * SCALE:x1 * SCALE] = np.kron(inside, np.ones((SCALE, SCALE))) * 255
        else:
            x0, y0, x1, y1 = part
            mask[y0 * SCALE:y1 * SCALE, x0 * SCALE:x1 * SCALE] = 255
    rgba = np.zeros((size[1], size[0], 4), np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = mask
    return rgba


def lit(piece, shape):
    """The piece as the game draws it under the mouse: a little brighter inside its shape, with a one-pixel outline
    round the shape, drawn only within the picture's own box, as the shader does."""
    inside = shape[..., 3] > 127
    near = np.zeros_like(inside)
    near[1:] |= inside[:-1]
    near[:-1] |= inside[1:]
    near[:, 1:] |= inside[:, :-1]
    near[:, :-1] |= inside[:, 1:]
    edge = near & ~inside
    out = piece.astype(np.float64).copy()
    bright = np.minimum(out[..., :3] * 1.18 + 0.03 * 255, 255)
    out[..., :3] = np.where(inside[..., None], bright, out[..., :3])
    out[edge, :3] = EDGE
    out[edge, 3] = 255
    return out.astype(np.uint8)


def main():
    layers = json.loads((ART / "layers.json").read_text())
    rx, ry = layers["room"][:2]
    room = Image.open(ART / "room.png").convert("RGBA")
    preview = room.copy()
    for name in SHAPES:
        picture = Image.open(ART / f"{name}.png").convert("RGBA")
        x, y, w, h = layers[name]
        if picture.size != (w, h):
            sys.exit(f"{name}.png is {picture.size}, layers.json says {(w, h)}")
        shape = shape_image(name, picture.size)
        for part in SHAPES[name]:
            x0, y0, x1, y1 = part[-4:]
            if x0 < 1 or y0 < 1 or x1 * SCALE > w - SCALE or y1 * SCALE > h - SCALE:
                sys.exit(f"{name}: {(x0, y0, x1, y1)} reaches the picture's edge, where the outline cannot be drawn")
        Image.fromarray(shape).save(ART / f"{name}_shape.png")
        preview.alpha_composite(Image.fromarray(lit(np.asarray(picture), shape)), (x - rx, y - ry))
        print(f"wrote {name}_shape.png")
    if "--preview" in sys.argv:
        out = sys.argv[sys.argv.index("--preview") + 1]
        preview.resize((preview.width * 4, preview.height * 4), Image.NEAREST).save(out)
        print("preview:", out)


if __name__ == "__main__":
    main()
