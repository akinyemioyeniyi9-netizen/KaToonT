## Summary

<!-- One or two sentences: what this PR delivers and why. -->

**KAT-005 item:** PR-NN <title>
**Requirements:** <!-- e.g. KAT-F12, KAT-N01, G06, KAT-D27 -->
**Depends on:** <!-- PR numbers, or "none" -->

## Acceptance criteria

<!-- Copy the criteria for this item and tick each one with its evidence. -->

- [ ] ...

## Test evidence (KAT-002 section 8)

Record every test, including ones that failed or could not run. Never omit a test to present green CI. Synthetic fixtures only.

| Test ID | Requirement | Scenario / fixture version | Platform, device and OS | Expected result / threshold | Observed result | Result | Evidence |
| --- | --- | --- | --- | --- | --- | --- | --- |
| | | | | | | PASS / FAIL / NOT TESTED | CI run, log, screenshot or media link |

**Build commit SHA:** <!-- filled by CI artefacts or by hand -->
**Preconditions:** <!-- device state, settings, fixtures -->

## Development gate (KAT-005)

- [ ] Scoped journeys and affected regression tests pass
- [ ] Code review done
- [ ] Asset and policy manifests validated (or not applicable)
- [ ] Builds pass (Linux tests, Android, iOS where applicable)
- [ ] Limitations recorded below

## Privacy and safety checks

- [ ] No secrets, signing keys, keystores, certificates, tokens, Apple ID or account details, or personal data committed
- [ ] No new network access, permission, analytics, ads or third-party runtime SDK
- [ ] New dependencies are pinned, free, and MIT, Apache 2.0, BSD or OFL licensed (shipped code), recorded in docs/STACK.md and THIRD_PARTY_NOTICES.md
- [ ] No paid service or dependency (zero-cost rule, KAT-003 section 27)

## Limitations and known gaps

<!-- What is not done, not tested, or deferred, and why. -->

## Needs the Sponsor (OA)

<!-- Short checklist of anything only OA can do, or "Nothing". -->

- [ ] Nothing
