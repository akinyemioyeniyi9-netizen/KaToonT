# Build status and next steps

Updated after every merged pull request so work can pause and resume without loss.

## Done

| KAT-005 | PR | Merged | Notes |
| --- | --- | --- | --- |
| PR-01 Repository foundation | #1 | 2026-12-07 | Godot pinned to 4.8-rc2 (4.8-stable not yet released) |
| PR-02 CI baseline and privacy guards | #2 | 2026-12-07 | Linux tests, Android APK (0 permissions), unsigned iOS IPA (Xcode 26), gitleaks, SPDX |
| PR-03 Design tokens and first KUI components | #3 | 2026-12-07 | tokens.json, generator, CI checks, KuiButton, KuiIconButton, KuiCard, bundled OFL fonts |

## Next steps

1. **PR-04 Domain core and atomic storage** (KAT-F12, N01, N04; G06): typed Project and Character model, command bus with undo and redo, versioned JSON with `schemaVersion`, atomic write (temp file, flush, validate, rename) and last-good recovery, iOS and Android backup-exclusion plugins (`native/ios`, `native/android`), headless GdUnit4 tests, fault-injection test seed. Domain code in `app/src/domain` has no engine node calls (ADR-004, ADR-007).
2. PR-05 Kato and 3D character assembly proof, PR-06 MP4 export proof, PR-07 screen-reader feasibility, PR-08 gate evidence (PR-08 also adds custom templates without networking modules).
3. When Godot 4.8-stable ships: update `tools/versions.env` (URL, file names, SHA-512 from `SHA512-SUMS.txt`), `docs/STACK.md`, `tools/dependencies.json`, `THIRD_PARTY_NOTICES.md`.

## Open items for the Sponsor

- None blocking. Optional: try the CI builds on your phones (docs/BUILDS.md).

## Known limitations

- Official Godot export templates still contain the engine's networking modules. Android cannot use them (no `INTERNET` permission, enforced by the OS). Custom templates without networking modules, and an iOS network-symbol check, are planned for PR-08.
- The app icon is a placeholder; the official supplied logo SVG has not been provided in the repo yet (PR-42 final logo and icon). KUI components use theme styleboxes now; 3D thumbnails, shaders and sounds come in PR-05, PR-09 and PR-30.
- Fonts are bundled but not yet applied to every Label; PR-10 (component library) applies display and body faces consistently.
