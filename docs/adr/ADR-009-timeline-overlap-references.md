# ADR-009: Timeline transition overlap and project reference semantics

- **Status:** Proposed (stub created in PR-01; completed by the pull request named below)
- **Date:** 2026-12-07
- **Gate(s):** G04, G06
- **Requirements:** F09, F10, R02, R03; D24
- **Decided by:** Engineering

## Context

Movies hold one to five scenes joined by five transitions. Overlaps must never create negative intervals or ambiguous triple overlaps, and reused scenes must not change silently across projects (KAT-003 V1.0 s5, s7).

## Current direction

Transitions overlap adjacent scenes only, bounded by the shorter neighbour, with no triple overlap; snapshot-on-insert for scenes added to a movie, with an explicit update action; three-flash-per-second limiter.

## Evidence needed before acceptance

Timeline conformance vectors (PR-26) and movie board tests (PR-33, PR-34).

## Decision

Not yet taken.

## Consequences

To be written with the decision.
