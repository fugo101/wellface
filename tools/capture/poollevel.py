"""Check the 360 px snap-boundary captures against the design's pool levels."""

from __future__ import annotations

import argparse
import runpy
from pathlib import Path

from PIL import Image

SCENARIOS = runpy.run_path(str(Path(__file__).with_name("scenarios.py")))
DEVICE = "fr265s"
SIZE = SCENARIOS["DEVICE_SIZES"][DEVICE]


def pool_level(screen: Image.Image, center: int, radius: int) -> int:
    """Read the first row with a run of pool fill beside any painted waterline."""
    if screen.width != screen.height or screen.width % SIZE:
        raise ValueError(f"expected a square screen at a whole multiple of {SIZE} px")
    screen = screen.convert("RGB").resize((SIZE, SIZE), Image.Resampling.BOX)
    pixels = screen.load()
    # Two rows inside the bottom of the well, below the capsule and all
    # eight levels. Sampling the capture handles display color conversion.
    bottom = center + radius - 2
    fill = pixels[center, bottom]
    left, right = center - radius // 2, center + radius // 2
    for y in range(center, bottom + 1):
        run = 0
        for x in range(left, right):
            run = run + 1 if pixels[x, y] == fill else 0
            if run == 3:
                if y == center:
                    raise ValueError("no pool edge below the center")
                return y
    raise ValueError("no pool edge found")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("--crop", metavar="L,T,R,B", help="screen bounds in capture pixels")
    args = parser.parse_args()
    try:
        crop = tuple(map(int, args.crop.split(","))) if args.crop else None
        if crop is not None:
            left, top, right, bottom = crop
            if not (0 <= left < right and 0 <= top < bottom):
                raise ValueError
    except ValueError:
        parser.error("--crop needs nonnegative bounds with L < R and T < B")

    spec = SCENARIOS["read_spec"]()
    geometry = spec["constants"]
    center = geometry["center"][str(SIZE)]
    radius = geometry["well_radius"][str(SIZE)]
    levels = spec["pool"]["levels"][str(SIZE)]
    failed = False
    for theme, frame, bb in SCENARIOS["capture_set"](spec, DEVICE):
        if bb is None:
            continue
        capture = args.out / DEVICE / theme / f"{frame}.png"
        try:
            with Image.open(capture) as image:
                if crop is not None and (crop[2] > image.width or crop[3] > image.height):
                    raise ValueError("--crop must lie inside the capture")
                measured = pool_level(image.crop(crop) if crop else image, center, radius)
        except (OSError, ValueError) as error:
            print(f"{capture}: {error}")
            failed = True
            continue
        expected = levels[bb]
        print(f"BB {bb}: measured y={measured}, design y={expected}, delta {measured - expected:+d} px")
        failed |= measured != expected
    return int(failed)


if __name__ == "__main__":
    raise SystemExit(main())
