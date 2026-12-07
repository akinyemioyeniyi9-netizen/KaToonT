# ADR-004: Canonical schema and transaction model

- **Status:** Proposed (stub created in PR-01; completed by the pull request named below)
- **Date:** 2026-12-07
- **Gate(s):** G06
- **Requirements:** F12, N04, R01, R02; AC-F12.1 to AC-F12.6
- **Decided by:** Engineering

## Context

Projects must survive crashes, interrupted writes and migrations, and never lose the last committed state. Engine nodes must not be the source of truth (KAT-003 s2, s11.1).

## Current direction

Versioned JSON with schemaVersion on every entity; write to a temporary file, flush, validate, then atomic rename; keep the last good revision; command bus with undo and redo; no database.

## Evidence needed before acceptance

Atomic write, recovery and migration tests, then the 1,000-cycle fault-injection suite (PR-04, PR-15).

## Decision

Not yet taken.

## Consequences

To be written with the decision.
