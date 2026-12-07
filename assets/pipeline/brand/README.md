# Brand pipeline

Rebuilds the whole KaToonT brand asset package from code, with free and open-source tools only (zero-cost rule, KAT-003 s27). The manifest of what it produces is [docs/BRAND_ASSETS.md](../../../docs/BRAND_ASSETS.md).

```
assets/pipeline/brand/build_all.sh           # full quality (about 20 minutes on 4 CPU cores)
assets/pipeline/brand/build_all.sh --quick   # low-resolution draft for checking a change
```

| Script | Makes |
| --- | --- |
| `build_logo_3d.py` | The genuine 3D master in Blender 5.2 LTS (`bpy` module): editable `.blend`, runtime GLBs (static logo, mark, animated launch), 4096 and 2048 Cycles renders |
| `build_vector.py` | Full-colour vector master and monochrome SVGs, drawn from the same geometry; glyphs converted to outlines |
| `compose_brand_png.py` | 4096 master PNGs, 2048 app icon master, iOS and Android icon sets, the app's icon copies |
| `build_launch_sting.py` | The launch sting, synthesised from code (no samples, so KaToonT owns it outright) |
| `render_launch_preview.py` | A preview MP4 of the launch animation with the sting |
| `install_outputs.py` | Copies the outputs into `assets/brand/` and `app/` |

Pinned Python packages are in `requirements.txt` (Python 3.13). `ffmpeg` is needed for OGG and MP4 encoding. Fonts come from `app/assets/fonts` (Fredoka and Atkinson Hyperlegible Next, SIL OFL 1.1); the pipeline makes static Bold instances at build time and packs them into the `.blend`.

Change the logo by editing the shared geometry constants (same names in `build_logo_3d.py` and `build_vector.py`), then rebuild and commit the outputs in one pull request.
