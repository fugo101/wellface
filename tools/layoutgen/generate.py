"""Layout generator for Wellface (decisions M7, M13, M14).

Derives a screen size's layout from the hand-written master,
source-round-416x416/Layout.mc, and writes source-round-<W>x<H>/Layout.mc:

1. Every literal constant is computed from its scaling tag, with the exact
   factor Fraction(W, 416) and rounding half up (tools/layoutgen/scaling.py):
   `@len` is scaled; `@x` and `@y` are scaled as offsets from the target's
   CENTER_X and CENTER_Y; `@px`, `@angle`, `@count` and arrays are copied.
2. The size's override file, tools/layoutgen/overrides/round-<W>x<H>.toml
   (tools/layoutgen/overrides.py), replaces chosen literals. An override
   equal to the scaled value is stale and fails.
3. The output is the master, line for line: only the changed literals'
   integers differ. Formulas, comments, tags, blank lines and order stay as
   they are, so the compiler, contourgen and fontgen evaluate every formula
   from the scaled inputs. A header on top says the file is generated, by
   which factor, and lists each override with its reason. No date, so two
   runs give the same bytes.
4. The output is parsed back strictly and checked against the values above.

A division that is exact on the master but leaves a remainder at the target
(an odd ICON_SIZE halved, say) truncates, which may move something by half a
pixel; each one is reported on stderr as a warning, not an error, so the
size's owner can decide on an override.

font_sizes() gives the fonts' pixel sizes for a size: the master's
(tools/fontgen/roles.py) scaled by the same rule, then the `[fonts]`
overrides. tools/fontgen/generate.py renders those.

Run as `generate.py <W>x<H>` (not 416x416: the master is hand-written);
scripts/gen-size.sh runs it before fontgen and contourgen. Exit code 0, or 2
with the error on stderr. Standard library only; Python 3.11 or later.
"""

from __future__ import annotations

import importlib.util
import re
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_HERE = Path(__file__).resolve().parent


def _load(name: str, path: Path):
    """The module at `path`, registered as `name` before it runs (its
    dataclasses look their module up), or the one already registered: every
    tool then shares one LayoutError class. python3 -I leaves this folder off
    sys.path, so siblings are loaded by path."""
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
scaling = _load("scaling", _HERE / "scaling.py")
overrides = _load("overrides", _HERE / "overrides.py")

MASTER = scaling.MASTER
MASTER_FILE = f"source-round-{MASTER}/Layout.mc"
SCREEN = ("SCREEN_WIDTH", "SCREEN_HEIGHT")
CENTERS = {"x": "CENTER_X", "y": "CENTER_Y"}
SCALED_TAGS = ("len", "x", "y")


@dataclass(frozen=True)
class Result:
    text: str            # the generated Layout.mc
    scaled_count: int    # literals scaled (@len, @x, @y)
    overrides: object    # overrides.Overrides applied
    warnings: list[str]  # divisions that truncate at this size only


def _size(size: str) -> tuple[int, int]:
    layoutmc.size_layout(".", size)  # checks <W>x<H>
    width, height = (int(n) for n in size.split("x"))
    return width, height


def _master(root) -> tuple[str, dict]:
    """The master's text and its constants, loaded strictly."""
    consts = layoutmc.load_size(root, MASTER)
    text = (Path(root) / MASTER_FILE).read_text(encoding="utf-8")
    return text, consts


def _overrides(root, size: str, consts: dict):
    path = overrides.path_for(root, size)
    if size == MASTER:
        if path.exists():
            raise overrides.OverrideError(
                f"{(overrides.FOLDER / path.name).as_posix()}: the master is never adjusted (M2); "
                "change source-round-416x416/Layout.mc itself and remove this file")
        return overrides.Overrides({}, {})
    return overrides.load(path, consts, fontroles.FONT_SIZES)


def _font_plan(size: str, width: int, master_width: int, ovr) -> dict[str, tuple[int, int]]:
    """Role -> (scaled px, px after the [fonts] overrides)."""
    f = scaling.factor(width, master_width)
    plan = {}
    for role, px in fontroles.FONT_SIZES.items():
        scaled = px if size == MASTER else scaling.scale_font(px, f)
        entry = ovr.fonts.get(role)
        if entry is not None and entry.value == scaled:
            raise overrides.OverrideError(
                f"{(overrides.FOLDER / f'round-{size}.toml').as_posix()}: [fonts] {role}: "
                f"stale override: {role} scales to {scaled} px already; remove it")
        plan[role] = (scaled, scaled if entry is None else entry.value)
    return plan


def font_sizes(root, size: str) -> dict[str, int]:
    """Each font role's pixel size at `size`: the master's sizes at 416x416,
    otherwise scaled half up by W/416, then the [fonts] overrides."""
    width, height = _size(size)
    if size == MASTER:
        _overrides(root, size, {})  # only checks that no override file exists
        return dict(fontroles.FONT_SIZES)
    if width != height:
        raise layoutmc.LayoutError(f"{size}: round screens only (W = H)")
    _, consts = _master(root)
    ovr = _overrides(root, size, consts)
    plan = _font_plan(size, width, consts["SCREEN_WIDTH"].value, ovr)
    return {role: final for role, (_, final) in plan.items()}


