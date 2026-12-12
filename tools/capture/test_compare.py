"""Test capture comparison with synthetic per-channel differences."""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image


class CaptureComparison(unittest.TestCase):
    def test_tolerance_is_inclusive_per_channel_and_defaults_to_exact(self):
        with tempfile.TemporaryDirectory() as work:
            before, after = (Path(work) / name for name in ("before", "after"))
            before.mkdir()
            after.mkdir()
            original = Image.new("RGB", (8, 8), (22, 22, 22))
            original.save(before / "face.png")
            changed = original.copy()
            changed.putpixel((2, 2), (31, 13, 31))
            changed.putpixel((3, 3), (22, 22, 32))
            changed.save(after / "face.png")
            command = [
                sys.executable, "-I", str(Path(__file__).with_name("compare.py")),
                str(before), str(after),
            ]
            exact = subprocess.run(command, capture_output=True, text=True)
            self.assertEqual(exact.returncode, 1)
            self.assertIn("face: 2 pixels differ", exact.stdout)
            tolerant = subprocess.run(command + ["--tolerance", "9"], capture_output=True, text=True)
            self.assertEqual(tolerant.returncode, 1)
            self.assertIn("face: 1 pixel", tolerant.stdout)
            changed.putpixel((3, 3), (22, 22, 22))
            changed.save(after / "face.png")
            matched = subprocess.run(command + ["--tolerance", "9"], capture_output=True, text=True)
            self.assertEqual(matched.returncode, 0)
            self.assertIn("all 1 captures within tolerance 9", matched.stdout)
