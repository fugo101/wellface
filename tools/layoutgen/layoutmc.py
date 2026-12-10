"""Reads the constants of a size's Layout.mc, with their scaling tags.

Each screen size has its own source-round-<W>x<H>/Layout.mc holding every
numeric constant (decision M12); the shared source/v1/Layout.mc holds the
types and functions and, as constants, only arrays of enum names.
size_layout() and load_size() find and load a size's file.

A small evaluator for the `const` statements of `module Layout`, shared by
contourgen, fontgen and later layoutgen. It does not use eval(). Each
constant is either:

- a literal: an integer, a negative integer or an array of them, whose first
  line ends with exactly one scaling tag comment, for example
  `const BAND_Y = 78; // @y`;
- a formula: named constants (earlier constants and enum members),
  parentheses, `+ - * /`, and `2` only as a halving divisor. A formula has
  no tag; it follows from its inputs.

`/` truncates toward zero, as Monkey C integer division does (Python's `//`
floors). Every name must be declared before it is used.

The tags (decision M14):

- `@x`, `@y`: a position, scaled as an offset from CENTER_X or CENTER_Y;
- `@len`: a length (radius, box size, inset, gap, text-fit limit), scaled;
- `@px`: kept in pixels (pens, wells, letter spacing, Always On offsets,
  long-press paddings);
- `@angle`: design degrees, unchanged;
- `@count`: unchanged.

Import it by path (contourgen and fontgen run with `python3 -I`, which
leaves the script's folder off sys.path):

    spec = importlib.util.spec_from_file_location("layoutmc", ROOT / "tools/layoutgen/layoutmc.py")

Standard library only.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from pathlib import Path

TAGS = ("x", "y", "len", "px", "angle", "count")

INT_MIN = -(2 ** 31)
INT_MAX = 2 ** 31 - 1

# A tag: a trailing comment holding only `// @word`.
_TAG = re.compile(r"//\s*@(\w+)\s*$")
# Any comment that starts with `@`: a tag, or a stray or malformed one.
_TAG_LIKE = re.compile(r"//\s*@")
_ENUM = re.compile(r"\benum\s+(\w+)\s*\{([^{}]*)\}")
_MODULE = re.compile(r"\bmodule\s+Layout\s*\{")
_WORD = re.compile(r"[A-Za-z_]\w*")
# A screen size, <W>x<H>.
_SIZE = re.compile(r"[1-9]\d*x[1-9]\d*")
_TOKEN = re.compile(r"\s*(?:(\d+)(?![\w.])|([A-Za-z_]\w*)|([-+*/()\[\],]))")


class LayoutError(ValueError):
    """A Layout.mc that breaks the rules above."""


@dataclass(frozen=True)
class Const:
    name: str
    value: int | list
    tag: str | None
    expr: str      # the right-hand side, without its type
    line: int      # 1-based line of `const`
    formula: bool  # True when it uses a name


def load(path, *, strict: bool = True) -> dict[str, Const]:
    """The constants of the Layout.mc at `path`, in declaration order."""
    path = Path(path)
    return parse(path.read_text(encoding="utf-8"), strict=strict,
                 filename=f"{path.parent.name}/{path.name}")


def size_layout(root, size: str) -> Path:
    """source-round-<W>x<H>/Layout.mc under `root`, for `size` written <W>x<H>."""
    if not _SIZE.fullmatch(size):
        raise LayoutError(f"a size is <W>x<H>, for example 416x416: {size!r}")
    return Path(root) / f"source-round-{size}" / "Layout.mc"


def load_size(root, size: str) -> dict[str, Const]:
    """A size's constants, loaded strictly; its screen must match the size."""
    path = size_layout(root, size)
    if not path.is_file():
        raise LayoutError(f"{path.parent.name}/{path.name}: not found")
    consts = load(path)
    width, height = (int(n) for n in size.split("x"))
    got = tuple(consts[n].value if n in consts else None
                for n in ("SCREEN_WIDTH", "SCREEN_HEIGHT"))
    if got != (width, height):
        raise LayoutError(f"{path.parent.name}/{path.name}: SCREEN_WIDTH x SCREEN_HEIGHT "
                          f"is {got}, not {size}")
    return consts


def values(consts: dict[str, Const]) -> dict[str, int | list]:
    """Name to value."""
    return {name: c.value for name, c in consts.items()}


