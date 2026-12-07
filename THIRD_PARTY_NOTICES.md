# Third-party notices

KaToonT ships only components under MIT, Apache 2.0, BSD or SIL OFL 1.1 licences (KAT-003 section 19). This file lists every third-party component in the repository or in the shipped app, with its licence. CI generates an SPDX inventory from PR-02 onward; this file is the human-readable record.

## Shipped in the app

| Component | Version | Licence | Source |
| --- | --- | --- | --- |
| Godot Engine | 4.8-rc2 (pinned in `tools/versions.env`) | MIT | https://godotengine.org/license/ |

Godot Engine's licence text and the licences of its bundled third-party libraries must appear in the app's licences page (PR-37). The full list is printed by `Engine.get_copyright_info()` and `Engine.get_license_info()` at runtime.

## Used only in development and CI (not shipped)

| Component | Version | Licence | Use |
| --- | --- | --- | --- |
| Godot Engine export templates | 4.8-rc2 | MIT | Building the app |

Components added later (GdUnit4, fonts, fastlane and others) are added to these tables in the pull request that introduces them.
