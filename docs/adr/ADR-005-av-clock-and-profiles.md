# ADR-005: Audio and video clock and export profiles

- **Status:** Proposed (stub created in PR-01; completed by the pull request named below)
- **Date:** 2026-12-07
- **Gate(s):** G04
- **Requirements:** F07, F11, N05; AC-F07.6, AC-F11.3
- **Decided by:** Engineering, with Sponsor sign-off on profiles

## Context

Preview and export must show the same frames; audio must be within 40 ms of video (KAT-001 V2.0, KAT-003 s11.2).

## Current direction

One rational clock (t = frame index / frame rate) shared by preview and export; H.264 with AAC-LC at 48 kHz stereo; 720p30 everywhere and 1080p30 on Tier A.

## Evidence needed before acceptance

Cross-platform conformance vectors and known-answer media tests (PR-06, PR-26).

## Decision

Not yet taken.

## Consequences

To be written with the decision.
