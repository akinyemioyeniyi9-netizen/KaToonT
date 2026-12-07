# Stack and pinned versions

Source: KAT-003 Core Technology Stack and Architecture V2.0 (approved 7 December 2026, including amendment A1, the zero-cost plan). This file records every tool and dependency with its exact version, licence, source and checksum. A version changes only in a pull request that updates this file and `tools/versions.env` together.

Status: Phase 0 feasibility. Nothing here is a technology lock; the Sponsor locks the stack at M1 after gates G01 to G10 (ADR-001, ADR-008).

## Pinned now

| Item | Version | Licence | Source | Checksum |
| --- | --- | --- | --- | --- |
| Godot editor, Linux x86_64 | 4.8-rc2 (commit 5ba7e0ac4) | MIT | [godot-builds 4.8-rc2](https://github.com/godotengine/godot-builds/releases/tag/4.8-rc2) | SHA-512 in `tools/versions.env` |
| Godot editor, macOS arm64 | 4.8-rc2 | MIT | same | SHA-512 in `tools/versions.env` |
| Godot export templates | 4.8-rc2 | MIT | same | SHA-512 in `tools/versions.env` |
| GdUnit4 (tests, not shipped) | 6.2.3, commit f2e4f86 | MIT | [gdUnit4 v6.2.3](https://github.com/MikeSchulze/gdUnit4/releases/tag/v6.2.3); commit-verified by `tools/fetch_gdunit4.sh` |
| Gitleaks (CI only) | 8.30.1 | MIT | SHA-256 in `tools/versions.env` |
| Blender 5.2.5 LTS as the `bpy` Python module (asset pipeline only, not shipped) | 5.2.5 | GPL-3.0-or-later (tool only; outputs are ours) | [bpy 5.2.5 on PyPI](https://pypi.org/project/bpy/5.2.5/), the official Blender Foundation build; needs CPython 3.13 | SHA-256 of the wheel and every dependency in `assets/pipeline/requirements-blender.txt`, installed with `--require-hashes` |
| Fredoka (variable, shipped) | google/fonts 4662aa0 | SIL OFL 1.1 | `app/assets/fonts/` |
| Atkinson Hyperlegible Next (variable, shipped) | googlefonts 7925f50 | SIL OFL 1.1 | `app/assets/fonts/` |

### Why a release candidate

KAT-003 section 4.1 says to start the M1 feasibility build on Godot 4.8 and pin the first 4.8.x stable release with matching export templates and checksums. On 7 December 2026 the newest 4.8 build is RC 2 (4 December 2026); 4.8-stable is not yet published (checked against the godot-builds release downloads). Godot 4.7.2 is the current stable release and the known-good fallback, but it lacks the iOS and Android AccessKit support that gate G03 depends on. So the pin is 4.8-rc2 for now, and a small pull request moves it to 4.8-stable the day it ships. Release candidates are feature-complete, so the change should need no code edits.


## Planned (added by the pull request that introduces each)

| Item | Planned version | Licence | Introduced in |
| --- | --- | --- | --- |
| Android SDK, build-tools, platform | API 36 target, API 29 minimum | Android SDK licence (tool only) | PR-02 |
| Android NDK | r28 or later | Apache 2.0 (tool only) | PR-02 |
| JDK | Temurin 17 | GPL with Classpath Exception (tool only) | PR-02 |
| Xcode | 26.x on the free `macos-15` or newer runner | Apple (tool only) | PR-02 |
| Python | 3.12 | PSF (tool only) | PR-02 / PR-03 |
| fastlane | pinned | MIT | PR-25 |
| godot-cpp | matching 4.8 | MIT | only if a profile needs C++ |

### Why the Blender Python module

The pipeline runs Blender headless from scripts, never by hand, so the module build is enough: one hash-pinned `pip install` gives the same Blender on the CI runner and in the dev container, with no 400 MB archive download to verify separately. Blender 5.2 is the current LTS line (LTS releases get two years of fixes); 5.3 is newer but not LTS.

## Platform targets

- iOS and iPadOS 17 or later, 64-bit, Metal.
- Android 10 or later (API 29), 64-bit, Vulkan; target API 36; 16 KB page-size compliant.
- Renderer: Godot Mobile renderer on both platforms.

## Zero-cost rule

Every item above is free. CI uses standard GitHub-hosted runners only, which are free and unlimited for public repositories (GitHub Docs, checked 7 December 2026). Larger runners are billed and are not used. Store accounts (Apple Developer Program, Google Play) are deferred by the Sponsor until publishing (KAT-003 section 27).

## Not used, by design

No backend, accounts, analytics, ads, crash-reporting SDK, remote configuration, cloud AI, FFmpeg in the app, Git LFS, or paid device farms.
