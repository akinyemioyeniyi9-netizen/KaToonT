#!/usr/bin/env python3
"""Design-token checks (KAT-003 s10, KAT-004, KAT-D27):

1. tokens.json colour components match their hex value
2. every listed contrast pair meets its minimum (WCAG 2.2 formula), and
   documented KAT-004 ratios match the computed value to 0.01
3. every spring settles within its maxSettleMs (2% band)
4. every component state names a sound, haptic and reduced-motion twin,
   and every named sound or haptic exists
5. no hard-coded colour in GDScript or scenes outside the generated file
"""
from __future__ import annotations

import json
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOKENS = json.loads((ROOT / "design/tokens.json").read_text(encoding="utf-8"))
GENERATED = ROOT / "app/src/brand/tokens.gd"


def lookup(path: str) -> dict:
    node = TOKENS
    for part in path.split("."):
        node = node[part]
    return node


def channel(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def luminance(hex_value: str) -> float:
    h = hex_value.lstrip("#")
    r, g, b = (channel(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a: str, b: str) -> float:
    la, lb = sorted((luminance(a), luminance(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def spring_settle_time(stiffness: float, ratio: float, band: float = 0.02) -> float:
    """Time after which a unit step response stays within the band (mass 1)."""
    omega = math.sqrt(stiffness)
    dt, x, v, t, last_out = 1 / 2000, 0.0, 0.0, 0.0, 0.0
    while t < 5.0:
        a = -stiffness * (x - 1.0) - 2 * ratio * omega * v
        v += a * dt
        x += v * dt
        t += dt
        if abs(x - 1.0) > band:
            last_out = t
    return last_out


def check_colours(errors: list[str]) -> None:
    def walk(node, path):
        for k, v in node.items():
            if k.startswith("$"):
                continue
            if isinstance(v, dict) and "$value" in v:
                val = v["$value"]
                h = val["hex"].lstrip("#")
                expected = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
                if any(abs(a - b) > 0.001 for a, b in zip(val["components"], expected)):
                    errors.append(f"{'.'.join(path + [k])}: components do not match {val['hex']}")
            elif isinstance(v, dict):
                walk(v, path + [k])
    walk(TOKENS["color"], ["color"])


def check_contrast(errors: list[str]) -> None:
    for pair in TOKENS["$extensions"]["com.katoont.contrast"]["pairs"]:
        ratio = contrast(lookup(pair["fg"])["$value"]["hex"], lookup(pair["bg"])["$value"]["hex"])
        label = f"{pair['fg']} on {pair['bg']}"
        if ratio < pair["min"]:
            errors.append(f"contrast {label}: {ratio:.2f} below {pair['min']}")
        if "documented" in pair and abs(round(ratio, 2) - pair["documented"]) > 0.011:
            errors.append(f"contrast {label}: computed {ratio:.2f}, KAT-004 says {pair['documented']}")


def check_springs(errors: list[str]) -> None:
    for name, tok in TOKENS["spring"].items():
        if name.startswith("$"):
            continue
        s = tok["$extensions"]["com.katoont.spring"]
        settle = spring_settle_time(s["stiffness"], s["dampingRatio"]) * 1000
        if settle > s["maxSettleMs"]:
            errors.append(f"spring.{name}: settles in {settle:.0f} ms, limit {s['maxSettleMs']} ms")


def check_states(errors: list[str]) -> None:
    sounds = {k for k in TOKENS["sound"] if not k.startswith("$")}
    haptics = {f"haptic.{k}" for k in TOKENS["haptic"] if not k.startswith("$")}
    for name, spec in TOKENS["$extensions"]["com.katoont.states"].items():
        if name.startswith("$"):
            continue
        for key in ("sound", "haptic", "motion", "reducedMotion"):
            if not spec.get(key):
                errors.append(f"state {name}: missing {key}")
        if spec.get("sound", "none") not in sounds | {"none"}:
            errors.append(f"state {name}: unknown sound {spec['sound']}")
        if spec.get("haptic", "none") not in haptics | {"none"}:
            errors.append(f"state {name}: unknown haptic {spec['haptic']}")


# The one allowed form: Color.html(<variable>) marked "# data-colour".
DATA_COLOUR = re.compile(r"Color\.html\([a-z_][a-z0-9_]*\).*# data-colour$")
HARD_CODED = re.compile(r"Color8?\s*\(|Color\.html|Color\.from_|#[0-9A-Fa-f]{6}\b|Color\([0-9.]")


def check_hard_coded(errors: list[str]) -> None:
    for path in sorted((ROOT / "app/src").rglob("*")):
        if path == GENERATED or path.suffix not in {".gd", ".tscn", ".tres"}:
            continue
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if path.suffix == ".gd" and line.lstrip().startswith("#"):
                continue  # whole-line comment
            if DATA_COLOUR.search(line):
                continue  # parses a colour the child chose (project or manifest data), not styling
            if HARD_CODED.search(line):
                errors.append(f"{path.relative_to(ROOT)}:{number}: hard-coded colour; use a Tokens constant")


def main() -> int:
    errors: list[str] = []
    for check in (check_colours, check_contrast, check_springs, check_states, check_hard_coded):
        check(errors)
    if errors:
        print("FAIL:\n  " + "\n  ".join(errors))
        return 1
    print("ok: colours, contrast, springs, state contract and no hard-coded colours")
    return 0


if __name__ == "__main__":
    sys.exit(main())
