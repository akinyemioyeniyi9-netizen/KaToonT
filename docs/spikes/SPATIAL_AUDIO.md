# Spike: spatial audio on the stage (PR-05, gate G08)

Question: can Godot 4.8 give KaToonT the KAT-004 spatial audio (sounds attached to characters pan with position and get quieter with distance, within limits; interface sounds centred and dry) on iOS and Android, offline, at no cost?

## What was built

- Buses: `Interface` (centred, dry, 60% by default) and `Stage` (3D), both into `Master`, which carries a hard limiter at -1 dBFS (`app/src/brand/sfx.gd`).
- Kato has a 3D voice (`AudioStreamPlayer3D`, `Sfx.make_stage_voice`): inverse-distance attenuation with a 5 m unit size, no cut-off distance (never inaudible), no distance muffling, no Doppler, full panning. `ui.land` and `kato.giggle` play from Kato; `ui.pickup`, `ui.nope`, `ui.snap` and `ui.undo` are interface sounds.
- The stage camera is the listener.

## Findings

| Question | Result |
| --- | --- |
| Panning and distance attenuation | Yes, built into `AudioStreamPlayer3D` on every platform. Verified by configuration tests; heard on device: NOT TESTED. |
| Limits so nothing becomes inaudible or jumps | Yes: no max distance, max_db 0, smoothing is the engine's. |
| Binaural (HRTF) with headphones | Not in Godot 4.8 core. Options at zero cost: the Steam Audio GDExtension (Apache-2.0) or a small HRTF convolution of our own. Decision deferred to PR-30; not needed for the M1 gate. |
| Same mix in exported MP4s (KAT-D22) | The engine mixes in real time only. PR-06 must render audio offline: either capture the `Master` bus through `AudioEffectCapture` during the offscreen render, or mix our own stems with the same pan law. To be decided in the PR-06 export proof. |
| Mobile audio focus, silent switch | Must follow the iOS silent switch and Android audio focus (KAT-004); to be checked on device in PR-08. |

## Status

Spike complete for the editor: G08 audio part is feasible with the core engine. Device listening tests and the export path stay NOT TESTED until PR-06 and PR-08.
