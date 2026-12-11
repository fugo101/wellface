"""Compare capture, model and adjusted design draw totals independently."""

import unittest

from draws import compare_counts


class DrawCounts(unittest.TestCase):
    def test_checks_the_design_and_model_even_when_one_agrees_with_the_renderer(self):
        report = ("capture: draws static=48 minute=21 second=6\n"
                  "capture: budget static=48 minute=22 second=6\n")
        self.assertEqual(compare_counts(report, (48, 21, 6)), [
            "renderer (48, 21, 6) differs from FaceModel (48, 22, 6)",
        ])
        self.assertEqual(compare_counts(report, (48, 22, 6)), [
            "renderer (48, 21, 6) differs from FaceModel (48, 22, 6)",
            "renderer (48, 21, 6) differs from goldengen (48, 22, 6)",
        ])
