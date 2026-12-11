"""Exercise the spec checker against a temporary copy of the design and layouts."""

import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class CheckSpec(unittest.TestCase):
    def test_reports_mismatches_at_both_sizes(self):
        with tempfile.TemporaryDirectory() as work:
            fixture = Path(work)
            for name in (
                "tools/layoutgen/check_spec.py",
                "tools/layoutgen/layoutmc.py",
                "source-round-416x416/Layout.mc",
                "source-round-360x360/Layout.mc",
            ):
                target = fixture / name
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / name, target)

            spec_path = Path("design/wellface-2/out/spec.json")
            spec = json.loads((ROOT / spec_path).read_text(encoding="utf-8"))
            for size in ("416", "360"):
                spec["constants"]["time_size"][size] = -1
            target = fixture / spec_path
            target.parent.mkdir(parents=True)
            target.write_text(json.dumps(spec), encoding="utf-8")

            run = subprocess.run(
                [sys.executable, "-I", "tools/layoutgen/check_spec.py"],
                cwd=fixture, capture_output=True, text=True, check=False,
            )

        self.assertEqual(run.returncode, 1, run.stderr)
        for size in ("416", "360"):
            self.assertIn(
                f"{size}x{size}: time_size -> TIME_SIZE: expected -1, got ", run.stderr,
            )
