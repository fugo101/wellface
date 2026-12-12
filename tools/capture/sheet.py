"""Compare one device's catalog captures with the design SVGs in a standalone HTML sheet.

Usage: sheet.py <out dir> <device> <sheet.html> [--w2] [--crop L,T,R,B] [--width N]
  --crop L,T,R,B  crops simulator windows to the square screen. On a 2x
                  display, use 229,520,1061,1352 for fr265 and
                  227,486,947,1206 for fr265s.
  --w2            optional catalog-mode flag.
  --width N       maximum width per image in pixels (default 360).

Run with .venv/bin/python -I after scripts/capture.sh <out dir> --w2 all.
Exits 1 if any capture is missing, 2 on a usage error, else 0.
"""

from __future__ import annotations

import base64
import runpy
import sys
from html import escape
from io import BytesIO
from pathlib import Path

from PIL import Image


def usage(message: str) -> int:
    print(f"{message}\n\n{__doc__}", file=sys.stderr)
    return 2


def inline_image(data: bytes, mime: str, label: str) -> str:
    encoded = base64.b64encode(data).decode("ascii")
    return f'<img alt="{escape(label)}" src="data:image/{mime};base64,{encoded}">'


def write_sheet(out: Path, device: str, sheet: Path, crop: tuple[int, ...] | None, width: int) -> int:
    scenarios = runpy.run_path(str(Path(__file__).with_name("scenarios.py")))
    if device not in scenarios["DEVICE_SIZES"] or sheet.suffix != ".html":
        return usage("expected fr265 or fr265s and a .html output path")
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
    if "--w2" in args:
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
        return usage("expected <out dir> <device> <sheet.html>")
    out, device, sheet = Path(args[0]), args[1], Path(args[2])
    return write_sheet(out, device, sheet, crop, width)


if __name__ == "__main__":
    sys.exit(main())
