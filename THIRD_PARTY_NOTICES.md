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
| Blender (bpy module) | 5.2.5 LTS | GPL-3.0-or-later (tool only; the outputs are KaToonT's) | Brand 3D master, renders and GLB export (`assets/pipeline/brand`) |
| fontTools | 4.69.1 | MIT | Font instancing and glyph outlines for the brand pipeline |
| Shapely | 2.2.0 | BSD-3-Clause | Monochrome logo geometry |
| CairoSVG | 2.9.1 | LGPL-3.0-or-later | SVG to PNG renders |
| Pillow | 13.0.0 | MIT-CMU | Icon and master PNG composition |
| NumPy | 2.5.5 | BSD-3-Clause | Launch sting synthesis |
| FFmpeg | system package | LGPL-2.1-or-later | OGG and MP4 encoding of launch assets |

Components added later (fastlane and others) are added to these tables in the pull request that introduces them.
