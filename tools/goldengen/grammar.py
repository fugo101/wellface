"""The golden description grammar and its Monkey C form (tools/goldengen/README.md).

Standard library only. A part is described by one record; a section maps
part names to records. The FrameEquality describers of each model slice
write the same records from FaceModel's output, so a golden test compares
strings.
"""

from __future__ import annotations

import re

# An absent part, for example the seconds while the face gets no per-second updates.
NONE = "none"
# The design's text anchor, as the side drawText justifies to.
JUSTIFY = {"start": "L", "middle": "C", "end": "R"}
# Characters a record uses as separators, or a Monkey C string cannot hold as is.
_RESERVED = set(",|()\"\\\n")
# A generated Monkey C function name.
IDENTIFIER = re.compile(r"[a-z][a-z0-9_]*")


def _integer(value):
    if type(value) is not int:
        raise TypeError(f"a golden position is a whole number of pixels, got {value!r}")
    return str(value)


def color(value: str) -> str:
    """#RRGGBB as six upper-case hex digits."""
    if not re.fullmatch(r"#[0-9A-Fa-f]{6}", value):
        raise ValueError(f"not a #RRGGBB color: {value!r}")
    return value[1:].upper()


def text(x: int, y: int, anchor: str, font: str, tracking: int, paint: str, value: str) -> str:
    """T(x,y,justify,font,tracking,color,string): drawText at (x, y), y the
    line top, justified L, C or R, with `tracking` px between glyphs."""
    if not value or _RESERVED & set(value):
        raise ValueError(f"a golden string cannot be empty or hold any of , | ( ) \" \\: {value!r}")
    return (f"T({_integer(x)},{_integer(y)},{JUSTIFY[anchor]},{font},{_integer(tracking)},"
            f"{color(paint)},{value})")


def point(x: int, y: int) -> str:
    """P(x,y): an offset or a point in whole pixels."""
    return f"P({_integer(x)},{_integer(y)})"


def function_name(section: str, path: str) -> str:
    """<section>_<theme>_<frame> for a catalog path <size>/<theme>/<frame>.svg."""
    _, theme, frame = path.removesuffix(".svg").split("/")
    return "_".join((section, theme, frame.replace("-", "_")))


def monkey_function(name: str, path: str, parts: dict[str, str | None]) -> str:
    """One golden function: the section's records by part name, sorted."""
    if not IDENTIFIER.fullmatch(name):
        raise ValueError(f"not a Monkey C function name: {name!r}")
    entries = ",\n".join(
        f'            "{part}" => "{NONE if parts[part] is None else parts[part]}"'
        for part in sorted(parts)
    )
    return (
        f"    // {path}\n"
        f"    function {name}() as Dictionary<String, String> {{\n"
        f"        return {{\n{entries}\n"
        f"        }} as Dictionary<String, String>;\n"
        f"    }}\n"
    )
