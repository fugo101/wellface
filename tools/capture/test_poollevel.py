"""Measure an unobscured part of the pool edge in a synthetic screenshot."""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image, ImageDraw

from poollevel import pool_level


class PoolLevel(unittest.TestCase):
    def test_measures_the_pool_under_a_broken_waterline_on_a_2x_screen(self):
        # Sampled colors deliberately differ from the design's RGB values.
        image = Image.new("RGB", (360, 360), "#10190F")
        draw = ImageDraw.Draw(image)
        draw.rectangle((40, 286, 320, 338), fill="#385042")
        draw.rectangle((128, 285, 231, 287), fill="#8EE3B8")
        draw.ellipse((74, 235, 130, 291), fill="#10190F")
        draw.ellipse((230, 235, 286, 291), fill="#10190F")
        # A similar colored edge higher on the screen is only one pixel wide.
        image.putpixel((180, 261), (56, 80, 66))
        scaled = image.resize((720, 720), Image.Resampling.NEAREST)
        self.assertEqual(pool_level(scaled, 180, 159), 286)

    def test_rejects_a_screen_without_a_visible_pool(self):
        image = Image.new("RGB", (360, 360), "#10190F")
        with self.assertRaisesRegex(ValueError, "no pool edge"):
            pool_level(image, 180, 159)

    def test_check_reports_a_one_pixel_difference(self):
        with tempfile.TemporaryDirectory() as out:
            captures = Path(out) / "fr265s" / "mint"
            captures.mkdir(parents=True)
            levels = {4: 335, 7: 334, 8: 324, 11: 324, 43: 296, 46: 296, 47: 286, 50: 286}
            for bb, level in levels.items():
                image = Image.new("RGB", (360, 360), "#10190F")
                ImageDraw.Draw(image).rectangle((40, level, 320, 338), fill="#385042")
                image.save(captures / f"snap-bb-{bb}.png")
            result = subprocess.run(
                [sys.executable, "-I", str(Path(__file__).with_name("poollevel.py")), out],
                capture_output=True, text=True,
            )
        self.assertEqual(result.returncode, 1)
        self.assertIn("BB 4: measured y=335, design y=334, delta +1 px", result.stdout)
