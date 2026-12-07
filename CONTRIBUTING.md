# Contributing to KaToonT

KaToonT is built to the approved project documents held by the Sponsor: KAT-001 Project Mandate V2.0, KAT-002 Functional Specification, KAT-003 Core Technology Stack and Architecture V2.0, KAT-004 Brand Identity and Design System V2.2, and KAT-005 Delivery Plan. Where this repository and those documents differ, the documents win until they are changed.

## Roles

- **Sponsor and Product Owner:** approves material changes, scope and releases.
- **Engineering (Claude):** owns all engineering, UI and UX, design system, art and sound; opens and, with the Sponsor's standing permission, merges pull requests once checks pass and the KAT-005 acceptance criteria are met.

A merge never authorises a release.

## Workflow

1. One KAT-005 item per pull request: one coherent vertical slice across UI, engine, storage and tests, not micro-PRs.
2. Work on a branch (`claude/kat-pr-NN` for planned items). Nothing goes straight to `main`, and `main` is never force-pushed.
3. Fill in every section of the pull request template, including test evidence and limitations.
4. Squash-merge when all checks pass. Never skip, disable or quarantine a test to get green.

## Rules that never bend

- **Zero cost.** Free and open-source tools only, standard GitHub-hosted runners only (KAT-003 section 27).
- **Public repository.** No secrets or personal data, ever. See SECURITY.md.
- **Private by construction.** No network access, permissions, analytics, ads or third-party runtime SDKs.
- **Licences.** Shipped code must be MIT, Apache 2.0, BSD or OFL. Every dependency is pinned with a checksum and recorded in `docs/STACK.md` and `THIRD_PARTY_NOTICES.md`.
- **Tokens only.** Screen code never contains a colour, duration, spring constant, sound file name or haptic timing; it names a design token (from PR-03).

## Code style

- Typed GDScript everywhere (`var x: int`, typed function signatures). Tabs for GDScript and Godot files; see `.editorconfig`.
- Domain code (`app/src/domain`) has no engine node calls and is tested headless.
- Native code only at the edges, in `native/ios` (Swift) and `native/android` (Kotlin).
- British English in user-facing text, documents and comments.
- Material decisions get an ADR in `docs/adr/` using `ADR-000-template.md`.

## Local setup

```sh
tools/fetch_godot.sh linux           # or: macos. Verifies the pinned SHA-512
GODOT=$(tools/fetch_godot.sh linux)
"$GODOT" --headless --path app --import
"$GODOT" --path app                  # run the app on desktop
```
