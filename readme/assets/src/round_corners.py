#!/usr/bin/env python3
"""Round the corners of the exported diagram PNGs to match the banner (20 px radius, transparent outside)."""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

RADIUS = 20


def round_corners(path: Path) -> None:
    image = Image.open(path).convert("RGBA")
    mask = Image.new("L", image.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, image.width - 1, image.height - 1), RADIUS, fill=255)
    image.putalpha(mask)
    image.save(path)


if __name__ == "__main__":
    for name in sys.argv[1:] or [str(p) for p in Path(__file__).resolve().parent.parent.glob("*.png")]:
        round_corners(Path(name))
        print(name)
