"""Check Chrome's Store captures and write optimized, opaque PNGs."""

import argparse
import json
import math
from io import BytesIO
from pathlib import Path
from xml.etree import ElementTree as ET

from PIL import Image

# Use decimal KB to stay below either interpretation of the Store limits.
SPECS = {
    "cover": ((500, 500), 300_000),
    "hero": ((1440, 720), 2_048_000),
    "screen-1-face": ((1000, 1000), 150_000),
    "screen-2-anatomy": ((1000, 1000), 150_000),
    "screen-3-always-on": ((1000, 1000), 150_000),
    "screen-4-press-and-hold": ((1000, 1000), 150_000),
    "screen-5-states": ((1000, 1000), 150_000),
    "themes": ((1440, 360), None),
}
ANCHOR_COUNTS = {"screen-2-anatomy": 8, "screen-4-press-and-hold": 5}
COLOR_TOLERANCE = 24  # Allow small differences at antialiased edges.


def svg_size(source):
    size, _ = SPECS[source.stem]
    root = ET.parse(source).getroot()
    dimensions = root.get("width"), root.get("height")
    if dimensions != tuple(map(str, size)):
        raise ValueError(f"expected SVG dimensions {size}, found {dimensions}")
    return size


def check_anchors(image, anchors):
    for name, anchor in anchors.items():
        x, y = anchor["point"]
        if type(x) is not int or type(y) is not int or not (1 <= x < image.width - 1 and 1 <= y < image.height - 1):
            raise ValueError(f"{name} anchor neighborhood is outside the image at {(x, y)}")
        dot_x, dot_y = anchor["dot"]
        if type(dot_x) is not int or type(dot_y) is not int or not (0 <= dot_x < image.width and 0 <= dot_y < image.height):
            raise ValueError(f"{name} dot center is outside the image at {(dot_x, dot_y)}")
        dot_color = tuple(bytes.fromhex(anchor["dot_color"].removeprefix("#")))
        dot_pixel = image.getpixel((dot_x, dot_y))
        if math.dist(dot_pixel, dot_color) > COLOR_TOLERANCE:
            raise ValueError(f"{name} dot center at {(dot_x, dot_y)} is RGB {dot_pixel}, expected clear RGB {dot_color}")

        expected = tuple(bytes.fromhex(anchor["color"].removeprefix("#")))
        actual = image.getpixel((x, y))
        if math.dist(actual, expected) > COLOR_TOLERANCE:
            raise ValueError(f"{name} anchor at {(x, y)} is RGB {actual}, expected {expected}")
        matching = sum(
            math.dist(image.getpixel((xx, yy)), expected) <= COLOR_TOLERANCE
            for xx in range(x - 1, x + 2) for yy in range(y - 1, y + 2)
        )
        # A thin stroke can leave only one solid row or column through the center.
        if matching < 3:
            raise ValueError(f"{name} anchor at {(x, y)} has only {matching}/9 pixels near RGB {expected}")


def check_background(image, background):
    # A blank, white or error-page capture has the right size; its corners do not match.
    expected = tuple(bytes.fromhex(background.removeprefix("#")))
    for xy in ((0, 0), (image.width - 1, 0), (0, image.height - 1), (image.width - 1, image.height - 1)):
        pixel = image.getpixel(xy)
        if math.dist(pixel, expected) > COLOR_TOLERANCE:
            raise ValueError(f"corner {xy} is RGB {pixel}, expected background {expected}")


def optimized_png(image):
    buffer = BytesIO()
    image.save(buffer, format="PNG", optimize=True)
    return buffer.getvalue()


def finish(source, destination, anchors_file):
    name = source.stem
    size, limit = SPECS[name]
    expected = json.loads(anchors_file.read_text(encoding="utf-8"))
    anchors = expected.get(name, {})
    if len(anchors) != ANCHOR_COUNTS.get(name, 0):
        raise ValueError(f"expected {ANCHOR_COUNTS.get(name, 0)} anchors, found {len(anchors)}")
    with Image.open(source) as capture:
        if capture.format != "PNG" or capture.size != size:
            raise ValueError(f"expected a {size[0]}×{size[1]} PNG, found {capture.format} {capture.size}")
        rgba = capture.convert("RGBA")
        background = Image.new("RGBA", size, "white")
        image = Image.alpha_composite(background, rgba).convert("RGB")
    check_background(image, expected["background"])
    check_anchors(image, anchors)
    data = optimized_png(image)
    if limit is not None and len(data) >= limit:
        indexed = image.quantize(colors=256)
        check_anchors(indexed.convert("RGB"), anchors)
        data = optimized_png(indexed)
        if len(data) >= limit:
            raise ValueError(f"PNG is {len(data) / 1000:.2f} KB, limit is under {limit / 1000:g} KB")
    destination.write_bytes(data)
    print(f"{name}.png  {len(data) / 1000:.2f} KB")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    size = commands.add_parser("size", help="Print the verified SVG width and height")
    size.add_argument("source", type=Path)
    convert = commands.add_parser("finish", help="Verify and optimize one rendered PNG")
    convert.add_argument("source", type=Path)
    convert.add_argument("destination", type=Path)
    convert.add_argument("anchors", type=Path)
    args = parser.parse_args()
    try:
        if args.action == "size":
            print(*svg_size(args.source))
        else:
            finish(args.source, args.destination, args.anchors)
    except (KeyError, OSError, ValueError, ET.ParseError) as error:
        parser.exit(1, f"error: {args.source.name}: {error}\n")


if __name__ == "__main__":
    main()
