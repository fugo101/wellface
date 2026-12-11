"""Text advance and ink from a BMFont's glyph table (tools/goldengen/bitmap.py)."""

import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
_spec = importlib.util.spec_from_file_location("goldengen_bitmap", HERE / "bitmap.py")
bitmap = importlib.util.module_from_spec(_spec)
sys.modules[_spec.name] = bitmap
_spec.loader.exec_module(bitmap)

# A made-up font in the text BMFont format the font generator writes: base 20,
# 'A' 10 px wide in an 12 px advance, 'B' 7 px wide in a 9 px advance, a
# blank space of 4 px.
FNT = """\
info face="Fixture" size=24 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0
common lineHeight=30 base=20 scaleW=64 scaleH=32 pages=1 packed=0
page id=0 file="fixture.png"
chars count=3
char id=65 x=0 y=0 width=10 height=14 xoffset=1 yoffset=6 xadvance=12 page=0 chnl=15
char id=66 x=11 y=0 width=7 height=16 xoffset=2 yoffset=5 xadvance=9 page=0 chnl=15
char id=32 x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance=4 page=0 chnl=15
"""


class BitmapText(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with tempfile.TemporaryDirectory() as work:
            path = Path(work) / "fixture.fnt"
            path.write_text(FNT, encoding="utf-8")
            cls.font = bitmap.read_fnt(path)

    def test_base_is_the_line_top_to_baseline_distance(self):
        self.assertEqual(self.font.base, 20)

    def test_advance_is_the_sum_of_xadvances(self):
        advance, _ = bitmap.measure(self.font, "AB")
        self.assertEqual(advance, 21)

    def test_tracking_goes_between_glyphs_only(self):
        advance, _ = bitmap.measure(self.font, "ABA", tracking=2)
        self.assertEqual(advance, 12 + 9 + 12 + 2 * 2)

    def test_ink_box_is_relative_to_a_left_anchored_baseline(self):
        # 'A' ink from x 1 to 11, rows 6..20 below the line top (base 20);
        # 'B' starts at 12 + 2 tracking, ink from x 16 to 23, rows 5..21.
        _, ink = bitmap.measure(self.font, "AB", tracking=2)
        self.assertEqual(ink, (1, -15, 23, 1))

    def test_a_blank_glyph_advances_without_ink(self):
        advance, ink = bitmap.measure(self.font, "A A")
        self.assertEqual(advance, 28)
        self.assertEqual(ink, (1, -14, 27, 0))

    def test_a_glyph_the_font_lacks_is_an_error(self):
        with self.assertRaisesRegex(KeyError, "'C'"):
            bitmap.measure(self.font, "AC")


if __name__ == "__main__":
    unittest.main()
