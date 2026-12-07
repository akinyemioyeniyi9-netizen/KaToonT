# ADR-003: Runtime render and native encoder transfer

- **Status:** Proposed (stub created in PR-01; completed by the pull request named below)
- **Date:** 2026-12-07
- **Gate(s):** G04
- **Requirements:** F11; AC-F11.1, AC-F11.3
- **Decided by:** Engineering

## Context

Exports render offscreen in a SubViewport and must reach AVAssetWriter (iOS) or MediaCodec (Android) with correct timing and colour. Godot Movie Maker is not usable inside an installed app (KAT-003 s11.2).

## Current direction

CPU readback first, for correctness; build a GPU transfer path only if M1 measurements miss the 60-second target for a 30-second 720p film on Tier A.

## Evidence needed before acceptance

Known-answer frame-marker exports and timing on devices (PR-06).

## Decision

Not yet taken.

## Consequences

To be written with the decision.
