"""Tiles one device's theme captures into a contact sheet, for review by eye.

Usage: sheet.py <out dir> <device> <sheet.png> [--crop L,T,R,B] [--width N]
       sheet.py <out dir> <device> <sheet.html> --w2 [--crop L,T,R,B] [--width N]
Reads <out dir>/<device>/<theme>/frame1.png (high power) and frame12.png
(Always On) for every theme of source/v1/Theme.mc, as legacy runs of scripts/capture.sh
lay them out, and writes one PNG: the themes in source/v1/Theme.mc's order,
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
  --w2            writes a standalone HTML sheet with the catalog captures
                  beside their design SVGs. Crop simulator windows to the
                  square screen. Snap-boundary captures have a separate check.
Run it with the repo's .venv: .venv/bin/python -I tools/capture/sheet.py ...
Exits 1 if any capture is missing, 2 on a usage error, else 0.
"""

from __future__ import annotations

import base64
import re
import runpy
import sys
from html import escape
from io import BytesIO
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


def inline_image(data: bytes, mime: str, label: str) -> str:
    encoded = base64.b64encode(data).decode("ascii")
    return f'<img alt="{escape(label)}" src="data:image/{mime};base64,{encoded}">'


def w2_sheet(out: Path, device: str, sheet: Path, crop: tuple[int, ...] | None, width: int) -> int:
    scenarios = runpy.run_path(str(Path(__file__).with_name("scenarios.py")))
    if device not in scenarios["DEVICE_SIZES"] or sheet.suffix != ".html":
        return usage("--w2 needs fr265 or fr265s and a .html output path")
    size = scenarios["DEVICE_SIZES"][device]
    frames = scenarios["catalog_frames"](scenarios["read_spec"](), device)
    sections = []
    missing = 0
    for theme, frame in frames:
        path = out / device / theme / f"{frame}.png"
        design = scenarios["DESIGN_OUT"] / str(size) / theme / f"{frame}.svg"
        label = escape(f"{theme} / {frame}")
        reference = inline_image(design.read_bytes(), "svg+xml", f"Design for {theme} {frame}")
        capture = "<p>Capture missing</p>"
        if path.is_file():
            with Image.open(path) as file:
                image = file.convert("RGB")
            if crop:
                if not (0 <= crop[0] < crop[2] <= image.width
                        and 0 <= crop[1] < crop[3] <= image.height):
                    return usage(f"{path}: --crop must lie inside the capture")
                image = image.crop(crop)
            if image.width != image.height:
                return usage(f"{path}: use --crop to select the square screen")
            png = BytesIO()
            image.save(png, format="PNG")
            capture = inline_image(png.getvalue(), "png", f"Capture for {theme} {frame}")
        else:
            missing += 1
        sections.append(f"<section><h2>{label}</h2><div>{capture}{reference}</div></section>")
    rows = "\n".join(sections)
    sheet.write_text(
        f"""<!doctype html>
<html lang="en">
<meta charset="utf-8">
<title>Wellface 2 on {device}</title>
<style>
  body {{ background: #fff; color: #222; font: 16px system-ui, sans-serif; margin: 24px; }}
  header, section div {{ display: grid; grid-template-columns: repeat(2, minmax(0, {width}px));
                        gap: 12px; }}
  img {{ display: block; width: 100%; height: auto; }}
  h2 {{ font-size: 16px; margin: 24px 0 8px; }}
</style>
<h1>Wellface 2 on {device}</h1>
<header><span>Capture</span><span>Design</span></header>
{rows}
</html>
""",
        encoding="utf-8",
    )
    print(f"wrote {sheet} ({len(frames) - missing} captures, {missing} missing)")
    return int(missing > 0 or not frames)


def main() -> int:
    args = sys.argv[1:]
    w2 = "--w2" in args
    if w2:
        args.remove("--w2")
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
    if w2:
        return w2_sheet(out, device, sheet, crop, width)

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
