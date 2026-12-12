"""The capture set follows the references for each device."""

import unittest

from scenarios import capture_set


class CaptureSet(unittest.TestCase):
    def test_each_device_gets_its_catalog_and_only_360_gets_the_snap_boundaries(self):
        spec = {"draw_calls": {
            "416/mint/bb-42.svg": {},
            "416/volt/normal.svg": {},
            "360/mint/bb-60.svg": {},
        }}
        self.assertEqual(capture_set(spec, "fr265"),
                         [("mint", "bb-42", None), ("volt", "normal", None)])
        self.assertEqual(capture_set(spec, "fr265s"), [
            ("mint", "bb-60", None),
            ("mint", "snap-bb-4", 4),
            ("mint", "snap-bb-7", 7),
            ("mint", "snap-bb-8", 8),
            ("mint", "snap-bb-11", 11),
            ("mint", "snap-bb-43", 43),
            ("mint", "snap-bb-46", 46),
            ("mint", "snap-bb-47", 47),
            ("mint", "snap-bb-50", 50),
        ])
