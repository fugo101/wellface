"""Text advance and ink from a generated BMFont (.fnt), as the watch draws it.

Standard library only. The xadvance values are the ones the font generator
also writes to FontCatalog.mc, so a width measured here is the width the
face measures and the watch draws.
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path


@dataclass(frozen=True)
class Glyph:
    xoffset: int
    yoffset: int
    width: int
    height: int
    xadvance: int


@dataclass(frozen=True)
class BitmapFont:
    # Line top to baseline (px): drawText's y is the line top.
    base: int
    glyphs: dict[str, Glyph]


def _fields(words: list[str]) -> dict[str, str]:
    return dict(word.split("=", 1) for word in words if "=" in word)


def read_fnt(path: Path) -> BitmapFont:
    """The base and every glyph of a text BMFont file."""
    base = None
    glyphs = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        words = line.split()
        if not words:
            continue
        if words[0] == "common":
            base = int(_fields(words)["base"])
        elif words[0] == "char":
            fields = _fields(words)
            glyphs[chr(int(fields["id"]))] = Glyph(
                *(int(fields[key]) for key in ("xoffset", "yoffset", "width", "height", "xadvance"))
            )
    if base is None:
        raise ValueError(f"{path}: no common line with a base")
    return BitmapFont(base, glyphs)


def measure(font: BitmapFont, text: str, tracking: int = 0):
    """The advance and the ink box (left, top, right, bottom) of `text`,
    relative to a left-anchored baseline, with `tracking` px between glyphs
    (the design's measure(), with bitmap glyphs instead of outlines)."""
    boxes = []
    offset = 0
    for character in text:
        try:
            glyph = font.glyphs[character]
        except KeyError:
            raise KeyError(f"the font has no glyph {character!r}") from None
        if glyph.width and glyph.height:
            left = offset + glyph.xoffset
            top = glyph.yoffset - font.base
            boxes.append((left, top, left + glyph.width, top + glyph.height))
        offset += glyph.xadvance + tracking
    if not boxes:
        raise ValueError(f"{text!r} has no ink")
    ink = (min(b[0] for b in boxes), min(b[1] for b in boxes),
           max(b[2] for b in boxes), max(b[3] for b in boxes))
    return offset - tracking, ink
