#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Audits the bundled character GLBs against the budgets in the manifest.

Standard library only, so CI can run it without Blender. Checks triangles,
bones, influences per vertex (one JOINTS set = at most 4), texture sizes,
required clips and the hat socket, and that every manifest file exists.

Usage: python3 assets/pipeline/glb_audit.py [app/assets]   (exit 1 on failure)
"""
from __future__ import annotations

import json
import struct
import sys
from pathlib import Path

REQUIRED_CLIPS = {"idle", "react", "land"}
COMPONENTS = {5121: 1, 5123: 2, 5125: 4, 5126: 4}


def read_glb(path: Path) -> tuple[dict, bytes]:
    data = path.read_bytes()
    magic, version, _length = struct.unpack_from("<III", data, 0)
    if magic != 0x46546C67 or version != 2:
        raise ValueError(f"{path} is not a glTF 2.0 binary")
    jlen, _jtype = struct.unpack_from("<II", data, 12)
    doc = json.loads(data[20:20 + jlen])
    blob = b""
    off = 20 + jlen
    if off < len(data):
        blen, _btype = struct.unpack_from("<II", data, off)
        blob = data[off + 8:off + 8 + blen]
    return doc, blob


def triangles(doc: dict) -> int:
    total = 0
    for mesh in doc.get("meshes", []):
        for prim in mesh["primitives"]:
            if prim.get("mode", 4) != 4:
                continue
            acc = doc["accessors"][prim["indices"]] if "indices" in prim else doc["accessors"][prim["attributes"]["POSITION"]]
            total += acc["count"] // 3
    return total


def image_sizes(doc: dict, blob: bytes) -> list[tuple[str, int, int]]:
    out = []
    for img in doc.get("images", []):
        view = doc["bufferViews"][img["bufferView"]]
        head = blob[view.get("byteOffset", 0):view.get("byteOffset", 0) + 24]
        if head[:8] == b"\x89PNG\r\n\x1a\n":
            w, h = struct.unpack(">II", head[16:24])
            out.append((img.get("name", "?"), w, h))
    return out


def audit(assets: Path) -> list[str]:
    errors: list[str] = []
    manifest = json.loads((assets / "characters/manifest.json").read_text())
    budgets = manifest["budgets"]

    def res(p: str) -> Path:
        return assets / p.removeprefix("res://assets/")

    char = manifest["character"]
    doc, blob = read_glb(res(char["file"]))
    kato_tris = triangles(doc)
    if kato_tris > budgets["kato_triangles"]:
        errors.append(f"Kato: {kato_tris} triangles > {budgets['kato_triangles']}")
    if kato_tris != char["triangles"]:
        errors.append(f"Kato: GLB has {kato_tris} triangles, manifest says {char['triangles']}")
    for skin in doc.get("skins", []):
        if len(skin["joints"]) > budgets["bones"]:
            errors.append(f"Kato: {len(skin['joints'])} bones > {budgets['bones']}")
    for mesh in doc.get("meshes", []):
        for prim in mesh["primitives"]:
            if "JOINTS_1" in prim["attributes"]:
                errors.append(f"{mesh['name']}: more than {budgets['influences']} influences per vertex")
    for name, w, h in image_sizes(doc, blob):
        if max(w, h) > budgets["texture_px"]:
            errors.append(f"texture {name} is {w}x{h} > {budgets['texture_px']}")
    clips = {a["name"] for a in doc.get("animations", [])}
    missing = REQUIRED_CLIPS - clips
    if missing:
        errors.append(f"Kato is missing clips {sorted(missing)}")
    nodes = {n.get("name") for n in doc.get("nodes", [])}
    for socket in char["sockets"].values():
        if socket not in nodes:
            errors.append(f"Kato has no socket bone {socket}")

    for slot, spec in manifest["slots"].items():
        for part in spec["parts"]:
            if "file" not in part:
                continue
            pdoc, pblob = read_glb(res(part["file"]))
            t = triangles(pdoc)
            if t > budgets["hat_triangles"]:
                errors.append(f"{part['id']}: {t} triangles > {budgets['hat_triangles']}")
            if kato_tris + t > budgets["worn_triangles"]:
                errors.append(f"Kato wearing {part['id']}: {kato_tris + t} triangles > {budgets['worn_triangles']}")
            for name, w, h in image_sizes(pdoc, pblob):
                if max(w, h) > budgets["texture_px"]:
                    errors.append(f"{part['id']} texture {name} too large")
            thumb = res(part["thumbnail"])
            if not thumb.exists():
                errors.append(f"{part['id']}: thumbnail missing")
    return errors


def main(argv: list[str]) -> int:
    assets = Path(argv[0]) if argv else Path(__file__).resolve().parents[2] / "app/assets"
    errors = audit(assets)
    for e in errors:
        print("FAIL:", e)
    if not errors:
        print("asset audit: all budgets met")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
