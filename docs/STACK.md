# Stack and pinned versions

Source: KAT-003 Core Technology Stack and Architecture V2.0 (approved 7 December 2026, including amendment A1, the zero-cost plan). This file records every tool and dependency with its exact version, licence, source and checksum. A version changes only in a pull request that updates this file and `tools/versions.env` together.

Status: Phase 0 feasibility. Nothing here is a technology lock; the Sponsor locks the stack at M1 after gates G01 to G10 (ADR-001, ADR-008).

## Pinned now

| Item | Version | Licence | Source | Checksum |
| --- | --- | --- | --- | --- |
| Godot editor, Linux x86_64 | 4.8-rc2 (commit 5ba7e0ac4) | MIT | [godot-builds 4.8-rc2](https://github.com/godotengine/godot-builds/releases/tag/4.8-rc2) | SHA-512 in `tools/versions.env` |
| Godot editor, macOS arm64 | 4.8-rc2 | MIT | same | SHA-512 in `tools/versions.env` |
| Godot export templates | 4.8-rc2 | MIT | same | SHA-512 in `tools/versions.env` |

### Why a release candidate

KAT-003 section 4.1 says to start the M1 feasibility build on Godot 4.8 and pin the first 4.8.x stable release with matching export templates and checksums. On 7 December 2026 the newest 4.8 build is RC 2 (4 December 2026); 4.8-stable is not yet published (checked against the godot-builds release downloads). Godot 4.7.2 is the current stable release and the known-good fallback, but it lacks the iOS and Android AccessKit support that gate G03 depends on. So the pin is 4.8-rc2 for now, and a small pull request moves it to 4.8-stable the day it ships. Release candidates are feature-complete, so the change should need no code edits.

## Planned (added by the pull request that introduces each)

| Item | Planned version | Licence | Introduced in |
| --- | --- | --- | --- |
| GdUnit4 (tests, not shipped) | pinned tag and commit | MIT | PR-02 |
| Android SDK, build-tools, platform | API 36 target, API 29 minimum | Android SDK licence (tool only) | PR-02 |
| Android NDK | r28 or later | Apache 2.0 (tool only) | PR-02 |
| JDK | Temurin 17 | GPL with Classpath Exception (tool only) | PR-02 |
| Xcode | 26.x on the free `macos-15` or newer runner | Apple (tool only) | PR-02 |
| Python | 3.12 | PSF (tool only) | PR-02 / PR-03 |
| Fredoka, Atkinson Hyperlegible Next | latest release | SIL OFL 1.1 | PR-03 |
| Blender | 5.2 LTS | GPL (tool only; outputs are ours) | PR-05 |
| fastlane | pinned | MIT | PR-25 |
| godot-cpp | matching 4.8 | MIT | only if a profile needs C++ |

## Platform targets

- iOS and iPadOS 17 or later, 64-bit, Metal.
- Android 10 or later (API 29), 64-bit, Vulkan; target API 36; 16 KB page-size compliant.
- Renderer: Godot Mobile renderer on both platforms.

## Zero-cost rule

Every item above is free. CI uses standard GitHub-hosted runners only, which are free and unlimited for public repositories (GitHub Docs, checked 7 December 2026). Larger runners are billed and are not used. Store accounts (Apple Developer Program, Google Play) are deferred by the Sponsor until publishing (KAT-003 section 27).

## Not used, by design

No backend, accounts, analytics, ads, crash-reporting SDK, remote configuration, cloud AI, FFmpeg in the app, Git LFS, or paid device farms.
