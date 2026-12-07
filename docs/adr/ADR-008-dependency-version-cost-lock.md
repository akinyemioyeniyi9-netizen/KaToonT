# ADR-008: Dependency, version and cost lock, and device matrix

- **Status:** Proposed (stub created in PR-01; completed by the pull request named below)
- **Date:** 2026-12-07
- **Gate(s):** G01, G07, G09
- **Requirements:** N04, N06
- **Decided by:** the Sponsor (at M1)

## Context

Every tool and dependency must be pinned with a checksum, permissively licensed if shipped, and free (KAT-003 s19, s27). Test devices are the Sponsor's own phones; no devices are bought.

## Current direction

Pins and checksums in tools/versions.env and docs/STACK.md; SPDX inventory in CI from PR-02; custom export templates without networking modules; device matrix = the Sponsor's iPhone or iPad (AltStore) and Android phone, plus emulators and Firebase Test Lab free runs until 30 September 2027; untested tiers recorded as NOT TESTED.

## Evidence needed before acceptance

Licence review and reproducible builds from one commit (PR-02, PR-08).

## Decision

Not yet taken.

## Consequences

To be written with the decision.
