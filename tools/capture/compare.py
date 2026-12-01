"""Compares simulator captures pixel by pixel (scripts/capture.sh --compare).

Usage: compare.py <before dir> <after dir> [<capture>...]
A capture is a path relative to both folders, without ".png" (for example
fr265/mint/frame1, as scripts/capture.sh lays them out, or just frame1 for two
flat folders). Without any, every PNG under <after dir> is compared.
Prints the number of differing pixels per capture, ignoring the window's
title bar and status bar (the status bar shows the app's memory use), or
that the two sizes differ, then a total line. Exits 1 if any capture differs or is missing (or none is found),
2 on a usage error, else 0.
"""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageChops

# Rows ignored at the top (title bar) and bottom (status bar), as a fraction
# of the capture's height, so they hold at any display scale.
TOP = 0.035
BOTTOM = 0.035


def differing_pixels(a: Image.Image, b: Image.Image) -> int:
    top, bottom = int(a.height * TOP), int(a.height * (1 - BOTTOM))
    box = (0, top, a.width, bottom)
    # The largest difference of the three channels: a grayscale conversion
    # would hide a small difference in blue (weighted 0.114) or red.
    red, green, blue = ImageChops.difference(a.crop(box), b.crop(box)).split()
    diff = ImageChops.lighter(ImageChops.lighter(red, green), blue)
    return sum(diff.histogram()[1:])  # every pixel whose difference is not 0


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__, file=sys.stderr)
        return 2
    before, after = Path(sys.argv[1]), Path(sys.argv[2])
    captures = sys.argv[3:] or sorted(
        p.relative_to(after).with_suffix("").as_posix() for p in after.rglob("*.png")
    )
    if not captures:
        print(f"no captures found under {after}")
        return 1
    failed = 0
    for capture in captures:
        a, b = before / f"{capture}.png", after / f"{capture}.png"
        if not a.exists() or not b.exists():
            print(f"{capture}: missing capture")
            failed += 1
            continue
        image_a = Image.open(a).convert("RGB")
        image_b = Image.open(b).convert("RGB")
        if image_a.size != image_b.size:
            # Usually the simulator window at another display scale, not a
            # rendering change.
            (wa, ha), (wb, hb) = image_a.size, image_b.size
            print(f"{capture}: size differs ({wa}x{ha} before, {wb}x{hb} after)")
            failed += 1
            continue
        count = differing_pixels(image_a, image_b)
        print(f"{capture}: {'identical' if count == 0 else f'{count} pixels differ'}")
        if count:
            failed += 1
    if failed:
        print(f"{failed} of {len(captures)} captures differ or are missing")
        return 1
    print(f"all {len(captures)} captures identical")
    return 0


if __name__ == "__main__":
    sys.exit(main())
