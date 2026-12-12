"""Reads a size's override file, tools/layoutgen/overrides/round-<W>x<H>.toml.

Overrides fix what scaling gets wrong for one size (decision M13), such as
text that no longer fits. One entry per value, each with its reason:

    [layout]
    TEXT_SIZE = { value = 20, reason = "..." }

`[layout]` sets a literal constant of the master, with its reason. An
override of a formula, array or screen dimension fails. The generator
also rejects overrides of the master and values that scaling already gives.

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

# Where the override files live, relative to the repository root.
FOLDER = Path("tools") / "layoutgen" / "overrides"
SCREEN = ("SCREEN_WIDTH", "SCREEN_HEIGHT")


class OverrideError(layoutmc.LayoutError):
    """An override file that breaks the rules above."""


@dataclass(frozen=True)
class Entry:
    value: int
    reason: str


def path_for(root, size: str) -> Path:
    """root/tools/layoutgen/overrides/round-<W>x<H>.toml."""
    return Path(root) / FOLDER / f"round-{size}.toml"


def load(path, consts: dict) -> dict[str, Entry]:
    """Overrides in file order, checked against the master's constants."""
    path = Path(path)
    if not path.is_file():
        return {}
    where = (FOLDER / path.name).as_posix()
    try:
        data = tomllib.loads(path.read_text(encoding="utf-8"))
    except (tomllib.TOMLDecodeError, UnicodeDecodeError) as e:
        raise OverrideError(f"{where}: {e}") from None

    for table, body in data.items():
        if table != "layout":
            raise OverrideError(f"{where}: [{table}]: unknown table (only [layout])")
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

    return layout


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
