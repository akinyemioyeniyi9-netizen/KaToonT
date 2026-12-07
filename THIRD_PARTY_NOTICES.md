# Third-party notices

KaToonT ships only components under MIT, Apache 2.0, BSD or SIL OFL 1.1 licences (KAT-003 section 19). This file lists every third-party component in the repository or in the shipped app, with its licence. CI generates an SPDX inventory from PR-02 onward; this file is the human-readable record.

## Shipped in the app

| Component | Version | Licence | Source |
| --- | --- | --- | --- |
| Godot Engine | 4.8-rc2 (pinned in `tools/versions.env`) | MIT | https://godotengine.org/license/ |
| Fredoka (variable) | google/fonts commit 4662aa0 | SIL OFL 1.1 (licence text: `app/assets/fonts/OFL-Fredoka.txt`) | https://github.com/google/fonts/tree/main/ofl/fredoka |
| Atkinson Hyperlegible Next (variable) | googlefonts commit 7925f50 | SIL OFL 1.1 (licence text: `app/assets/fonts/OFL-AtkinsonHyperlegibleNext.txt`) | https://github.com/googlefonts/atkinson-hyperlegible-next |

Godot Engine's licence text and the licences of its bundled third-party libraries must appear in the app's licences page (PR-37). The full list is printed by `Engine.get_copyright_info()` and `Engine.get_license_info()` at runtime.

## Used only in development and CI (not shipped)

| Component | Version | Licence | Use |
| --- | --- | --- | --- |
| Godot Engine export templates | 4.8-rc2 | MIT | Building the app |
| GdUnit4 | 6.2.3 | MIT | Headless tests |
| Gitleaks | 8.30.1 | MIT | Secret scan in CI |

Components added later (fastlane and others) are added to these tables in the pull request that introduces them.
