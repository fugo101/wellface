"""Checks for the Wellface 2 bitmap font generator and its output."""

import importlib.util
import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DESIGN = ROOT / "design" / "wellface-2"
WEEKDAYS = ("SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT",
            "T2", "T3", "T4", "T5", "T6", "T7", "CN")
FILES = {
    "Time": "saira_time",
    "Body Battery": "body_battery",
    "Text": "text",
    "Small": "small",
}


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


fontgen = load("fontgen", Path(__file__).with_name("generate.py"))
# The design script writes files only under its __main__ guard.
design = load("wellface2_design", DESIGN / "generate.py")


def fields(line):
    return dict(field.split("=", 1) for field in line.split()[1:])


def bitmap_metrics(size, role):
    path = ROOT / f"resources-round-{size}x{size}" / "fonts" / f"{FILES[role]}.fnt"
    lines = path.read_text().splitlines()
    advances = {}
    for line in lines:
        if line.startswith("char "):
            glyph = fields(line)
            advances[chr(int(glyph["id"]))] = int(glyph["xadvance"])
    return int(fields(lines[0])["size"]), advances


class FontGenerationTest(unittest.TestCase):
    def test_forced_cells_center_the_original_advance(self):
        path = DESIGN / "fonts" / "SairaExtraCondensed-SemiBold.ttf"
        source = fontgen.SourceFont(path, path.stem, "Saira", b"", "")
        natural, _ = fontgen.render_font(
            fontgen.FontSpec("Time", "time", "TIME", "", 145, "14:"), source)
        forced, _ = fontgen.render_font(
            fontgen.FontSpec("Time", "time", "TIME", "", 145, "14:",
                             tabular_advance=58, cells={":": 29},
                             center_on_exact_advance=True), source)
        self.assertEqual([g.xadvance for g in forced], [58, 58, 29])
        # The source advances at 145 px are 36.975, 56.695 and 29.435.
        self.assertEqual([g.xoffset - n.xoffset for g, n in zip(forced, natural, strict=True)],
                         [11, 1, 0])

    def test_bitmap_sizes_and_glyph_sets_match_the_spec(self):
        spec = json.loads((DESIGN / "out" / "spec.json").read_text())
        for role, font in spec["fonts"].items():
            for size, expected in font["sizes"].items():
                with self.subTest(role=role, size=size):
                    px, glyphs = bitmap_metrics(size, role)
                    self.assertEqual(px, expected)
                    self.assertEqual("".join(glyphs), font["glyphs"])

    def test_date_widths_match_the_design_measurement(self):
        for size in design.SIZES:
            px, advances = bitmap_metrics(size, "Text")
            tracking = design.layout(size).date_tracking
            for label in (*WEEKDAYS, "28/12"):
                with self.subTest(size=size, label=label):
                    width = sum(advances[c] for c in label) + tracking * (len(label) - 1)
                    expected, _ = design.measure(design.SMALL, label, px, tracking)
                    self.assertLessEqual(abs(width - expected), 1)

    def test_time_cells_match_the_design_measurement_and_centers(self):
        spec = json.loads((DESIGN / "out" / "spec.json").read_text())
        for size in design.SIZES:
            with self.subTest(size=size):
                px, advances = bitmap_metrics(size, "Time")
                digit = max(design.measure(design.TIME, c, px)[0] for c in design.DIGITS)
                colon = design.measure(design.TIME, ":", px)[0]
                geometry = spec["time_geometry"][str(size)]
                for c in design.DIGITS:
                    self.assertEqual(advances[c], geometry["digit_cell_width"])
                    self.assertLessEqual(abs(advances[c] - digit), 1)
                self.assertEqual(advances[":"], geometry["colon_cell_width"])
                self.assertLessEqual(abs(advances[":"] - colon), 1)

                # Positions for a single centered string, from its bitmap advances.
                cells = [advances[c] for c in "08:42"]
                left = design.layout(size).center - sum(cells) / 2
                centers = []
                for cell in cells:
                    centers.append(left + cell / 2)
                    left += cell
                self.assertEqual(tuple(centers), design.time_positions(size))