def _render(text: str, consts: dict, values: dict) -> str:
    """The master's text with each literal in `values` that differs from the
    master's replaced in place, on its own line."""
    lines = text.split("\n")
    for name, value in values.items():
        const = consts[name]
        if value == const.value:
            continue
        pattern = re.compile(rf"^(\s*const {re.escape(name)} = )(-?\d+)(;.*)$")
        index = const.line - 1
        m = pattern.match(lines[index])
        if not m or int(m.group(2)) != const.value:
            raise layoutmc.LayoutError(
                f"{MASTER_FILE}:{const.line}: {name}: its literal must be written on one line "
                f"as `const {name} = <integer>; // @{const.tag}`")
        lines[index] = f"{m.group(1)}{value}{m.group(3)}"
    return "\n".join(lines)


def _header(size: str, width: int, master_width: int, ovr, scaled: dict,
            font_plan: dict) -> list[str]:
    lines = [
        f"// Generated by tools/layoutgen from {MASTER_FILE} for",
        f"// round {size} screens: do not edit. Regenerate with scripts/gen-size.sh {size}.",
        f"// Scaled exactly by {width}/{master_width} and rounded half up, positions as offsets",
        "// from the center (so their ties move away from it); the rules are in the",
        "// master's header below. The comments below are the master's and quote its",
        f"// {master_width} values.",
    ]
    if not ovr.layout and not ovr.fonts:
        lines.append("// Overrides: none.")
        return lines
    lines.append(f"// Overrides ({(overrides.FOLDER / f'round-{size}.toml').as_posix()}):")
    for name, entry in ovr.layout.items():
        lines.append(f"// - {name} = {entry.value} (scaled {scaled[name]}): {entry.reason}")
    for role, entry in ovr.fonts.items():
        lines.append(f"// - font {role} = {entry.value} px (scaled {font_plan[role][0]} px): "
                     f"{entry.reason}")
    return lines


def generate(root, size: str) -> Result:
    """The Layout.mc for round `size` screens, derived from the master under `root`."""
    width, height = _size(size)
    if size == MASTER:
        raise layoutmc.LayoutError(f"{size}: the master is hand-written ({MASTER_FILE}); "
                                   "there is nothing to generate")
    if width != height:
        raise layoutmc.LayoutError(f"{size}: round screens only (W = H)")
    text, consts = _master(root)
    for name in (*SCREEN, *CENTERS.values()):
        if name not in consts:
            raise layoutmc.LayoutError(f"{MASTER_FILE}: {name} is missing")
    for name in SCREEN:
        if consts[name].formula or consts[name].tag != "len":
            raise layoutmc.LayoutError(f"{MASTER_FILE}:{consts[name].line}: {name} must be a "
                                       "literal tagged @len")
    for const in consts.values():
        if not const.formula and isinstance(const.value, list) and const.tag in SCALED_TAGS:
            raise layoutmc.LayoutError(f"{MASTER_FILE}:{const.line}: {const.name}: an array "
                                       f"tagged @{const.tag} is not supported")
    master_width = consts["SCREEN_WIDTH"].value
    f = scaling.factor(width, master_width)

    # Pass 1: the target's centers, from the master with only the screen
    # size changed.
    screen = {"SCREEN_WIDTH": scaling.scale_length(consts["SCREEN_WIDTH"].value, f),
              "SCREEN_HEIGHT": scaling.scale_length(consts["SCREEN_HEIGHT"].value, f)}
    first = layoutmc.parse(_render(text, consts, screen), filename=MASTER_FILE)
    target_center = {tag: first[name].value for tag, name in CENTERS.items()}
    master_center = {tag: consts[name].value for tag, name in CENTERS.items()}

    # Pass 2: every literal from its tag.
    scaled: dict[str, int | list] = {}
    scaled_count = 0
    for name, const in consts.items():
        if const.formula:
            continue
        if const.tag == "len":
            if const.value < 0:
                raise layoutmc.LayoutError(f"{MASTER_FILE}:{const.line}: {name}: a @len literal "
                                           f"must not be negative ({const.value})")
            scaled[name] = scaling.scale_length(const.value, f)
            scaled_count += 1
        elif const.tag in CENTERS:
            scaled[name] = scaling.scale_position(const.value, master_center[const.tag],
                                                  target_center[const.tag], f)
            scaled_count += 1
        else:  # @px, @angle, @count: copied, arrays included
            scaled[name] = const.value

    ovr = _overrides(root, size, consts)
    computed = dict(scaled)
    for name, entry in ovr.layout.items():
        if entry.value == scaled[name]:
            raise overrides.OverrideError(
                f"{(overrides.FOLDER / f'round-{size}.toml').as_posix()}: [layout] {name}: "
                f"stale override: {name} scales to {scaled[name]} already; remove it")
        computed[name] = entry.value
    font_plan = _font_plan(size, width, master_width, ovr)

    header = _header(size, width, master_width, ovr, scaled, font_plan)
    out_text = "\n".join(header) + "\n\n" + _render(text, consts, computed)

    out_name = f"source-round-{size}/Layout.mc"
    out = layoutmc.parse(out_text, strict=True, filename=out_name)
    _self_check(out, consts, computed, width, height, out_name)
    return Result(out_text, scaled_count, ovr, _warnings(consts, out, size))


