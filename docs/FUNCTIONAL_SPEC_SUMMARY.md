# Functional specification summary (KAT-002 V2.1)

Build-time cheat sheet. The controlled source is KAT-002 V2.1 in the KaToonT V2 Drive folder (approved 7 December 2026; V2.1 approves F14 to F16 as launch requirements). If this file and KAT-001 V2.1 disagree, the mandate wins. Every test is NOT TESTED until evidence is recorded; never claim a pass that did not run.

## Launch scope
F14 guided first run (PR-16), F15 starter templates (PR-24) and F16 parent area (PR-37) are approved launch requirements (OA, 7 December 2026), not proposals.

## Guiding principle
A simplified, accessible version of a professional 3D animation production environment; no modelling or animation skills needed. Studios: Character F01, Object F03, Animation F07, Scene F06, Movie F09, Sound F13, My Creations F12.

## Approved catalogue (change note, 7 December 2026)
- Colours (F02): 48 presets in six groups: Basic, Vibrant, Pastel, Skin tones (diverse), Nature, Neutral. The 20 shapes (names adopted 7 December 2026, IDs stable as shape.<lowercase-name>) support fill, outline, transparency, rotation, resize, layering, grouping.
- Shapes (F02), 20 in four categories. Basic: Circle, Oval, Square, Rectangle, Triangle. Polygons: Diamond, Pentagon, Hexagon, Octagon, Trapezoid. Curves: Semicircle, Crescent, Ring, Teardrop, Cloud. Symbols: Star, Heart, Arrow, Cross, Lightning bolt.
- Scene objects (F04), 100: Household furniture 12, Household appliances 12, Kitchen and food 10, Children's toys 15, School and learning 10, Nature 10, Animals 10, Transport 8, Sports and recreation 8, Decorative objects 5. Character parts, shapes and environments are separate.
- Environments (F05): My Home (indoor) and Adventure Park (outdoor), each with day, golden hour and night moods. Two for first release; more later as content packs. Story categories: Adventure, Family & Friends, Fantasy, Comedy, Learning.
- Transitions (F10): Fade, Slide, Zoom, Dissolve, Wipe; adjustable duration, previewable before applying.
- Animation (F07), on articulated 3D rigs: walk, run, jump, dance, sit; wave, clap, nod, point; smile, laugh, surprise, sadness; bounce, roll, spin, float; motion paths; scale, rotate, flip, fade; camera pan, zoom, follow; rain, snow, wind, sunshine; stars, sparkles, bubbles, confetti; keyframes, easing, timing, looping.
- Kato voice (F13, AC-F13.8): short offline voice prompts and cartoon sounds, on-screen captions, mute switch and volume cap, parent switch to turn off, no open-ended chat.

## Hard counts (verify with manifest audits, not UI)
- 20 distinct 2D shape presets (F02), in categories, all modes.
- 100 distinct bundled 3D scene objects (F04): split by category as in the approved catalogue below. Variants, shapes, character parts and environments do not count.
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
