# KaToonT

KaToonT is an offline 3D cartoon studio for iPhone, iPad and Android, for children aged 6 to 16. Children build characters, objects and scenes, animate them, add sound and join up to five scenes into a short film that they export on the device. Three modes, Creator (6 to 8), Explorer (9 to 12) and Director (13 to 16), share one engine and one library.

It is private by construction: no accounts, no backend, no analytics, no ads and no network access at runtime.

## Status

Phase 0, the technology gate (KAT-005 PR-01 to PR-08). The app is a placeholder boot screen; nothing here is ready to install yet. The stack is locked by the Sponsor at milestone M1 after gates G01 to G10.

## Stack

Godot 4.8 (typed GDScript), with small Swift and Kotlin plugins for haptics, video export, storage and accessibility. See [docs/STACK.md](docs/STACK.md) for every pinned version and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the layers. Decisions are recorded in [docs/adr](docs/adr).

## Getting started

```sh
GODOT=$(tools/fetch_godot.sh linux)   # or macos; verifies the pinned SHA-512
"$GODOT" --headless --path app --import
"$GODOT" --path app
```

## Repository layout

| Folder | What it holds |
| --- | --- |
| `app/` | Godot project: source in `src/`, GdUnit4 tests in `tests/` |
| `native/ios`, `native/android` | Swift and Kotlin plugins |
| `design/` | Design tokens and generator |
| `assets/` | Source art and sound, and the asset pipeline |
| `fixtures/` | Synthetic test data |
| `tests/` | Python repository checks |
| `tools/` | Pinned versions and helper scripts |
| `docs/` | Stack, architecture, ADRs and validation records |

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md) first. This repository is public: never commit secrets, signing keys or personal data.

## Licence

Proprietary, all rights reserved. See [LICENSE](LICENSE). Third-party components are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
