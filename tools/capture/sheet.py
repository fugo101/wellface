"""Tiles one device's theme captures into a contact sheet, for review by eye.

Usage: sheet.py <out dir> <device> <sheet.png> [--crop L,T,R,B] [--width N]
Reads <out dir>/<device>/<theme>/frame1.png (high power) and frame12.png
(Always On) for every theme of source/v1/Theme.mc, as scripts/capture.sh --gate
lays them out, and writes one PNG: the themes in source/v1/Theme.mc's order,
five to a row, each theme's high-power capture above its Always On capture,
each tile labelled with its theme and scenario. A missing capture leaves its
tile empty, with "missing" in its label.
  --crop L,T,R,B  crops every capture to this box, in the capture's pixels
                  (for example to the watch's screen); without it, the
                  window's title bar and status bar are cut off. The
                  screen's box is the display location in the device's
                  simulator.json, times the display scale, moved by the
                  window's frame: on a 2x display, 229,520,1061,1352 for
                  fr265 and 227,486,947,1206 for fr265s.
  --width N       each tile's width in pixels (default 360); the height
                  follows the crop's aspect ratio.
Run it with the repo's .venv: .venv/bin/python -I tools/capture/sheet.py ...
Exits 1 if any capture is missing, 2 on a usage error, else 0.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

THEME_FILE = Path(__file__).resolve().parents[2] / "source" / "v1" / "Theme.mc"
SCENARIOS = (("frame1", "high power"), ("frame12", "Always On"))
COLUMNS = 5
# Rows cut off the top (title bar) and bottom (status bar) without --crop,
# as a fraction of the capture's height, as in compare.py.
BARS = 0.035
LABEL = 28
PAD = 8


def themes() -> list[str]:
    names = re.findall(r'^[ \t]*const [A-Z]+ = "([a-z]+)";$', THEME_FILE.read_text(), re.M)
    if not names:
        sys.exit(f"no theme names found in {THEME_FILE}")
    return names


def usage(message: str) -> int:
    print(f"{message}\n\n{__doc__}", file=sys.stderr)
    return 2


def main() -> int:
    args = sys.argv[1:]
    crop: tuple[int, ...] | None = None
    width = 360
    try:
        while "--crop" in args:
            i = args.index("--crop")
            crop = tuple(int(v) for v in args[i + 1].split(","))
            if len(crop) != 4 or crop[2] <= crop[0] or crop[3] <= crop[1]:
                raise ValueError
            del args[i : i + 2]
        while "--width" in args:
            i = args.index("--width")
            width = int(args[i + 1])
            if width < 1:
                raise ValueError
            del args[i : i + 2]
    except (IndexError, ValueError):
        return usage("--crop takes L,T,R,B with L < R and T < B; --width a positive number")
    if len(args) != 3:
        return usage("expected <out dir> <device> <sheet.png>")
    out, device, sheet = Path(args[0]), args[1], Path(args[2])

    names = themes()
    tiles: dict[tuple[str, str], Image.Image] = {}
    for theme in names:
        for scenario, _ in SCENARIOS:
            path = out / device / theme / f"{scenario}.png"
            if not path.exists():
                continue
            with Image.open(path) as file:
                image = file.convert("RGB")
            box = crop or (0, int(image.height * BARS), image.width,
                           int(image.height * (1 - BARS)))
            image = image.crop(box)
            tiles[theme, scenario] = image.resize(
                (width, round(image.height * width / image.width)), Image.LANCZOS)
    if not tiles:
        print(f"no captures found under {out / device}")
        return 1

    height = max(t.height for t in tiles.values())
    cell_w, cell_h = width + PAD, height + LABEL + PAD
    rows = -(-len(names) // COLUMNS) * len(SCENARIOS)
    canvas = Image.new("RGB", (COLUMNS * cell_w + PAD, rows * cell_h + PAD), "white")
    draw = ImageDraw.Draw(canvas)
    font = ImageFont.load_default(size=LABEL - 10)
    missing = 0
    for t, theme in enumerate(names):
        for s, (scenario, mode) in enumerate(SCENARIOS):
            x = PAD + (t % COLUMNS) * cell_w
            y = PAD + ((t // COLUMNS) * len(SCENARIOS) + s) * cell_h
            tile = tiles.get((theme, scenario))
            label = f"{device} {theme}, {mode} ({scenario})"
            if tile is None:
                missing += 1
                label += ": missing"
            else:
                canvas.paste(tile, (x, y + LABEL))
            draw.text((x, y + 4), label, fill="black", font=font)
    canvas.save(sheet)
    print(f"wrote {sheet} ({len(tiles)} captures, {missing} missing)")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
