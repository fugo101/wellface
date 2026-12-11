"""The V1 bitmap fonts' roles and their pixel sizes on the master, 416x416.

FONT_SIZES maps each text font's role (its resource id, Rez.Fonts.<role>,
decision M9) to its pixel size (pixels per em) on the 416x416 master. Other
sizes never read these numbers directly: tools/layoutgen/generate.py's
font_sizes() scales them for a size (decision M14) and applies that size's
`[fonts]` overrides, and tools/fontgen/generate.py renders what it returns.

The icon font is not a role: its glyphs are ICON_SIZE px square, a constant
of the size's Layout.mc, so a size adjusts it there.

Standard library only (nothing at all): tools/layoutgen loads this file
without fontTools.
"""

from __future__ import annotations

FONT_SIZES = {
    "V1Time": 86,
    "Date": 17,
    "NumberLarge": 48,
    "NumberMedium": 26,
    "NumberSmall": 22,
    "NumberXSmall": 18,
    "Goal": 15,
}

# The icon font's resource id, Rez.Fonts.Icons: not a role (see above).
ICON_ROLE = "Icons"
