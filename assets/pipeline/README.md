# Asset pipeline

Every bundled 3D asset and proof sound is built from code, headless, with free tools. There are no hand-edited `.blend` files to drift out of sync, and anyone can rebuild the assets on a clean machine.

## Run it

```sh
assets/pipeline/build_assets.sh           # writes app/assets (add --hero for docs/media/kato_hero.png)
assets/pipeline/build_assets.sh --check   # what CI runs: fresh build, budget audit, compare with committed
```

Needs CPython 3.13. The script creates `.venv-blender/` and installs Blender 5.2.5 LTS as the `bpy` module from PyPI, with every wheel checked against the SHA-256 in `requirements-blender.txt`. After changing a script, run the first command and commit the outputs.

## What it builds

| Script | Output |
| --- | --- |
| `kato/build_kato.py` | `app/assets/characters/kato/kato.glb` (rigged Kato with idle, react, land and wave clips and a baked AO map), `characters/parts/hat_*.glb`, 256 px 3D thumbnails in `characters/thumbs/`, and `characters/manifest.json` (the part catalogue the app reads) |
| `kato/wearables.py` | The wearable parts, imported by `build_kato.py`: ears, eyewear, neck, feet and tail parts in `characters/parts/`, each skinned to a copy of Kato's rig |
| `audio/make_sounds.py` | `app/assets/audio/*.wav`: ui.tap, ui.pickup, ui.land, ui.snap, ui.nope, ui.undo and kato.giggle, in D major, about -24 LUFS, true peak at or below -1 dBTP |
| `glb_audit.py` | No output; fails if any asset breaks a budget |

## Budgets (KAT-004, ADR-006)

Checked twice: by `build_kato.py` when it exports (the build fails) and by `glb_audit.py` on the committed files (Python unit tests and CI).

| Budget | Limit | Kato today |
| --- | --- | --- |
| Kato without a hat | 8,500 triangles | 8,154 |
| Hat | 850 triangles | 596 to 840 |
| Ears (replace Kato's own, 592) | 600 | 308 to 580 |
| Eyewear | 310 | 236 to 308 |
| Neck | 360 | 264 to 344 |
| Feet (a pair) | 270 | 256 to 260 |
| Tail (replaces Kato's own, 168) | 240 | 195 to 230 |
| Kato in the heaviest outfit, one part in every slot (Tier A hero) | 10,000 triangles | 9,968 |
| Bones | 64 | 20 |
| Influences per vertex | 4 | 4 |
| Textures | 1,024 px | AO 1,024, eye 512 |

## How Kato is made

1. **Body:** a capsule-like bean, feet, arms and four-digit mitten hands are fused with a voxel remesh, rounded, then retopologised with QuadriFlow to about 2,000 even quads.
2. **Face and details:** eyes (polar-mapped iris texture with catchlights), lids, brows, cheeks and the smile are placed by ray casts onto the body, so they follow any change of shape. A felt belly patch with an 18-stitch running seam, ears with pink inner pads, a head tuft and a tail complete him.
3. **Rig:** 20 bones including a `hat_socket` (with a jaunty tilt) and eye and lid bones. The body is heat-weighted; face parts are rigid to their bones; the patch, cheeks and mouth copy the body's weights.
4. **Clips:** sampled every frame from motion functions. The landing squash uses the same spring.bounce maths as the app's `Spring`, so the clip and the interface feel the same.
5. **Materials:** glTF PBR with sheen and clearcoat. The app swaps them for its own plush shader (wrapped light, sheen, fuzz, mode-colour rim and 8 fur shells on Tier A, 4 on Tier B) and candy clearcoat for hats.
6. **Baked AO:** Cycles bakes ambient occlusion for the body at 1,024 px; it is exported as the glTF occlusion map.

## Wearable parts (Character Studio)

Every slot except the hat is **skinned**: the part's GLB holds a copy of `KatoRig` (same bone names and rest pose) and the mesh is skinned to it, so the app moves the meshes onto Kato's own skeleton and they follow every clip, squash and wave. Parts are fitted to Kato by ray casts and closest-point tests, and faces buried inside him are culled. The manifest says how each slot works:

- `attach`: `socket` (hats: rigid on `hat_socket`) or `skinned`.
- `replaces` and `default`: Kato's own ears and tail are the built-in parts `ears_kato` and `tail_kato`; any other part in the slot hides those nodes.
- Material names are the contract with `KatoView`: `kato_plush_soft`, `kato_inner_ear` and `kato_felt` look and behave exactly as on Kato (plush follows the body colour); `wear_candy` and `wear_knit` take the part's colour; `wear_accent`, `wear_paper`, `wear_lens` and `hat_gold` keep the colour in the file. A part's `recolour` is `body` when choosing a colour should recolour Kato instead.
- `budgets.slot_triangles` keeps every outfit within 10,000: `glb_audit.py` adds the heaviest part of each slot, less the built-in triangles it hides.

`app/tools/wardrobe_sheet.gd` renders outfits in the app's own renderer (front, side, rear, mid-jump) to check them by eye.

## Replacing Kato

Kato is a proposal awaiting the Sponsor's approval. Everything about him lives in `kato/build_kato.py` and its outputs; the app reads only the manifest (file, sockets, slots, parts). A different character needs a new build script writing the same manifest shape.
