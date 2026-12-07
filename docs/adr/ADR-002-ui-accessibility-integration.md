# ADR-002: UI and accessibility integration

- **Status:** Proposed (stub created in PR-01; completed by the pull request named below)
- **Date:** 2026-12-07
- **Gate(s):** G03
- **Requirements:** F08, N02; E2E-05
- **Decided by:** Engineering, with Sponsor review at M1

## Context

Every core journey must work with VoiceOver and TalkBack, text scaling to 200%, Reduce Motion and mute. Godot 4.8 passes accessibility names, roles and actions to the OS through AccessKit, but mobile depth is narrower than desktop and iOS editable text fields are not yet supported (KAT-003 s4.1, s15).

## Current direction

Use Godot AccessKit semantics on KUI components; mirror the 3D stage with an accessible scene list and steppers; use a native bridge only where AccessKit falls short (for example the project-name text field).

## Evidence needed before acceptance

Physical-device VoiceOver and TalkBack runs through character creation (PR-07).

## Decision

Not yet taken.

## Consequences

To be written with the decision.