def _self_check(out: dict, consts: dict, computed: dict, width: int, height: int,
                out_name: str) -> None:
    def fail(message: str):
        raise layoutmc.LayoutError(f"{out_name}: self-check: {message}")

    if list(out) != list(consts):
        fail("the constants or their order differ from the master's")
    for name, const in consts.items():
        got = out[name]
        if (got.formula, got.tag) != (const.formula, const.tag):
            fail(f"{name}: its kind or tag changed")
        if const.formula and got.expr != const.expr:
            fail(f"{name}: its formula changed: {got.expr}")
        if not const.formula and got.value != computed[name]:
            fail(f"{name} is {got.value}, expected {computed[name]}")
    if (out["SCREEN_WIDTH"].value, out["SCREEN_HEIGHT"].value) != (width, height):
        fail(f"the screen is not {width}x{height}")


# --- Divisions that truncate at the target only ------------------------------------

_TOKEN = re.compile(r"\s*(?:(\d+)|([A-Za-z_]\w*)|([-+*/()]))")


class _Skip(Exception):
    """A formula this check does not evaluate (an array, an enum member)."""


class _Divisions:
    """Evaluates a formula as layoutmc does and records every division's
    operands, in order."""

    def __init__(self, expr: str, env: dict):
        self.tokens = []
        pos = 0
        while expr[pos:].strip():
            m = _TOKEN.match(expr, pos)
            if not m:
                raise _Skip
            self.tokens.append(m.group(1) or m.group(2) or m.group(3))
            pos = m.end()
        self.i = 0
        self.env = env
        self.found: list[tuple[int, int]] = []

    def run(self) -> list[tuple[int, int]]:
        self.expr()
        if self.i != len(self.tokens):
            raise _Skip
        return self.found

    def peek(self):
        return self.tokens[self.i] if self.i < len(self.tokens) else None

    def take(self):
        token = self.peek()
        if token is None:
            raise _Skip
        self.i += 1
        return token

    def expr(self) -> int:
        value = self.term()
        while self.peek() in ("+", "-"):
            op = self.take()
            right = self.term()
            value = value + right if op == "+" else value - right
        return value

    def term(self) -> int:
        value = self.unary()
        while self.peek() in ("*", "/"):
            op = self.take()
            right = self.unary()
            if op == "*":
                value *= right
            else:
                if right == 0:
                    raise _Skip
                self.found.append((value, right))
                value = layoutmc.truncating_divide(value, right)
        return value

    def unary(self) -> int:
        token = self.take()
        if token == "-":
            return -self.unary()
        if token == "(":
            value = self.expr()
            if self.take() != ")":
                raise _Skip
            return value
        if token.isdigit():
            return int(token)
        value = self.env.get(token)
        if not isinstance(value, int):
            raise _Skip
        return value


def _warnings(master: dict, out: dict, size: str) -> list[str]:
    """One line per division that is exact on the master but leaves a
    remainder at `size`: its result truncates there."""
    env_master = layoutmc.values(master)
    env_out = layoutmc.values(out)
    lines = []
    for name, const in master.items():
        if not const.formula:
            continue
        try:
            before = _Divisions(const.expr, env_master).run()
            after = _Divisions(const.expr, env_out).run()
        except _Skip:
            continue
        for (a0, b0), (a1, b1) in zip(before, after):
            if a0 % b0 == 0 and a1 % b1 != 0:
                lines.append(f"warning: {name} = {const.expr}: {a1} / {b1} truncates at {size} "
                             f"(exact at {MASTER}); consider an override")
    return lines


def main(argv: list[str], root=ROOT) -> int:
    if len(argv) != 2:
        print("usage: generate.py <W>x<H>   (for example 360x360)", file=sys.stderr)
        return 2
    size = argv[1]
    try:
        result = generate(root, size)
    except layoutmc.LayoutError as e:
        print(f"error: {e}", file=sys.stderr)
        return 2
    for line in result.warnings:
        print(line, file=sys.stderr)
    path = layoutmc.size_layout(root, size)
    data = result.text.encode("utf-8")
    if path.is_file() and path.read_bytes() == data:
        state = "unchanged"
    else:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        state = "wrote"
    count = len(result.overrides.layout) + len(result.overrides.fonts)
    print(f"{size}: {state} source-round-{size}/Layout.mc "
          f"({result.scaled_count} scaled, {count} overrides)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
