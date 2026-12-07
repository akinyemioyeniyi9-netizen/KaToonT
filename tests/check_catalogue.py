#!/usr/bin/env python3
"""Audits the shape and colour catalogues (KAT-002 AC-F02.1, AC-F02.6, AC-F02.7).

Exactly 20 unique shapes in four named categories of five, stable IDs
shape.<lowercase-name>, and exactly 48 unique colours in six named groups of
eight. Runs in the guards job so a count can never drift unnoticed.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CAT = ROOT / "app/assets/catalogue"
SHAPE_NAMES = {
    "Basic": ["Circle", "Oval", "Square", "Rectangle", "Triangle"],
    "Polygons": ["Diamond", "Pentagon", "Hexagon", "Octagon", "Trapezoid"],
    "Curves": ["Semicircle", "Crescent", "Ring", "Teardrop", "Cloud"],
    "Symbols": ["Star", "Heart", "Arrow", "Cross", "Lightning bolt"],
}
GROUPS = ["Basic", "Vibrant", "Pastel", "Skin tones", "Nature", "Neutral"]


def main() -> int:
    errors: list[str] = []
    shapes = json.loads((CAT / "shapes.json").read_text())
    cats = {c["id"]: c["name"] for c in shapes["categories"]}
    if list(cats.values()) != list(SHAPE_NAMES):
        errors.append(f"shape categories are {list(cats.values())}")
    if len(shapes["shapes"]) != 20:
        errors.append(f"{len(shapes['shapes'])} shapes, expected exactly 20")
    ids = [s["id"] for s in shapes["shapes"]]
    if len(set(ids)) != len(ids):
        errors.append("duplicate shape IDs")
    for s in shapes["shapes"]:
        if s["id"] != "shape." + s["name"].lower().replace(" ", "-"):
            errors.append(f"{s['id']} does not match its name {s['name']}")
        if s["name"] not in SHAPE_NAMES.get(cats.get(s["category"], ""), []):
            errors.append(f"{s['name']} is in the wrong category {s['category']}")

    pal = json.loads((CAT / "palette.json").read_text())
    groups = {g["id"]: g["name"] for g in pal["groups"]}
    if list(groups.values()) != GROUPS:
        errors.append(f"colour groups are {list(groups.values())}")
    cols = pal["colours"]
    if len(cols) != 48:
        errors.append(f"{len(cols)} colours, expected exactly 48")
    hexes = [c["hex"].upper() for c in cols]
    if len(set(hexes)) != len(hexes):
        errors.append("duplicate colours")
    if len({c["name"] for c in cols}) != len(cols):
        errors.append("duplicate colour names")
    for g in groups:
        n = sum(1 for c in cols if c["group"] == g)
        if n != 8:
            errors.append(f"group {g} has {n} colours, expected 8")
    for c in cols:
        if not re.fullmatch(r"#[0-9A-Fa-f]{6}", c["hex"]):
            errors.append(f"{c['name']} has a bad colour {c['hex']}")
    if errors:
        print("FAIL:\n  " + "\n  ".join(errors))
        return 1
    print("ok: 20 shapes in 4 categories of 5, 48 colours in 6 groups of 8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
