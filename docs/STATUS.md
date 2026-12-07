# Build status and next steps

Updated after every merged pull request so work can pause and resume without loss.

## Done

| KAT-005 | PR | Merged | Notes |
| --- | --- | --- | --- |
| PR-01 Repository foundation | #1 | 2026-12-07 | Godot pinned to 4.8-rc2 (4.8-stable not yet released) |
| PR-02 CI baseline and privacy guards | #2 | 2026-12-07 | Linux tests, Android APK (0 permissions), unsigned iOS IPA, gitleaks, SPDX |

## Next steps

1. **PR-03 Design tokens pipeline and first KUI components:** `design/tokens.json` (DTCG 2025.10) from KAT-004 V2.2, Python generator to a Godot Theme and a GDScript Tokens class, drift, hard-coded-value and contrast checks in CI, three KUI components (button, icon button, card) with tests. Add Fredoka and Atkinson Hyperlegible Next (OFL) and the official logo SVG from KAT-004.
2. PR-04 Domain core and atomic storage.
3. When Godot 4.8-stable ships: update `tools/versions.env` (URL, file names, SHA-512 from `SHA512-SUMS.txt`), `docs/STACK.md`, `tools/dependencies.json`, `THIRD_PARTY_NOTICES.md`.

## Open items for the Sponsor

- None blocking. Optional: try the CI builds on your phones (docs/BUILDS.md).

## Known limitations

- Official Godot export templates still contain the engine's networking modules. Android cannot use them (no `INTERNET` permission, enforced by the OS). Custom templates without networking modules, and an iOS network-symbol check, are planned for PR-08.
- The app icon is a placeholder until the KAT-004 logo lands (PR-03 / PR-42).