def parse(text: str, *, strict: bool = True, filename: str = "Layout.mc") -> dict[str, Const]:
    """The constants of `module Layout` in `text`, in declaration order.

    strict=False skips the tag and inline-number rules (to read an older
    Layout.mc written before them) but still evaluates every constant.
    """
    def fail(line: int, message: str):
        raise LayoutError(f"{filename}:{line}: {message}")

    # Comments first: they may hold anything (quotes, `;`, `/`). Each line's
    # tag is recorded before its comment goes.
    code_lines: list[str] = []
    tags: dict[int, tuple[str, str]] = {}  # line -> (tag, comment)
    for number, raw in enumerate(text.split("\n"), start=1):
        cut = raw.find("//")
        if cut < 0:
            code_lines.append(raw)
            continue
        comment = raw[cut:]
        code_lines.append(raw[:cut])
        if _TAG_LIKE.match(comment):
            m = _TAG.match(comment)
            if not m:
                fail(number, f"a tag comment must hold only `// @tag`: {comment.strip()!r}")
            tags[number] = (m.group(1), comment.strip())
    code = "\n".join(code_lines)

    def line_of(pos: int) -> int:
        return code.count("\n", 0, pos) + 1

    for bad, what in (("/*", "a block comment"), ('"', "a string literal"),
                      ("'", "a character literal")):
        pos = code.find(bad)
        if pos >= 0:
            fail(line_of(pos), f"{what} is not supported")

    # Enum members are names a formula may use: 0, 1, 2... in order.
    names: dict[str, int | list] = {}
    for m in _ENUM.finditer(code):
        index = 0
        for member in m.group(2).split(","):
            member = member.strip()
            if not member:
                continue
            if not _WORD.fullmatch(member):
                fail(line_of(m.start()), f"enum {m.group(1)}: unsupported member {member!r} "
                     "(explicit values are not supported)")
            if member in names:
                fail(line_of(m.start()), f"enum {m.group(1)}: duplicate member {member}")
            names[member] = index
            index += 1
    enum_members = set(names)

    m = _MODULE.search(code)
    if not m:
        fail(1, "no `module Layout {` found")
    consts: dict[str, Const] = {}
    tagged_lines: set[int] = set()
    pos = m.end()
    end = len(code)
    while True:
        while pos < end and code[pos].isspace():
            pos += 1
        if pos >= end:
            fail(line_of(m.start()), "module Layout is not closed")
        if code[pos] == "}":
            break
        word = _WORD.match(code, pos)
        start = pos
        if word and word.group(0) == "const":
            semi = code.find(";", pos)
            if semi < 0:
                fail(line_of(pos), "a const without `;`")
            line = line_of(start)
            const = _const(code[word.end():semi], line, names, enum_members, consts,
                           tags.get(line), strict, fail)
            consts[const.name] = const
            names[const.name] = const.value
            if const.tag is not None:
                tagged_lines.add(line)
            pos = semi + 1
            continue
        # Anything else (var, function, class, an annotation): skip it, to
        # its `;` or over its braced body.
        pos = _skip_statement(code, pos, fail, line_of)
        if "const" in re.findall(r"\b\w+\b", code[start:pos]):
            fail(line_of(start), "a const is only supported directly inside module Layout")

    if strict:
        for line, (_, comment) in sorted(tags.items()):
            if line not in tagged_lines:
                fail(line, f"a tag outside a literal const's first line: {comment!r}")
    return consts


def _skip_statement(code: str, pos: int, fail, line_of) -> int:
    """The position after the statement at `pos`: its `;`, or its closing
    brace when a `{` comes first."""
    start = pos
    while pos < len(code):
        ch = code[pos]
        if ch == ";":
            return pos + 1
        if ch == "}":
            fail(line_of(start), "unexpected `}`")
        if ch == "{":
            depth = 0
            while pos < len(code):
                if code[pos] == "{":
                    depth += 1
                elif code[pos] == "}":
                    depth -= 1
                    if depth == 0:
                        return pos + 1
                pos += 1
            fail(line_of(start), "unbalanced braces")
        pos += 1
    fail(line_of(start), "a statement without `;` or a body")
    return pos


def _strip_type(rhs: str) -> str:
    """The right-hand side up to a top-level `as` (its type)."""
    depth = 0
    for i, ch in enumerate(rhs):
        if ch in "([":
            depth += 1
        elif ch in ")]":
            depth -= 1
        elif depth == 0 and rhs.startswith("as", i) \
                and (i == 0 or not (rhs[i - 1].isalnum() or rhs[i - 1] == "_")) \
                and (i + 2 == len(rhs) or not (rhs[i + 2].isalnum() or rhs[i + 2] == "_")):
            return rhs[:i]
    return rhs


def _tokenize(expr: str) -> list[tuple[str, str]]:
    tokens = []
    pos = 0
    while pos < len(expr):
        if expr[pos:].strip() == "":
            break
        m = _TOKEN.match(expr, pos)
        if not m:
            raise ValueError(f"unsupported text {expr[pos:].strip()!r}")
        if m.group(1) is not None:
            tokens.append(("int", m.group(1)))
        elif m.group(2) is not None:
            tokens.append(("name", m.group(2)))
        else:
            tokens.append(("op", m.group(3)))
        pos = m.end()
    return tokens


