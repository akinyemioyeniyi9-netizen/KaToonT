# Architecture

Source: KAT-003 V2.0 sections 2, 3, 10, 11, 13 and 17. This file is the working summary for engineers; KAT-003 is the controlling document.

## Principles

- **Private by construction.** The release build cannot reach the network: Android ships without the `INTERNET` permission, and custom export templates (planned, ADR-008) leave out the engine networking modules. CI fails the build if either changes.
- **One runtime, one frame.** The 3D stage and the interface render in the same Godot frame, so a tap can squash a button, burst particles, play a sound and fire a haptic within one frame budget.
- **Tokens are the only source of brand values.** Screen code names a token; it never contains a colour, duration, spring constant, sound file name or haptic timing.
- **Canonical data, derived views.** Projects are plain versioned JSON. Engine nodes are a projection of that data and are never saved.
- **Preview and export share one timeline.** Both evaluate the same rational clock.
- **Native only at the edges.** Swift and Kotlin are limited to haptics, encoders, storage flags, system settings and accessibility gaps.
- **Every effect has a quiet twin** for reduced motion, muted sound and no haptics.
- **Measure before optimising.** C++ only where a Tier B profile shows the need.

## Layers

| Layer | Contents | Rule | Folder |
| --- | --- | --- | --- |
| Experience | KUI components; home, mode picker, studios, My Creations, parent area | Renders view models, sends typed intents, never owns saved state | `app/src/ui`, `app/src/screens` |
| Brand runtime | Tokens, motion (springs), feedback recipes, effects, sound, haptics, theme, Kato behaviour | Reads system Reduce Motion, haptics and sound settings and applies quiet twins | `app/src/brand` |
| Application | Command bus, undo and redo, selection, autosave, export orchestrator, mode policy | Modes change which controls show, never the data or quality | `app/src/app` |
| Domain | Project, Character, Object, Scene, Movie, Animation, Timeline, validators, migrations | Pure typed code, no engine node calls, tested headless | `app/src/domain` |
| Engine adapters | Scene projection, picking and gizmos, materials, particles, offscreen renderer, audio players | Derived from domain snapshots | `app/src/engine` |
| Platform services | Storage, MediaEncoder, Haptics, SystemSettings, Accessibility bridge, Lifecycle, Thermal | Small typed interfaces; no generic network, shell or file bridge | `app/src/platform`, `native/` |

Data flow: touch or screen-reader action, then intent, command, domain validation, committed snapshot, view projection and autosave. Export takes a frozen snapshot so editing can never race a render.

## Repository layout

```
app/                Godot project (project.godot, src/, tests/)
  src/              GDScript by layer (folders are created as layers arrive)
  tests/            GdUnit4 tests, run headless in CI
native/ios/         Swift plugins (haptics, encoder, storage flags, accessibility)
native/android/     Kotlin plugins (same set)
design/             tokens.json (W3C DTCG 2025.10) and the token generator (PR-03)
assets/source/      Source art and sound, with provenance records
assets/pipeline/    Scripted Blender and import pipeline (PR-05, PR-18)
fixtures/           Synthetic conformance, media and project fixtures
tests/              Python checks (tokens, assets, licences, manifests)
tools/              Pinned versions and helper scripts
docs/               STACK.md, ARCHITECTURE.md, ADRs, VALIDATION.md (PR-08)
.github/            CI workflows, PR template, CODEOWNERS
```

## Storage (summary)

Each project is a folder of versioned JSON (`schemaVersion` on every entity) in app-private storage. Writes go to a temporary file, are flushed and validated, then renamed over the old file; the last good revision is kept. iOS uses Application Support with the exclude-from-backup flag; Android uses the no-backup files directory. There is no database. Details: ADR-004 and ADR-007.

## Export (summary)

Freeze snapshot, render each frame offscreen at t = frame index / frame rate, read back, encode with AVAssetWriter (iOS) or MediaCodec and MediaMuxer (Android), mix audio offline, mux, verify, publish. H.264 and AAC-LC 48 kHz; 720p30 everywhere, 1080p30 on Tier A. Details: ADR-003 and ADR-005.

## Build environments

Debug (profiling on), Internal (release settings, test fixtures) and Release (stripped). No server environment exists because there is no server. CI publishes an unsigned IPA (installed by the Sponsor with AltStore) and an APK (sideloaded) as build artefacts.
