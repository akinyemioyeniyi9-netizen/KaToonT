"""Compose the KaToonT raster deliverables from the Blender renders.

Inputs (from build_logo_3d.py and build_vector.py):
  --renders  dir with render_logo_rgba.png (4096) and render_mark_rgba.png (2048)
  --vector   dir with KaToonT_Mark_Mono_White.svg
Outputs (in --out, mirroring assets/brand/):
  master/KaToonT_Logo_3D_4096.png               primary 3D logo on brand ground
  master/KaToonT_Logo_3D_Transparent_4096.png   same render, transparent
  master/KaToonT_Logo_3D_Transparent_2048.png   lighter copy for marketing use
  icons/KaToonT_AppIcon_Master_2048.png         square app icon master (opaque)
  icons/ios/AppIcon.appiconset/*                Xcode icon set (light, dark, tinted + legacy sizes)
  icons/android/*                               adaptive layers, legacy and Play Store icons
  app/*                                         the copies the Godot project uses
Free tools only: Pillow, cairosvg.
"""

from __future__ import annotations

import argparse
import json
import os
import tempfile

import cairosvg
from PIL import Image, ImageDraw, ImageFilter

GROUND = (10, 4, 35)  # #0A0423
GLOW = (106, 18, 232)  # #6A12E8


def ground(size, glow=0.42, centre=(0.5, 0.46)):
    """Brand ground: deep ink with a soft violet bloom behind the mark."""
    base = Image.new("RGB", (size, size), GROUND)
    g = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(g)
    r = int(size * 0.42)
    cx, cy = int(size * centre[0]), int(size * centre[1])
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=int(255 * glow))
    g = g.filter(ImageFilter.GaussianBlur(size * 0.16))
    col = Image.new("RGB", (size, size), GLOW)
    return Image.composite(col, base, g)


def load(path):
    return Image.open(path).convert("RGBA")


def fit(im, box, scale):
    """Scale an RGBA image (cropped to content) so its larger side is `scale` x box."""
    bbox = im.getbbox()
    im = im.crop(bbox)
    k = box * scale / max(im.size)
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)


def paste_centre(canvas, im, dy=0.0):
    x = (canvas.width - im.width) // 2
    y = (canvas.height - im.height) // 2 + int(dy * canvas.height)
    if canvas.mode != "RGBA":
        c = canvas.convert("RGBA")
        c.alpha_composite(im, (x, y))
        return c.convert(canvas.mode)
    canvas.alpha_composite(im, (x, y))
    return canvas


def save(im, path, **kw):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path, optimize=True, **kw)
    return path


