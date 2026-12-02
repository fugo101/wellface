"""Reads a size's override file, tools/layoutgen/overrides/round-<W>x<H>.toml.

Overrides fix what scaling gets wrong for one size (decision M13), such as
text that no longer fits. One entry per value, each with its reason:

    [layout]
    BATTERY_INSET = { value = 23, reason = "..." }

    [fonts]
    NumberMedium = { value = 22, reason = "..." }

`[layout]` sets a literal constant of the master's Layout.mc; `[fonts]` sets
a font's pixel size by role (tools/fontgen/roles.py). Everything else fails
with an OverrideError that names the file and the key: another table, an
entry that is not a table or holds another key, a missing, empty or
multi-line reason, a value that is not an integer (true and false
included), a font size of 0 or less, an unknown constant or role, a formula
constant (override its inputs), an array, SCREEN_WIDTH or SCREEN_HEIGHT, and
Icons (override ICON_SIZE in [layout]). The master is never overridden: an
override file for 416x416 fails too (tools/layoutgen/generate.py checks
that, and that an override does not equal the value scaling gives).

Needs Python 3.11 or later (tomllib). Standard library only.
"""

from __future__ import annotations

import importlib.util
import sys
from dataclasses import dataclass
from pathlib import Path

try:
    import tomllib
except ModuleNotFoundError:
    raise SystemExit("error: tools/layoutgen needs Python 3.11 or later (tomllib); "
                     "run it with python3.15") from None

_HERE = Path(__file__).resolve().parent


def _load(name: str, path: Path):
    """The module at `path`, registered as `name` before it runs (its
    dataclasses look their module up), or the one already registered: every
    tool then shares one LayoutError class."""
    if name in sys.modules:
        return sys.modules[name]
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    try:
        spec.loader.exec_module(module)
    except BaseException:
        del sys.modules[name]
        raise
    return module


layoutmc = _load("layoutmc", _HERE / "layoutmc.py")
fontroles = _load("fontroles", _HERE.parent / "fontgen" / "roles.py")

# Where the override files live, relative to the repository root.
FOLDER = Path("tools") / "layoutgen" / "overrides"
SCREEN = ("SCREEN_WIDTH", "SCREEN_HEIGHT")


class OverrideError(layoutmc.LayoutError):
    """An override file that breaks the rules above."""


@dataclass(frozen=True)
class Entry:
    value: int
    reason: str


@dataclass(frozen=True)
class Overrides:
    layout: dict[str, Entry]  # constant name -> entry, in file order
    fonts: dict[str, Entry]   # font role -> entry, in file order


def path_for(root, size: str) -> Path:
    """root/tools/layoutgen/overrides/round-<W>x<H>.toml."""
    return Path(root) / FOLDER / f"round-{size}.toml"


def load(path, consts: dict, roles) -> Overrides:
    """The overrides in `path`, checked against the master's constants
    `consts` (layoutmc.Const by name) and the font roles `roles`. A missing
    file holds none."""
    path = Path(path)
    if not path.is_file():
        return Overrides({}, {})
    where = (FOLDER / path.name).as_posix()
    try:
        data = tomllib.loads(path.read_text(encoding="utf-8"))
    except (tomllib.TOMLDecodeError, UnicodeDecodeError) as e:
        raise OverrideError(f"{where}: {e}") from None

    for table, body in data.items():
        if table not in ("layout", "fonts"):
            raise OverrideError(f"{where}: [{table}]: unknown table (only [layout] and [fonts])")
        if not isinstance(body, dict):
            raise OverrideError(f"{where}: {table}: must be a table, [{table}]")

    layout: dict[str, Entry] = {}
    for key, raw in data.get("layout", {}).items():
        def fail(message: str, key=key):
            raise OverrideError(f"{where}: [layout] {key}: {message}")
        entry = _entry(raw, fail)
        const = consts.get(key)
        if const is None:
            fail(f"unknown constant {key}")
        if key in SCREEN:
            fail(f"{key} is the size itself and is never overridden")
        if const.formula:
            fail(f"{key} is a formula (= {const.expr}); override its inputs")
        if isinstance(const.value, list):
            fail(f"{key} is an array: array overrides are not supported")
        layout[key] = entry

    fonts: dict[str, Entry] = {}
    for key, raw in data.get("fonts", {}).items():
        def fail(message: str, key=key):
            raise OverrideError(f"{where}: [fonts] {key}: {message}")
        entry = _entry(raw, fail)
        if key == fontroles.ICON_ROLE:
            fail(f"{key} is not a font role: its size is ICON_SIZE; override ICON_SIZE in [layout]")
        if key not in roles:
            fail(f"unknown role {key} (one of {', '.join(roles)})")
        if entry.value <= 0:
            fail(f"a font size must be 1 px or more, not {entry.value}")
        fonts[key] = entry
    return Overrides(layout, fonts)


def _entry(raw, fail) -> Entry:
    if not isinstance(raw, dict):
        fail("an entry is a table, { value = <integer>, reason = \"...\" }")
    for key in raw:
        if key not in ("value", "reason"):
            fail(f"unknown key {key!r} (only value and reason)")
    if "reason" not in raw:
        fail("the reason is missing (one entry per value with its reason, M13)")
    reason = raw["reason"]
    if not isinstance(reason, str) or not reason.strip():
        fail("the reason must be a non-empty string")
    if "\n" in reason or "\r" in reason:
        fail("the reason must be one line")
    if "value" not in raw:
        fail("the value is missing")
    value = raw["value"]
    # bool is an int in Python; true and false are not pixel values.
    if isinstance(value, bool) or not isinstance(value, int):
        fail(f"the value must be an integer, not {value!r}")
    if not layoutmc.INT_MIN <= value <= layoutmc.INT_MAX:
        fail(f"{value} is outside the 32-bit Number range")
    return Entry(value, reason.strip())
