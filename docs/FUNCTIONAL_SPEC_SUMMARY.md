# Functional specification summary (KAT-002 V2.0)

Build-time cheat sheet. The controlled source is KAT-002 V2.0 in the KaToonT V2 Drive folder (draft for Sponsor approval, 7 December 2026). If this file and KAT-001 V2.0 disagree, the mandate wins. Every test is NOT TESTED until evidence is recorded; never claim a pass that did not run.

## Hard counts (verify with manifest audits, not UI)
- 20 distinct 2D shape presets (F02), in categories, all modes.
- 100 distinct bundled 3D scene objects (F04): household objects and furniture, household appliances, children's toys, others TBD. Variants, shapes, character parts and environments do not count.
- 2 environments and 5 story categories (F05). 5 transitions (F10). 1 to 5 scenes per movie (F09), enforced in domain, persistence and import, never silently truncated.
- 3 modes (M01 to M03) change interface complexity only; same quality, assets and stored values. Hidden properties survive mode switches (AC-M02, AC-R04).

## Requirement to PR map (KAT-005 V0.4)
| Req | PR | Key acceptance criteria |
|---|---|---|
| M01-M03, R04, R10 | PR-11 | AC-M01 to M04 |
| F01, F03, F08 | PR-12, PR-14 | AC-F01.1-5, AC-F03.1-4, AC-F08.1-5 |
| F02 | PR-13 | AC-F02.1-4 |
| F12 | PR-15 | AC-F12.1-7 (1,000 fault cycles, zero loss) |
| F14 | PR-16 | AC-F14.1-6 |
| F04 | PR-18 to 21 | AC-F04.1-5 |
| F05, F06 | PR-22, 23 | AC-F05.1-4, AC-F06.1-5 |
| F15 | PR-24 | AC-F15.1-5 |
| F07 | PR-26 to 28 | AC-F07.1-6 |
| F13 sound | PR-30, 31 | AC-F13.3 |
| F09, F10 | PR-33, 34 | AC-F09.1-5, AC-F10.1-5 |
| F11 | PR-35, 36 | AC-F11.1-7 |
| F16 | PR-37 | AC-F16.1-5, AC-F11.6 |
| N01-N06 | PR-39 to 41 | AC-N01.1 to AC-N06.4 |

## Numbers to build to
- Touch feedback within 100 ms. Cold start 3 s (Tier A) / 5 s (Tier B). Editing 60 FPS (A) / 30 FPS or more (B).
- Export: MP4 H.264 and AAC, 720p default, 1080p on Tier A; 30 s 720p movie in 60 s or less on Tier A; audio within 40 ms of video. Editable package: versioned `.ktoon`.
- Installed size 400 MB or less. No more than three flashes per second (transition limiter).
- Zero app-initiated network requests, ever; no permissions beyond what core flows need.

## Rules that are easy to miss
- Interface mute must never strip intentionally authored movie audio from an export (AC-F13.3).
- Rejected operations leave state byte-identical (AC-R02). Validate at every entry point, not only the UI (KAT-R04).
- Exports stay in app-private storage; copying to Photos or Files is user-initiated behind the parent gate, which must have an accessible path (F16).
- Templates open as copies and never change the bundled original; they add nothing to the 100-object count (F15).
- Every operation has empty, loading, success, failure and cancel paths (KAT-R05); rotation, backgrounding and low memory never lose committed work (KAT-R09).
- Public repository: no secrets, signing keys, account details or unlicensed assets in commits.

## Evidence under the zero-cost rule
Builds come from free GitHub runners; iOS via AltStore, Android via APK sideload; physical-device tests use only devices OA already owns. A test needing a device class OA lacks stays NOT TESTED until OA waives it in writing. Store-vitals metrics wait for store accounts.