IOS_LEGACY = [20, 29, 40, 58, 60, 76, 80, 87, 120, 152, 167, 180]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--renders", required=True)
    ap.add_argument("--vector", required=True)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    o = a.out
    written = []

    logo = load(os.path.join(a.renders, "render_logo_rgba.png"))
    mark = load(os.path.join(a.renders, "render_mark_rgba.png"))

    # ---- logo masters
    canvas = ground(logo.width, glow=0.36, centre=(0.5, 0.36)).convert("RGBA")
    canvas.alpha_composite(logo)
    written.append(save(canvas.convert("RGB"), f"{o}/master/KaToonT_Logo_3D_4096.png"))
    written.append(save(logo, f"{o}/master/KaToonT_Logo_3D_Transparent_4096.png"))
    written.append(save(logo.resize((2048, 2048), Image.LANCZOS), f"{o}/master/KaToonT_Logo_3D_Transparent_2048.png"))

    # ---- app icon master (opaque, full bleed, no own rounding: stores mask it)
    icon = ground(2048, glow=0.55, centre=(0.48, 0.5)).convert("RGBA")
    icon = paste_centre(icon, fit(mark, 2048, 0.80), dy=0.01)
    icon = icon.convert("RGB")
    written.append(save(icon, f"{o}/icons/KaToonT_AppIcon_Master_2048.png"))

    # ---- iOS (Xcode 16+ single-size set with dark and tinted variants, plus legacy sizes)
    ios = f"{o}/icons/ios/AppIcon.appiconset"
    light = icon.resize((1024, 1024), Image.LANCZOS)
    dark_bg = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    dark = paste_centre(dark_bg, fit(mark, 1024, 0.80), dy=0.01)  # transparent: iOS supplies the dark ground
    mono = Image.open(_svg_png(os.path.join(a.vector, "KaToonT_Mark_Mono_White.svg"), 1024)).convert("RGBA")
    tint_alpha = fit(mono, 1024, 0.78).getchannel("A")
    tinted = Image.new("L", (1024, 1024), 0)
    tinted.paste(255, ((1024 - tint_alpha.width) // 2, (1024 - tint_alpha.height) // 2), tint_alpha)
    tinted = Image.merge("RGB", (tinted, tinted, tinted))  # grayscale on black, as Apple asks
    written.append(save(light, f"{ios}/AppIcon-1024.png"))
    written.append(save(dark, f"{ios}/AppIcon-1024-Dark.png"))
    written.append(save(tinted, f"{ios}/AppIcon-1024-Tinted.png"))
    images = [
        {"filename": "AppIcon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
        {
            "appearances": [{"appearance": "luminosity", "value": "dark"}],
            "filename": "AppIcon-1024-Dark.png",
            "idiom": "universal",
            "platform": "ios",
            "size": "1024x1024",
        },
        {
            "appearances": [{"appearance": "luminosity", "value": "tinted"}],
            "filename": "AppIcon-1024-Tinted.png",
            "idiom": "universal",
            "platform": "ios",
            "size": "1024x1024",
        },
    ]
    with open(f"{ios}/Contents.json", "w") as f:
        json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")
    written.append(f"{ios}/Contents.json")
    for s in IOS_LEGACY:  # for toolchains that still want explicit sizes
        written.append(save(icon.resize((s, s), Image.LANCZOS), f"{o}/icons/ios/legacy/AppIcon-{s}.png"))

    # ---- Android adaptive icon (108 dp canvas, 66 dp safe circle => content <= 61%)
    and_dir = f"{o}/icons/android"
    fg = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    fg = paste_centre(fg, fit(mark, 1024, 0.60))
    bg = ground(1024, glow=0.55, centre=(0.5, 0.5))
    mono_fg = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    mono_fg = paste_centre(mono_fg, fit(mono, 1024, 0.58))
    written.append(save(fg, f"{and_dir}/adaptive_foreground_1024.png"))
    written.append(save(bg, f"{and_dir}/adaptive_background_1024.png"))
    written.append(save(mono_fg, f"{and_dir}/adaptive_monochrome_1024.png"))
    # legacy square launcher icon and Play Store listing icon (512, opaque, no rounding)
    legacy = bg.convert("RGBA")
    legacy = paste_centre(legacy, fit(mark, 1024, 0.78)).convert("RGB")
    written.append(save(legacy.resize((512, 512), Image.LANCZOS), f"{and_dir}/play_store_512.png"))
    for dens, s in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
        circ = Image.new("L", (s * 4, s * 4), 0)
        ImageDraw.Draw(circ).ellipse((0, 0, s * 4 - 1, s * 4 - 1), fill=255)
        circ = circ.resize((s, s), Image.LANCZOS)
        r = legacy.resize((s, s), Image.LANCZOS).convert("RGBA")
        r.putalpha(circ)
        written.append(save(legacy.resize((s, s), Image.LANCZOS), f"{and_dir}/legacy/mipmap-{dens}/ic_launcher.png"))
        written.append(save(r, f"{and_dir}/legacy/mipmap-{dens}/ic_launcher_round.png"))

    # ---- copies used by the Godot project (app/assets/brand)
    app = f"{o}/app"
    written.append(save(light, f"{app}/icon/ios_1024.png"))
    written.append(save(dark, f"{app}/icon/ios_1024_dark.png"))
    written.append(save(tinted, f"{app}/icon/ios_1024_tinted.png"))
    written.append(save(fg.resize((432, 432), Image.LANCZOS), f"{app}/icon/android_foreground_432.png"))
    written.append(save(bg.resize((432, 432), Image.LANCZOS), f"{app}/icon/android_background_432.png"))
    written.append(save(mono_fg.resize((432, 432), Image.LANCZOS), f"{app}/icon/android_monochrome_432.png"))
    written.append(save(legacy.resize((192, 192), Image.LANCZOS), f"{app}/icon/android_main_192.png"))
    written.append(save(icon.resize((256, 256), Image.LANCZOS), f"{app}/icon/project_icon_256.png"))
    # static splash mark for platform splash screens (Android 12+ splash icon, store art)
    splash = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    splash = paste_centre(splash, fit(mark, 1024, 0.72))
    written.append(save(splash, f"{o}/launch/KaToonT_Splash_Mark_1024.png"))
    print("\n".join(written))


def _svg_png(svg, size):
    out = os.path.join(tempfile.mkdtemp(prefix="kt_svg_"), f"mono_{size}.png")
    cairosvg.svg2png(url=svg, write_to=out, output_width=size, output_height=size)
    return out


if __name__ == "__main__":
    main()
