"""Copy built brand outputs from a work folder into assets/brand and app/.

Usage: python install_outputs.py --work <dir> --brand assets/brand --app app
The layout here is the one recorded in docs/BRAND_ASSETS.md.
"""

from __future__ import annotations

import argparse
import os
import shutil

LAYOUT = {
    # work-relative source -> brand-relative destination
    "3d/KaToonT_Logo_3D.blend": "source/KaToonT_Logo_3D.blend",
    "3d/KaToonT_Logo.glb": "runtime/KaToonT_Logo.glb",
    "3d/KaToonT_Mark.glb": "runtime/KaToonT_Mark.glb",
    "3d/KaToonT_Launch.glb": "launch/KaToonT_Launch.glb",
    "png/master/KaToonT_Logo_3D_4096.png": "master/KaToonT_Logo_3D_4096.png",
    "png/master/KaToonT_Logo_3D_Transparent_4096.png": "master/KaToonT_Logo_3D_Transparent_4096.png",
    "png/master/KaToonT_Logo_3D_Transparent_2048.png": "master/KaToonT_Logo_3D_Transparent_2048.png",
    "vector/KaToonT_Logo.svg": "vector/KaToonT_Logo.svg",
    "vector/KaToonT_Logo.png": "vector/KaToonT_Logo_2048.png",
    "vector/KaToonT_Mark.svg": "vector/KaToonT_Mark.svg",
    "vector/KaToonT_Mark.png": "vector/KaToonT_Mark_2048.png",
    "launch/KaToonT_Launch_Sting.wav": "launch/KaToonT_Launch_Sting.wav",
    "launch/KaToonT_Launch_Sting.ogg": "launch/KaToonT_Launch_Sting.ogg",
    "launch/KaToonT_Launch_Preview.mp4": "launch/KaToonT_Launch_Preview.mp4",
    "png/launch/KaToonT_Splash_Mark_1024.png": "launch/KaToonT_Splash_Mark_1024.png",
}
for name in ("Logo", "Mark"):
    for tone in ("White", "Ink"):
        LAYOUT[f"vector/KaToonT_{name}_Mono_{tone}.svg"] = f"mono/KaToonT_{name}_Mono_{tone}.svg"
        LAYOUT[f"vector/KaToonT_{name}_Mono_{tone}.png"] = f"mono/KaToonT_{name}_Mono_{tone}_2048.png"

APP = [
    # (work-relative source, app-relative destination); one source may feed several files
    ("3d/KaToonT_Launch.glb", "assets/brand/launch/KaToonT_Launch.glb"),
    ("launch/KaToonT_Launch_Sting.ogg", "assets/brand/launch/KaToonT_Launch_Sting.ogg"),
    ("png/app/icon/ios_1024.png", "icon.png"),
]
for f in (
    "ios_1024.png",
    "ios_1024_dark.png",
    "ios_1024_tinted.png",
    "android_main_192.png",
    "android_foreground_432.png",
    "android_background_432.png",
    "android_monochrome_432.png",
):
    APP.append((f"png/app/icon/{f}", f"assets/brand/icon/{f}"))


def copy(src, dst):
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.copyfile(src, dst)
    print(dst)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--work", required=True)
    ap.add_argument("--brand", required=True)
    ap.add_argument("--app", required=True)
    a = ap.parse_args()
    for s, d in LAYOUT.items():
        copy(os.path.join(a.work, s), os.path.join(a.brand, d))
    # icon sets keep their folder structure
    for sub in ("icons",):
        src = os.path.join(a.work, "png", sub)
        dst = os.path.join(a.brand, sub)
        if os.path.isdir(dst):
            shutil.rmtree(dst)
        shutil.copytree(src, dst)
        print(dst + "/")
    for s, d in APP:
        copy(os.path.join(a.work, s), os.path.join(a.app, d))


if __name__ == "__main__":
    main()