def _const(body: str, line: int, names, enum_members, consts, tag_entry, strict, fail) -> Const:
    m = re.fullmatch(r"\s*([A-Za-z_]\w*)\s*=(.*)", body, re.S)
    if not m:
        fail(line, f"cannot read the const {body.strip()!r}")
    name = m.group(1)

    def err(reason: str):
        fail(line, f"{name}: {reason}")

    if name in consts:
        err("declared twice")
    if name in enum_members:
        err("clashes with an enum member")
    expr = " ".join(_strip_type(m.group(2)).split())
    if not expr:
        err("no value")
    try:
        tokens = _tokenize(expr)
    except ValueError as e:
        err(str(e))
    parser = _Parser(tokens, names, err)
    value = parser.parse()
    formula = parser.uses_name
    tag = tag_entry[0] if tag_entry else None

    if strict:
        if tag is not None and tag not in TAGS:
            err(f"unknown tag @{tag} (one of {', '.join('@' + t for t in TAGS)})")
        if formula:
            if tag is not None:
                err(f"a formula has no tag (found @{tag})")
            if parser.inline_number:
                err(f"a number inside a formula must be a named constant or a halving 2: {expr}")
            if parser.negated:
                err(f"no unary minus inside a formula: {expr}")
        else:
            if not parser.plain:
                err(f"a literal must be an integer or an array of integers: {expr}")
            if tag is None:
                err(f"a literal needs a tag ({', '.join('// @' + t for t in TAGS)})")
    return Const(name, value, tag, expr, line, formula)


class _Parser:
    """expr := term (('+'|'-') term)*
    term := unary (('*'|'/') unary)*
    unary := '-' INT | primary
    primary := INT | NAME | '(' expr ')' | '[' [expr (',' expr)* [',']] ']'
    """

    def __init__(self, tokens, names, err):
        self.tokens = tokens
        self.i = 0
        self.names = names
        self.err = err
        self.uses_name = False
        self.inline_number = False  # an INT other than a `/ 2`
        self.negated = False        # a unary minus
        self.plain = True           # only INT, -INT and arrays of them

    def parse(self):
        value = self.expr()
        if self.i < len(self.tokens):
            self.err(f"unexpected {self.tokens[self.i][1]!r}")
        return value

    def peek(self):
        return self.tokens[self.i] if self.i < len(self.tokens) else (None, None)

    def take(self):
        token = self.peek()
        if token[0] is None:
            self.err("unexpected end")
        self.i += 1
        return token

    def expr(self):
        value = self.term()
        while self.peek() in (("op", "+"), ("op", "-")):
            op = self.take()[1]
            self.plain = False
            right = self.term()
            value = self.arith(value, op, right)
        return value

    def term(self):
        value = self.unary()
        while self.peek() in (("op", "*"), ("op", "/")):
            op = self.take()[1]
            self.plain = False
            right = self.unary(after_divide=op == "/")
            value = self.arith(value, op, right)
        return value

    def unary(self, after_divide: bool = False):
        if self.peek() == ("op", "-"):
            self.take()
            kind, text = self.take()
            if kind != "int":
                self.err("unary minus is only supported on an integer literal")
            self.negated = True
            self.inline_number = True
            return self.check(-int(text))
        if self.peek()[0] == "int":
            text = self.take()[1]
            if not (after_divide and text == "2"):
                self.inline_number = True
            return self.check(int(text))
        return self.primary()

    def primary(self):
        kind, text = self.take()
        if kind == "name":
            self.uses_name = True
            if text not in self.names:
                self.err(f"undefined name {text} (names must be declared before use)")
            return self.names[text]
        if (kind, text) == ("op", "("):
            self.plain = False
            value = self.expr()
            if self.take() != ("op", ")"):
                self.err("missing `)`")
            return value
        if (kind, text) == ("op", "["):
            items = []
            while self.peek() != ("op", "]"):
                items.append(self.expr())
                if self.peek() == ("op", ","):
                    self.take()
                elif self.peek() != ("op", "]"):
                    self.err("expected `,` or `]` in an array")
            self.take()
            return items
        self.err(f"unexpected {text!r}")

    def arith(self, a, op, b):
        if not isinstance(a, int) or not isinstance(b, int):
            self.err("arithmetic on an array is not supported")
        if op == "+":
            value = a + b
        elif op == "-":
            value = a - b
        elif op == "*":
            value = a * b
        else:
            value = truncating_divide(a, b, self.err)
        return self.check(value)

    def check(self, value: int) -> int:
        if not INT_MIN <= value <= INT_MAX:
            self.err(f"{value} is outside the 32-bit Number range")
        return value


def truncating_divide(a: int, b: int, err=None) -> int:
    """a / b as Monkey C computes it for Numbers: truncated toward zero."""
    if b == 0:
        if err is None:
            raise ZeroDivisionError("division by zero")
        err("division by zero")
    q = abs(a) // abs(b)
    return -q if (a < 0) != (b < 0) else q
