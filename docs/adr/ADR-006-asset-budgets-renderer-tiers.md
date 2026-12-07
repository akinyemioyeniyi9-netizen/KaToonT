# ADR-006: Asset, rig and texture budgets and renderer tiers

- **Status:** Proposed (stub created in PR-01; completed by the pull request named below)
- **Date:** 2026-12-07
- **Gate(s):** G02, G07, G08
- **Requirements:** F04, F13, N03; D25
- **Decided by:** Engineering

## Context

KAT-004 sets triangle, draw-call, bone, texture, light, particle and memory budgets; KAT-003 s5.1 and s14 add the plush-fur, baked-light and candy-gloss looks and runtime budgets for Tier A and Tier B devices. Source art storage must stay free (no Git LFS).

## Current direction

Adopt the KAT-004 budgets unchanged; Tier A at 60 FPS and Tier B at 30 FPS with adaptive quality; ASTC textures; CI budget checks from PR-18.

## Evidence needed before acceptance

Tier A and Tier B benchmarks on the Sponsor's devices (PR-05, PR-08).

## Decision

Not yet taken.

## Consequences

To be written with the decision.
