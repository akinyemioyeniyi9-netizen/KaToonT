# ADR-001: Engine choice

- **Status:** Proposed (stub created in PR-01; completed by the pull request named below)
- **Date:** 2026-12-07
- **Gate(s):** G01 to G10; lock at M1
- **Requirements:** All; N03, N05
- **Decided by:** the Sponsor (stack lock at M1)

## Context

KaToonT needs one runtime for a real-time 3D stage, the whole interface, motion, effects, sound and haptics on iOS and Android, offline, under permissive licences and at zero cost. KAT-003 V2.0 section 4 compares Godot, Unity, Unreal, Flutter, React Native, native SwiftUI and Compose with Filament, Bevy and WebView with Three.js.

## Current direction

Godot 4.8 is the primary candidate (MIT, no telemetry, iOS and Android AccessKit from 4.8). Unity 6.3 LTS is the fallback in place of Filament. Pinned to 4.8-rc2 until 4.8-stable ships (docs/STACK.md).

## Evidence needed before acceptance

Gates G01 to G10 demonstrated on the Sponsor's own devices (PR-08). Completed by PR-08; the Sponsor then locks the stack.

## Decision

Not yet taken.

## Consequences

To be written with the decision.
