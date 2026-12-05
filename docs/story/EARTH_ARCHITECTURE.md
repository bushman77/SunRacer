# Earth architectural material and prop setup

Continental Gateway realism pass 1. Powered by Poly Haven (CC0):
- [Concrete Pavement](https://polyhaven.com/a/concrete_pavement) — `concrete`
- [Asphalt Floor](https://polyhaven.com/a/asphalt_floor) — `asphalt`
- [Corrugated Iron](https://polyhaven.com/a/corrugated_iron) — `corrugated_iron`, prepared for the later exterior pass
- [Utility Box 01](https://polyhaven.com/a/utility_box_01) — prepared, deliberately not placed in this pass
- [License](https://polyhaven.com/license)

Unlike the terrain pack, this pipeline never downloads anything. It reads the four archives the owner already holds locally and is read-only with respect to them; no other archive in the source directory is read, extracted, modified or deleted.

## Runbook

Run from the repository root with Python 3.10+ and Blender 4.1+ on PATH:

```sh
python3 scripts/inspect_earth_architecture_sources.py
python3 scripts/prepare_earth_architecture_assets.py
python3 scripts/setup_earth_architecture_materials.py
mix assets.build
node clients/tauri/scripts/build-native-assets.mjs
```

Windows: use `python` instead of `python3`. `--source-dir` defaults to `~/Downloads`; `--cache-dir` defaults to `~/.cache/sunracer/architecture-sources`. `--asset NAME` restricts a run to one archive, and `--resolution 512|1k|2k` selects the output size (1K by default; the 4K sources are kept in the cache untouched so a different resolution never needs the archives again). `--jpeg-quality` controls base-colour compression and `--data-quality` the linear maps, which default to a higher quality.

Offline, with no Blender and no archives present:

```sh
python3 scripts/inspect_earth_architecture_sources.py --check
python3 scripts/prepare_earth_architecture_assets.py --check
python3 scripts/setup_earth_architecture_materials.py --check
```

`--check` reports missing or corrupt assets honestly and never fabricates a pass. `setup_earth_architecture_materials.py --clear` restores the empty module and the flat fallback materials.

## What the pipeline does

`inspect_earth_architecture_sources.py` extracts each archive once into a SHA-256 addressed cache, rejecting unsafe members (traversal, absolute paths, symlinks, duplicate casefolded names) through the same guard the tree pipeline uses, then reports the texture maps, Blender materials, image colour spaces, mesh geometry, UV maps and missing texture references actually present. The archive layout is observed, not assumed: every `.blend` found is reported and the shallowest is selected deterministically.

`prepare_earth_architecture_assets.py` drives Blender in background mode with `--factory-startup --disable-autoexec`, scales the largest source map per role to the requested square resolution, and exports the utility box as a self-contained GLB. Base colour is written as JPEG in sRGB; normal, roughness, ambient occlusion and metalness are written as linear `Non-Color` data, also as JPEG but at a higher quality, with output pinned to 8 bits per channel. This matches what the existing terrain pack already ships for its own `nor_gl` maps. Writing float EXR normals as PNG instead produced 16-bit files of 5.5 to 6.0 MiB per 1K map — roughly 8 MiB each once base64 encoded into a bundle already near 30 MiB — for surfaces that are tiled and weathered. OpenGL (`nor_gl`) normals are required and DirectX normals are rejected rather than silently misused. Displacement and packed ARM maps are reported and set aside: the pad and walls are flat geometry and parallax is out of scope.

The manifest records source page, archive SHA-256 and size, selected source filename and width, per-output SHA-256, byte size, pixel dimensions read back from the file's own header, format, colour space, triangle count and the exact conversion settings. Dimensions are verified from the written bytes so a silent export failure cannot ship a 4K map inside a 1K budget. The utility box is scaled like a material source so the GLB embeds game-sized textures, but its maps are not written out separately because they ship inside the model; its embedded images are forced to JPEG, since letting the exporter keep PNG sources as PNG produced a 6.3 MiB prop. The GLB is validated with the existing shared rules: no decoder-dependent extensions, no skins or animations, no external buffer or image URIs, everything embedded, plus a 6000 triangle and 3 MiB site-prop budget. The per-map allowance is 3 MiB at 1K and scales with area, so a deliberate 2K run is not rejected as implausible while the 24 MiB pack budget stays the real guard.

`setup_earth_architecture_materials.py` re-verifies every checksum against the manifest and embeds the maps as base64 data URIs in `apps/sunracer_web/assets/js/game/earth_architecture_data.mjs`. That module is already compiled into the Phoenix, Tauri desktop and phone SBS bundles by the existing esbuild tasks, so packaging needs no new asset path and there is no runtime call to Poly Haven or any external CDN. Processed maps stay in the cache; neither the archives, the 4K sources nor the generated payload are committed. The checked-in module is `null`, which intentionally preserves the flat fallback materials.

## Client surfaces

`earth_architecture_materials.mjs` loads one texture set per scene and shares it across every mesh that uses a surface. Tiling comes from world-scaled geometry UVs rather than per-mesh texture copies, so the same concrete serves the 84 m pad, a walkway and a building approach at a believable slab scale without duplicating GPU memory. World metres per repeat: concrete 4, asphalt 6, corrugated iron 2.5. A regression test asserts these stay in step with the Python pipeline.

Fallback is per surface and non-fatal. A missing, partial or corrupt pack is not an error: a surface is promoted only once its own base colour decodes, otherwise it keeps the flat colour the site shipped with, and all geometry, signage, terrain and return transport still render. Low power loads base colour only and drops metalness. Every texture created by a scene is disposed on scene exit, including loads still in flight, and the installer owns its materials rather than handing them to the host arrays, which would dispose them twice.

## Landing pad treatment

`surface_pad_art.mjs` is a pure function of the pad constants, so browser, desktop and SBS clients derive byte-identical placement with no server round trip and no RNG. It emits slab seams on a 12 m bay spacing, a restrained painted perimeter, directional guidance toward the two public building approaches, passenger safety markings around the return terminal canopy, a painted settlement designation, an asphalt-surfaced freight service lane meeting the existing restricted apron, and low-profile edge markers.

Every part is a flush decal in its own vertical band, so no two coplanar decals share a top plane and nothing exceeds 0.19 units of relief above the pad — well under a step, so none of it reads as an obstacle in the walkable arrival and return route. The 84 × 84 footprint, the 0.12 slab thickness and the authoritative terrain elevation are unchanged, and no collision shape, route permission, terrain sample or solid prop is introduced. Repeated dressing that shares a role and exact dimensions is drawn as one instanced mesh, which takes the pad's 70 decals down to 18 draw calls. Low power keeps the identical layout and only thins the repeated dressing.

The site approach parts the existing `surfaceSitePlan` already derives from the authoritative structure boxes now resolve to these surfaces too: pedestrian paving reads as concrete, the restricted freight apron as asphalt.

## Observed source contents

From the owner's first run on Blender 4.1.1. `concrete_pavement` ships base colour, OpenGL normal, roughness and displacement, with **no ambient occlusion map** — which is why AO is optional rather than required. `asphalt_floor` and `corrugated_iron` yielded base colour, normal and roughness, with `corrugated_iron` also providing metalness. `utility_box_01` exported a single primitive. Displacement was correctly set aside in every case, and no DirectX normal was encountered.

## Verification status

Executed in the editing environment: 729 JS tests pass (705 before this pass, 24 added) and 36 Python pipeline tests pass. Archive extraction, SHA-256 cache addressing, role classification, the driver-to-Blender-script argument contracts and the whole offline `--check` and embedding path were exercised against synthetic fixture archives and a fixture pack.

Verified on the owner's machine: all four archives extract, classify and convert, and Blender 4.1.1 writes every expected map. Draco is present in that build and stayed off, as intended.

Not executed anywhere yet, and required before visual acceptance: a clean end-to-end run through `setup_earth_architecture_materials.py` producing the embedded module, `mix format`, `mix precommit`, the Phoenix server with the structure flags, actual rendering in browser, desktop and phone SBS, and measured frame time, draw calls, triangles and VRAM. No screenshots were taken and no GPU work was performed. Texture colour-space correctness on write, JPEG quality on the normal maps, the painted designation's orientation and the real tiling scale all need eyes on a running client; the first two are the specific risks created by writing linear data as JPEG.
