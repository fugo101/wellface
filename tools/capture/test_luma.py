"""Tests the capture luminance command on known RGB pixels."""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image


class LumaTest(unittest.TestCase):
    def test_reports_gamma_luma_over_the_cropped_disc(self):
        with tempfile.TemporaryDirectory() as folder:
            capture = Path(folder) / "capture.png"
            # After cropping, the 5x5 disc has 21 pixels: half-green at
            # the center and 20 white pixels. Its corners are irrelevant.
            image = Image.new("RGB", (7, 7), "white")
            for x, y in ((1, 1), (1, 5), (5, 1), (5, 5)):
                image.putpixel((x, y), (0, 0, 0))
            image.putpixel((3, 3), (0, 128, 0))
            image.save(capture)
            result = subprocess.run(
                [sys.executable, "-I", str(Path(__file__).with_name("luma.py")),
                 "--crop", "1,1,6,6", str(capture)],
                check=True, capture_output=True, text=True,
            )
        self.assertEqual(result.stdout.strip(), "96.95%")
