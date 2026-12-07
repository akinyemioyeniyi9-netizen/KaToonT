#!/usr/bin/env python3
"""Fails if the exported iOS project still ships Godot's own splash image.

Usage: tools/check_ios_splash.py <exported-xcode-project-dir>
Our boot splash is a 64x64 solid ground colour (app/assets/brand/launch/
boot_ground.png), so any splash-named PNG larger than that is Godot's default
logo. Prints every splash image it finds."""
from __future__ import annotations

import struct
import sys
from pathlib import Path


def png_size(path: Path) -> tuple[int, int]:
    head = path.read_bytes()[:24]
    if head[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path} is not a PNG")
    return struct.unpack(">II", head[16:24])


def find_splashes(root: Path) -> list[Path]:
    return sorted(p for p in root.rglob("*.png") if "splash" in p.name.lower() or "launch" in p.parent.name.lower())


def main(argv: list[str]) -> int:
    root = Path(argv[0])
    found = find_splashes(root)
    bad = []
    for p in found:
        w, h = png_size(p)
        print(f"{p.relative_to(root)}: {w}x{h}")
        if max(w, h) > 64:
            bad.append(p)
    if bad:
        print("FAIL: Godot's default splash is still in the iOS project", file=sys.stderr)
        return 1
    print(f"ok: {len(found)} splash image(s), none larger than 64x64")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
