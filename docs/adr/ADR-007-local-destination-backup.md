# ADR-007: Local destinations and backup policy

- **Status:** Proposed (stub created in PR-01; completed by the pull request named below)
- **Date:** 2026-12-07
- **Gate(s):** G05
- **Requirements:** N01, F11; AC-N01.3, AC-F11.6
- **Decided by:** Engineering, with Sponsor review

## Context

Projects must stay on the device and out of cloud backups; exported films may leave the app library only behind the parent gate (KAT-003 s11.1, s11.2, s13).

## Current direction

iOS Application Support with exclude-from-backup checked after every write; Android no-backup files directory with backup and data-extraction rules; Photos (add-only) or Files only behind the parent gate; no share sheet for children.

## Evidence needed before acceptance

Backup-exclusion plugins and their tests (PR-04); device proof (PR-41).

## Decision

Not yet taken.

## Consequences

To be written with the decision.
