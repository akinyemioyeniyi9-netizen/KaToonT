# Build status and next steps

Updated after every merged pull request so work can pause and resume without loss.

## Done

| KAT-005 | PR | Merged | Notes |
| --- | --- | --- | --- |
| PR-01 Repository foundation | #1 | 2026-12-07 | Godot pinned to 4.8-rc2 (4.8-stable not yet released) |
| PR-02 CI baseline and privacy guards | #2 | 2026-12-07 | Linux tests, Android APK (0 permissions), unsigned iOS IPA (Xcode 26), gitleaks, SPDX |
| PR-03 Design tokens and first KUI components | #3 | 2026-12-07 | tokens.json, generator, CI checks, KuiButton, KuiIconButton, KuiCard, bundled OFL fonts |
| PR-04 Domain core and atomic storage | #4 | 2026-12-07 | Project and Character model, command bus with undo and redo, versioned JSON, atomic save with last-good recovery, fault-injection seed, backup-exclusion source and Android `allowBackup=false` check |

## Next steps

1. **PR-05 Kato and 3D character assembly proof** (KAT-F01, F08, F13; G02, G08): Blender 5.2 to GLB pipeline in `assets/pipeline`, Kato rigged with idle, react and land, clay-light material and one lighting mood, plush variant, drag-and-drop part assembly with a tap alternative, `fx.land` with sound and haptic, spatial audio spike. Uses `Project`, `Character` and `CommandBus` from PR-04 (`app/src/domain`). Needs Blender: install it in CI or the dev container from the official free release with a pinned checksum, and record it in `docs/STACK.md`.
2. PR-06 MP4 export proof (also builds the native plugin infrastructure and wires `KaToonTStorage` so `BackupExclusion` becomes real), PR-07 screen-reader feasibility, PR-08 gate evidence (custom templates without networking modules, iOS symbol scan).
3. When Godot 4.8-stable ships: update `tools/versions.env`, `docs/STACK.md`, `tools/dependencies.json`, `THIRD_PARTY_NOTICES.md`.

## Open items for the Sponsor

- None blocking. Optional: try the CI builds on your phones (docs/BUILDS.md).

## Known limitations

- iOS backup exclusion: the Swift source exists but is not built into the app or run on a device yet (PR-06). `BackupExclusion` reports unavailable until then. Android relies on `allowBackup=false` plus app-private storage, checked in CI.
- The fault-injection test runs 100 cycles; the 1,000-cycle suite and the device run are PR-15.
- Official Godot export templates still contain the engine's networking modules. Android cannot use them (no `INTERNET` permission, enforced by the OS). Custom templates without networking modules, and an iOS network-symbol check, are planned for PR-08.
- The app icon is a placeholder; the official supplied logo SVG has not been provided in the repo yet (PR-42 final logo and icon). KUI components use theme styleboxes now; 3D thumbnails, shaders and sounds come in PR-05, PR-09 and PR-30.
- Fonts are bundled but not yet applied to every Label; PR-10 (component library) applies display and body faces consistently.
