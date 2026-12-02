"""The scaling rules of decision M14, in exact rational arithmetic.

A size is derived from the master, 416x416, by the factor
f = Fraction(W, 416) (45/52 for 360x360), never by a float such as 0.865.
Every result is rounded half up, the rule of Layout.wholePixel; Python's
round() rounds a tie to even and is never used. With f = 45/52, any value or
center offset that is 26 (mod 52) lands exactly on a tie.

- A length (`@len`) or a font's pixel size: round_half_up(v * f).
- A position (`@x`, `@y`): scaled as its offset d from the master's center,
  target_center + sign(d) * round_half_up(|d| * f), so a tie moves away from
  the center and mirrored positions stay mirrored.

Pure functions, standard library only.
"""

from __future__ import annotations

import math
from fractions import Fraction

# The master's size: the hand-written source-round-416x416/Layout.mc (M2).
MASTER = "416x416"


def factor(target_width: int, master_width: int) -> Fraction:
    """The exact scaling factor, target_width / master_width."""
    return Fraction(target_width, master_width)


def round_half_up(q) -> int:
    """floor(q + 1/2) for an exact Fraction or int: 22.5 -> 23, 112.5 -> 113.

    A float raises TypeError: it would bring back the rounding errors exact
    arithmetic avoids."""
    if isinstance(q, bool) or not isinstance(q, (Fraction, int)):
        raise TypeError(f"round_half_up takes a Fraction or an int, not {type(q).__name__}")
    return math.floor(Fraction(q) + Fraction(1, 2))


def scale_length(v: int, f: Fraction) -> int:
    """A length (`@len`): v * f rounded half up. A negative length is an error:
    half up would round its ties toward zero, unlike a positive one's."""
    if v < 0:
        raise ValueError(f"a length must not be negative: {v}")
    return round_half_up(v * f)


def scale_position(v: int, master_center: int, target_center: int, f: Fraction) -> int:
    """A position (`@x`, `@y`): its offset from the center, scaled and rounded
    half away from the center."""
    d = v - master_center
    sign = -1 if d < 0 else 1
    return target_center + sign * round_half_up(abs(d) * f)


def scale_font(px: int, f: Fraction) -> int:
    """A font's pixel size: px * f rounded half up (26 at 45/52 -> 22.5 -> 23)."""
    return round_half_up(px * f)
