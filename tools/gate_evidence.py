#!/usr/bin/env python3
"""Validates evidence/gates.json and prints the technology-lock position.

Usage:
  tools/gate_evidence.py --check     validate the schema and the honesty rules
  tools/gate_evidence.py --report    print a table (markdown) and the lock verdict

Rules (KAT-003 V1.0 section 10): a gate is PASS only with a device, build SHA,
artifact, measurements and an evidence link; anything else is NOT TESTED or
FAIL; every gate that is not PASS blocks the technology lock.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "evidence" / "gates.json"
IDS = [f"G{n:02d}" for n in range(1, 11)]
STATUSES = {"PASS", "FAIL", "NOT TESTED"}
PASS_FIELDS = ["device_os", "engine_versions", "build_sha", "artifact_hash", "measurements", "evidence_links"]


def load(path: Path = DATA) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def validate(doc: dict) -> list[str]:
    errors: list[str] = []
    gates = doc.get("gates", [])
    if [g.get("id") for g in gates] != IDS:
        errors.append(f"gates must be exactly {IDS[0]} to {IDS[-1]} in order")
    for g in gates:
        gid = g.get("id", "?")
        status = g.get("status")
        if status not in STATUSES:
            errors.append(f"{gid}: status must be one of {sorted(STATUSES)}")
        for key in ("title", "automated", "missing", "limitations"):
            if key not in g:
                errors.append(f"{gid}: missing '{key}'")
        if status == "PASS":
            for key in PASS_FIELDS:
                if not g.get(key):
                    errors.append(f"{gid}: PASS needs '{key}'")
            if g.get("missing"):
                errors.append(f"{gid}: PASS cannot list missing evidence")
        elif status == "NOT TESTED" and not g.get("missing"):
            errors.append(f"{gid}: NOT TESTED must say what is missing")
    g10 = next((g for g in gates if g.get("id") == "G10"), None)
    if g10 and g10.get("status") == "PASS" and any(g.get("status") != "PASS" for g in gates if g.get("id") != "G10"):
        errors.append("G10 cannot pass while another gate is not PASS")
    return errors


def lock_verdict(doc: dict) -> tuple[bool, list[str]]:
    blockers = [g["id"] for g in doc["gates"] if g["status"] != "PASS"]
    return (not blockers, blockers)


def report(doc: dict) -> str:
    lines = ["| Gate | Title | Status | Missing before PASS |", "| --- | --- | --- | --- |"]
    for g in doc["gates"]:
        lines.append(f"| {g['id']} | {g['title']} | {g['status']} | {'; '.join(g['missing']) or 'none'} |")
    ok, blockers = lock_verdict(doc)
    lines.append("")
    lines.append("Technology lock: " + ("READY for the Sponsor's decision" if ok else "BLOCKED by " + ", ".join(blockers)))
    return "\n".join(lines)


def main(argv: list[str]) -> int:
    doc = load()
    errors = validate(doc)
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    if "--report" in argv:
        print(report(doc))
    else:
        print("ok: gate evidence file is valid; lock " + ("ready" if lock_verdict(doc)[0] else "blocked"))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
