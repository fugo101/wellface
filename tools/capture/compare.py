"""Compares simulator captures pixel by pixel (scripts/capture.sh --compare).

Usage: compare.py [--tolerance N] <before dir> <after dir> [<capture>...]
A capture is a path relative to both folders, without ".png" (for example
fr265/mint/frame1, as scripts/capture.sh lays them out, or just frame1 for two
flat folders). Without any, every PNG under <after dir> is compared.
Prints the number of differing pixels per capture, ignoring the window's
title bar and status bar (the status bar shows the app's memory use) and its
one-point frame at the left and right edges (drawn differently while the
window is active or not), or that the two sizes differ, then a total line.
A pixel differs when any channel changes by more than N (default 0).
Exits 1 if any capture differs or is missing (or none is found), 2 on a
usage error, else 0.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

from PIL import Image, ImageChops

# Rows ignored at the top (title bar) and bottom (status bar), as a fraction
# of the capture's height, so they hold at any display scale.
TOP = 0.035
BOTTOM = 0.035
# Columns ignored at the left and right edges, in points: the window frame,
# which only shows whether the window is active.
SIDE = 1


def scale(image: Image.Image) -> int:
    """Pixels per point: screencapture writes 72 dpi per point of scale."""
    dpi = image.info.get("dpi", (72, 72))[0]
    return max(1, round(float(dpi) / 72))


def differing_pixels(a: Image.Image, b: Image.Image, side: int, tolerance: int = 0) -> int:
    top, bottom = int(a.height * TOP), int(a.height * (1 - BOTTOM))
    box = (side, top, a.width - side, bottom)
    # The largest difference of the three channels: a grayscale conversion
    # would hide a small difference in blue (weighted 0.114) or red.
    red, green, blue = ImageChops.difference(a.crop(box), b.crop(box)).split()
    diff = ImageChops.lighter(ImageChops.lighter(red, green), blue)
    return sum(diff.histogram()[tolerance + 1:])


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--tolerance", type=int, default=0, metavar="N",
                        help="maximum allowed difference in each RGB channel (0–255, default 0)")
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("captures", nargs="*", metavar="capture")
    args = parser.parse_args()
    if not 0 <= args.tolerance <= 255:
        parser.error("--tolerance must be between 0 and 255")
    before, after = args.before, args.after
    captures = args.captures or sorted(
        p.relative_to(after).with_suffix("").as_posix() for p in after.rglob("*.png")
    )
    if not captures:
        print(f"no captures found under {after}")
        return 1
    failed = 0
    match = f"within tolerance {args.tolerance}" if args.tolerance else "identical"
    for capture in captures:
        a, b = before / f"{capture}.png", after / f"{capture}.png"
        if not a.exists() or not b.exists():
            print(f"{capture}: missing capture")
            failed += 1
            continue
        with Image.open(a) as file_a, Image.open(b) as file_b:
            side = SIDE * scale(file_a)
            image_a, image_b = file_a.convert("RGB"), file_b.convert("RGB")
        if image_a.size != image_b.size:
            # The simulator window on displays of different scales, not a
            # rendering change.
            (wa, ha), (wb, hb) = image_a.size, image_b.size
            print(
                f"{capture}: size differs ({wa}x{ha} before, {wb}x{hb} after): "
                "captured at different display scales: rerun the base"
            )
            failed += 1
            continue
        count = differing_pixels(image_a, image_b, side, args.tolerance)
        print(f"{capture}: {match if count == 0 else f'{count} pixels differ'}")
        if count:
            failed += 1
    if failed:
        print(f"{failed} of {len(captures)} captures differ or are missing")
        return 1
    print(f"all {len(captures)} captures {match}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
