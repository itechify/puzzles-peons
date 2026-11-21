# Copied from BiSpector tools/extract/dbd.py (read-only CASC tooling by the same author).
"""Minimal WoWDBDefs (.dbd) parser: pick the definition block for a layout hash."""
from __future__ import annotations

import re
from dataclasses import dataclass, field


@dataclass
class ColumnType:
    name: str
    type: str  # int, float, string, locstring
    foreign: str | None = None


@dataclass
class DefField:
    name: str
    type: str          # int/float/string/locstring
    size: int | None   # bits for ints
    signed: bool
    array: int         # 1 for scalars
    is_id: bool = False
    noninline: bool = False
    relation: bool = False

    @property
    def is_string(self):
        return self.type in ("string", "locstring")


@dataclass
class Definition:
    layouts: list[str] = field(default_factory=list)
    builds: list[str] = field(default_factory=list)
    comment: str = ""
    fields: list[DefField] = field(default_factory=list)


_FIELD_RE = re.compile(
    r"^(?:\$(?P<ann>[^$]+)\$)?(?P<name>[A-Za-z0-9_]+)(?:<(?P<size>u?\d+)>)?(?:\[(?P<arr>\d+)\])?")


def parse_dbd(text: str):
    lines = [ln.rstrip() for ln in text.splitlines()]
    columns: dict[str, ColumnType] = {}
    defs: list[Definition] = []
    i = 0
    if lines and lines[0].strip() == "COLUMNS":
        i = 1
        while i < len(lines) and lines[i].strip():
            ln = lines[i].strip()
            m = re.match(r"^(\w+)(?:<([^>]+)>)?\s+([A-Za-z0-9_]+)\??", ln)
            if m:
                columns[m.group(3)] = ColumnType(m.group(3), m.group(1), m.group(2))
            i += 1
    cur = None
    for ln in lines[i:]:
        s = ln.strip()
        if not s:
            cur = None
            continue
        if cur is None:
            cur = Definition()
            defs.append(cur)
        if s.startswith("LAYOUT "):
            cur.layouts += [x.strip().upper() for x in s[7:].split(",")]
        elif s.startswith("BUILD "):
            cur.builds += [x.strip() for x in s[6:].split(",")]
        elif s.startswith("COMMENT "):
            cur.comment += s[8:]
        else:
            m = _FIELD_RE.match(s)
            if not m:
                continue
            name = m.group("name")
            ann = (m.group("ann") or "").split(",")
            size = m.group("size")
            col = columns.get(name)
            ctype = col.type if col else "int"
            signed = True
            bits = None
            if size:
                signed = not size.startswith("u")
                bits = int(size.lstrip("u"))
            cur.fields.append(DefField(
                name=name, type=ctype, size=bits, signed=signed,
                array=int(m.group("arr")) if m.group("arr") else 1,
                is_id="id" in ann, noninline="noninline" in ann, relation="relation" in ann))
    return columns, defs


def _ver_tuple(v):
    try:
        return tuple(int(x) for x in v.split("-")[0].split("."))
    except ValueError:
        return (0,)


def select_definition(text: str, layout_hash: int, build: str):
    """Return (definition, how) where how explains the match."""
    _, defs = parse_dbd(text)
    lh = f"{layout_hash:08X}"
    by_layout = [d for d in defs if lh in d.layouts]
    exact = [d for d in by_layout if build in d.builds]
    if exact:
        return exact[0], f"layout {lh} + build {build}"
    if by_layout:
        return by_layout[0], f"layout {lh} (build {build} not listed)"
    # nearest build within the same major.minor
    target = _ver_tuple(build)
    best, best_d = None, None
    for d in defs:
        for b in d.builds:
            vb = _ver_tuple(b)
            if vb[:2] == target[:2]:
                dist = abs(vb[-1] - target[-1]) if len(vb) == 4 and len(target) == 4 else 1 << 30
                if best is None or dist < best:
                    best, best_d = dist, d
    if best_d:
        return best_d, f"nearest build in {target[0]}.{target[1]} (layout {lh} unknown)"
    return None, f"no definition for layout {lh}"

