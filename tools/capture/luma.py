"""Print mean gamma luma as a percentage of full white over the screen disc."""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image


def mean_luma(screen: Image.Image) -> float:
    """Q67 uses Rec. 709 weights on the capture's gamma-encoded RGB values."""
    size = screen.width
    total = count = 0
    pixels = screen.convert("RGB").load()
    for y in range(size):
        dy = 2 * y + 1 - size
        for x in range(size):
            dx = 2 * x + 1 - size
            if dx * dx + dy * dy <= size * size:
                red, green, blue = pixels[x, y]
                total += 2126 * red + 7152 * green + 722 * blue
                count += 1
    return 100 * total / (255 * 10_000 * count)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    parser.add_argument("--crop", metavar="L,T,R,B", help="screen bounds in capture pixels")
    args = parser.parse_args()
    try:
        with Image.open(args.capture) as image:
            if args.crop:
                left, top, right, bottom = map(int, args.crop.split(","))
                if not (0 <= left < right <= image.width and 0 <= top < bottom <= image.height):
                    parser.error("--crop must lie inside the capture")
                image = image.crop((left, top, right, bottom))
            if image.width != image.height:
                parser.error("the screen must be square; use --crop for a simulator window")
            print(f"{mean_luma(image):.2f}%")
    except (OSError, ValueError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
