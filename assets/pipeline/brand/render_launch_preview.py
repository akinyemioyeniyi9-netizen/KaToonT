"""Render a preview video of the KaToonT launch identity from the 3D master.

Opens KaToonT_Logo_3D.blend, renders the launch animation (frames 0 to 72,
then a short hold) with Cycles, and muxes the synthesised sting into an
H.264 MP4 with ffmpeg. The app itself plays the GLB in real time; this video
is for review, store previews and marketing.

Usage: python render_launch_preview.py --blend <file.blend> --sting <file.wav> --out <file.mp4>
       [--res 720] [--samples 24] [--hold 36]
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import tempfile

import bpy


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("--blend", required=True)
    ap.add_argument("--sting", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--res", type=int, default=720)
    ap.add_argument("--samples", type=int, default=24)
    ap.add_argument("--hold", type=int, default=36)  # covers the 3.6 s sting
    a = ap.parse_args(argv)

    bpy.ops.wm.open_mainfile(filepath=a.blend)
    sc = bpy.context.scene
    cam = bpy.data.objects["KT_Cam_Logo"]
    sc.camera = cam
    # gentle push-in, matching the in-app camera move
    y_end = cam.location.y
    cam.location.y = y_end * 1.17
    cam.keyframe_insert("location", index=1, frame=0)
    cam.location.y = y_end
    cam.keyframe_insert("location", index=1, frame=sc.frame_end)

    sc.render.resolution_x = sc.render.resolution_y = a.res
    sc.cycles.samples = a.samples
    sc.render.film_transparent = False
    sc.render.image_settings.color_mode = "RGB"
    sc.render.image_settings.color_depth = "8"
    # camera rays see the brand ground (#0A0423) in the preview
    world = sc.world.node_tree.nodes["Background"]
    world.inputs["Strength"].default_value = 1.0
    world.inputs["Color"].default_value = (0.0030, 0.0012, 0.0168, 1.0)

    frames = tempfile.mkdtemp(prefix="kt_launch_")
    last = sc.frame_end
    for f in range(sc.frame_start, last + 1):
        sc.frame_set(f)
        sc.render.filepath = os.path.join(frames, f"f{f:04d}.png")
        bpy.ops.render.render(write_still=True)
    for h in range(1, a.hold + 1):
        shutil.copy(os.path.join(frames, f"f{last:04d}.png"), os.path.join(frames, f"f{last + h:04d}.png"))

    subprocess.run(
        [
            "ffmpeg", "-y", "-loglevel", "error",
            "-framerate", str(sc.render.fps), "-i", os.path.join(frames, "f%04d.png"),
            "-i", a.sting,
            "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "18", "-preset", "slow",
            "-c:a", "aac", "-b:a", "160k",
            "-movflags", "+faststart",
            a.out,
        ],
        check=True,
    )
    print(a.out)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    main(argv)
