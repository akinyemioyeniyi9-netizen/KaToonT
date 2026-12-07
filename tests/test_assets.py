"""PR-05 asset checks: GLB budgets, manifest integrity and proof sound loudness.

Standard library only (runs in the guards job without Blender or numpy).
"""
from __future__ import annotations

import importlib.util
import json
import struct
import unittest
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "app/assets"


def _load(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


audit = _load("glb_audit", ROOT / "assets/pipeline/glb_audit.py")
sounds = _load("make_sounds", ROOT / "assets/pipeline/audio/make_sounds.py")


class GlbBudgets(unittest.TestCase):
    def test_all_bundled_character_assets_meet_budgets(self):
        self.assertEqual(audit.audit(ASSETS), [])

    def test_manifest_matches_budgets_in_kat_004(self):
        m = json.loads((ASSETS / "characters/manifest.json").read_text())
        self.assertEqual(m["budgets"]["worn_triangles"], 10000)
        self.assertEqual(m["budgets"]["bones"], 64)
        self.assertEqual(m["budgets"]["influences"], 4)
        self.assertEqual(m["budgets"]["texture_px"], 1024)
        self.assertEqual([p["id"] for p in m["slots"]["hat"]["parts"]],
                         ["hat_clapper", "hat_cap", "hat_crown", "hat_bow"])

    def test_wearable_slots_from_pr_12b(self):
        m = json.loads((ASSETS / "characters/manifest.json").read_text())
        for slot in ("ears", "eyewear", "neck", "feet", "tail"):
            spec = m["slots"][slot]
            self.assertEqual(spec["attach"], "skinned", slot)
            made = [p for p in spec["parts"] if not p.get("builtin")]
            self.assertGreaterEqual(len(made), 2, slot)
            for p in made:
                self.assertIn(p["recolour"], ("part", "body"))
                self.assertTrue((ASSETS / p["file"].removeprefix("res://assets/")).exists(), p["id"])
        for slot in ("ears", "tail"):
            spec = m["slots"][slot]
            ids = [p["id"] for p in spec["parts"]]
            self.assertEqual(ids[0], spec["default"])
            self.assertTrue(spec["parts"][0]["builtin"])

    def test_audit_catches_a_slot_hiding_a_node_kato_lacks(self):
        import shutil
        import tempfile
        with tempfile.TemporaryDirectory() as tmp:
            dst = Path(tmp) / "assets"
            shutil.copytree(ASSETS / "characters", dst / "characters")
            mf = dst / "characters/manifest.json"
            m = json.loads(mf.read_text())
            m["slots"]["ears"]["replaces"].append("Kato_Ear.X")
            m["budgets"]["slot_triangles"]["neck"] = 10
            mf.write_text(json.dumps(m))
            errors = "\n".join(audit.audit(dst))
            self.assertIn("Kato_Ear.X", errors)
            self.assertIn("slot neck", errors)

    def test_thumbnails_are_256_png(self):
        for png in (ASSETS / "characters/thumbs").glob("*.png"):
            head = png.read_bytes()[:24]
            self.assertEqual(head[:8], b"\x89PNG\r\n\x1a\n")
            self.assertEqual(struct.unpack(">II", head[16:24]), (256, 256), png.name)


class ProofSounds(unittest.TestCase):
    def _samples(self, path: Path):
        with wave.open(str(path), "rb") as w:
            self.assertEqual(w.getframerate(), 48000)
            self.assertEqual(w.getnchannels(), 1)
            frames = w.readframes(w.getnframes())
        return [v / 32767 for v in struct.unpack(f"<{len(frames) // 2}h", frames)]

    def test_sounds_meet_length_loudness_and_peak_targets(self):
        tokens = json.loads((ROOT / "design/tokens.json").read_text())["sound"]
        for sid in ("ui.tap", "ui.pickup", "ui.land", "ui.snap", "ui.nope", "ui.undo", "kato.giggle",
                    "kato.hello.bright", "kato.hello.bouncy", "kato.hello.warm"):
            x = self._samples(ASSETS / "audio" / sounds.file_name(sid))
            ms = len(x) / 48.0
            self.assertAlmostEqual(ms, tokens[sid]["$value"], delta=tokens[sid]["$value"] * 0.1, msg=sid)
            self.assertAlmostEqual(sounds.loudness_lufs(x), -24.0, delta=1.5, msg=sid)
            self.assertLessEqual(sounds.true_peak_dbtp(x), -1.0, msg=sid)


if __name__ == "__main__":
    unittest.main()
