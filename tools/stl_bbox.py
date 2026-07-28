#!/usr/bin/env python3
"""Measure the bounding box of an STL file.

OpenSCAD cannot inspect imported geometry, so layered_sculpture.scad needs the
raw bounding box of your STL in order to centre and scale it exactly. Run this
script and either paste the printed vectors into the Customizer, or let it
rewrite the defaults in the .scad file for you.

    python3 tools/stl_bbox.py model.stl
    python3 tools/stl_bbox.py model.stl --update layered_sculpture.scad

Handles both binary and ASCII STL. No third-party dependencies.
"""

from __future__ import annotations

import argparse
import re
import struct
import sys
from pathlib import Path

# An ASCII STL must start with "solid", but so can a badly written binary one,
# so the file length is what actually decides.
BINARY_HEADER = 84
BINARY_TRIANGLE = 50


def _looks_binary(data: bytes) -> bool:
    if len(data) < BINARY_HEADER:
        return False
    (count,) = struct.unpack_from("<I", data, 80)
    return len(data) == BINARY_HEADER + count * BINARY_TRIANGLE


def _binary_vertices(data: bytes):
    (count,) = struct.unpack_from("<I", data, 80)
    offset = BINARY_HEADER
    for _ in range(count):
        # 12 bytes of normal, then three vertices, then a 2 byte attribute word.
        for v in range(3):
            yield struct.unpack_from("<3f", data, offset + 12 + v * 12)
        offset += BINARY_TRIANGLE


VERTEX_RE = re.compile(
    r"vertex\s+(-?[\d.eE+-]+)\s+(-?[\d.eE+-]+)\s+(-?[\d.eE+-]+)"
)


def _ascii_vertices(data: bytes):
    text = data.decode("utf-8", errors="replace")
    for match in VERTEX_RE.finditer(text):
        yield tuple(float(g) for g in match.groups())


def bounding_box(path: Path):
    """Return (min_corner, max_corner) as two 3-tuples of floats."""
    data = path.read_bytes()
    vertices = _binary_vertices(data) if _looks_binary(data) else _ascii_vertices(data)

    lo = [float("inf")] * 3
    hi = [float("-inf")] * 3
    found = False
    for vertex in vertices:
        found = True
        for axis in range(3):
            value = vertex[axis]
            if value < lo[axis]:
                lo[axis] = value
            if value > hi[axis]:
                hi[axis] = value

    if not found:
        raise ValueError(f"no vertices found in {path}")
    return tuple(lo), tuple(hi)


def _fmt(vector) -> str:
    return "[" + ", ".join(f"{v:.4f}".rstrip("0").rstrip(".") for v in vector) + "]"


def update_scad(scad_path: Path, lo, hi) -> None:
    """Rewrite the stl_min / stl_max defaults in a .scad file, in place."""
    text = scad_path.read_text()
    for name, vector in (("stl_min", lo), ("stl_max", hi)):
        pattern = re.compile(rf"^(\s*{name}\s*=\s*)\[[^\]]*\](\s*;)", re.MULTILINE)
        text, count = pattern.subn(
            lambda m, v=vector: f"{m.group(1)}{_fmt(v)}{m.group(2)}", text
        )
        if count == 0:
            raise ValueError(f"could not find a '{name} = [...]' assignment in {scad_path}")
    scad_path.write_text(text)


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("stl", type=Path, help="STL file to measure")
    parser.add_argument("--update", type=Path, metavar="SCAD",
                        help="rewrite stl_min/stl_max in this .scad file")
    args = parser.parse_args(argv)

    if not args.stl.is_file():
        print(f"error: no such file: {args.stl}", file=sys.stderr)
        return 1

    try:
        lo, hi = bounding_box(args.stl)
    except (ValueError, struct.error) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1

    size = tuple(hi[i] - lo[i] for i in range(3))
    center = tuple((hi[i] + lo[i]) / 2 for i in range(3))

    print(f"file    {args.stl}")
    print(f"size    {_fmt(size)}")
    print(f"center  {_fmt(center)}")
    print()
    print("Paste into the Customizer (or the .scad defaults):")
    print(f"  stl_min = {_fmt(lo)};")
    print(f"  stl_max = {_fmt(hi)};")

    if args.update:
        if not args.update.is_file():
            print(f"error: no such file: {args.update}", file=sys.stderr)
            return 1
        try:
            update_scad(args.update, lo, hi)
        except ValueError as exc:
            print(f"error: {exc}", file=sys.stderr)
            return 1
        print()
        print(f"updated {args.update}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
