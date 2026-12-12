import unittest
from pathlib import Path

from summary import read


class SummaryTest(unittest.TestCase):
    def test_static_paint_destinations(self):
        log = read(Path(__file__).with_name("fixtures") / "static.log")

        self.assertEqual(log.readings["staticScreen"], [95, 37, 45])
        self.assertEqual(log.readings["staticBuffer"], [1210, 1000, 820])
        self.assertNotIn("static", log.readings)
        self.assertEqual(log.readings["update+minute"], [24, 860])
        self.assertEqual((log.orphans, log.missing), (0, 0))
