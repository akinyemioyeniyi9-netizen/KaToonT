# Build status and next steps

Updated after every merged pull request so work can pause and resume without loss.

## Done

| KAT-005 | PR | Merged | Notes |
| --- | --- | --- | --- |
| PR-01 Repository foundation | #1 | 2026-12-07 | Godot pinned to 4.8-rc2 (4.8-stable not yet released) |
| PR-02 CI baseline and privacy guards | #2 | 2026-12-07 | Linux tests, Android APK (0 permissions), unsigned iOS IPA (Xcode 26), gitleaks, SPDX |
| PR-03 Design tokens and first KUI components | #3 | 2026-12-07 | tokens.json, generator, CI checks, KuiButton, KuiIconButton, KuiCard, bundled OFL fonts |
| PR-04 Domain core and atomic storage | #4 | 2026-12-07 | Project and Character model, command bus with undo and redo, versioned JSON, atomic save with last-good recovery, fault-injection seed, backup-exclusion source and Android `allowBackup=false` check |
| PR-05 Kato and 3D character assembly proof | #7 | 2026-12-07 | Blender 5.2.5 LTS (bpy, hash-pinned) builds Kato, 4 hats, thumbnails and manifest from code; plush fur shells, warm studio mood, drag-and-drop and tap assembly via CommandBus, fx.land with sound and haptic, spatial audio spike; asset-pipeline CI job; Android VIBRATE allowlisted; viewport now 390x844 pt |
| PR-06 On-device MP4 export proof | #13 | 2026-12-07 | Offscreen 720x1280 render of the Kato stage from a frame clock, offline audio mix (same pan and distance rules as the live stage, -1 dBFS ceiling), 10 s proof movie; `katoont_native` godot-cpp extension with AVAssetWriter and MediaCodec/MediaMuxer encoders and the `KaToonTStorage` singleton (backup exclusion now wired); CI job muxes the PNG frames and checks frame counters and tone onsets in the MP4 |

## Next steps

1. PR-07 screen-reader feasibility (drives the PR-05 assembly screen with VoiceOver and TalkBack), PR-08 gate evidence (custom templates without networking modules, iOS symbol scan, Tier A and B frame times with fur shells, native encoder timing on a phone).
2. When Godot 4.8-stable ships: update `tools/versions.env`, `docs/STACK.md`, `tools/dependencies.json`, `THIRD_PARTY_NOTICES.md`.

## Open items for the Sponsor

- None blocking. Optional: try the CI builds on your phones (docs/BUILDS.md).

## Known limitations

- Kato (PR-05) is still a proposal awaiting Sponsor approval; he lives in `assets/pipeline/kato/build_kato.py` and its outputs only. Gaps to the plush benchmark: short shell fur (not groomed long fur), real-time light with baked AO only (no baked GI until PR-22), procedural sculpt without fabric wrinkles, no facial expressions yet (PR-27), clapper snap not animated (PR-29). Frame rate with fur, haptics and spatial audio on phones: NOT TESTED (PR-08).

- PR-06 gaps: the native MP4 encoders are built in CI and checked to be inside the APK and IPA, but have not run on a phone, so a device-made MP4 is NOT TESTED (needs OA's sideloaded builds). Android encoder assumes packed NV12 input (fine for 720x1280; other sizes need a stride check in PR-35). Software-GL render takes about 95 s in CI; phone render speed is NOT TESTED (PR-08). Export audio is mixed offline from bundled sounds, so audio imports are uncompressed PCM.
- iOS backup exclusion: built into the iOS extension (`NSURLIsExcludedFromBackupKey`) but not run on a device. Android relies on `allowBackup=false` plus app-private storage, checked in CI.
- The fault-injection test runs 100 cycles; the 1,000-cycle suite and the device run are PR-15.
- Official Godot export templates still contain the engine's networking modules. Android cannot use them (no `INTERNET` permission, enforced by the OS). Custom templates without networking modules, and an iOS network-symbol check, are planned for PR-08.
- The app icon is a placeholder; the official supplied logo SVG has not been provided in the repo yet (PR-42 final logo and icon). KUI components use theme styleboxes now; 3D thumbnails, shaders and sounds come in PR-05, PR-09 and PR-30.
- Fonts are bundled but not yet applied to every Label; PR-10 (component library) applies display and body faces consistently.
