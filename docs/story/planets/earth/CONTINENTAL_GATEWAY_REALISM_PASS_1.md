# Continental Gateway — realism pass 1

Revision 0.1 | 2026-12-05 | Owner-approved direction; implementation and visual acceptance pending.
Branch: `bushman77/continental-gateway-art-pass`. Baseline: `a67e931ef92fabeb4239ff0392963cc5f85f99e4`.

## Goal and scope

Make the existing Earth arrival site read as a working civilian surface-to-orbit passenger and freight terminal. Near-future, practical, modular, industrial, maintained but weather-exposed. This is an art/asset delivery milestone, not an expansion of the settlement, quest engine or transport mechanics.

Preserve Continental Gateway, its three canonical facility IDs, the existing arrival pad, return attendant, surveyed footprints, entrances, floor elevations, solid furniture, and orbital shuttle/berth persistence. Do not change Chapter 02, rewards, Green Starbase interiors, global DEM or tree packs. All new side missions will be issued at Green Starbase in a separate milestone. Existing story offers are unchanged.

## 0. Verify the baseline

Check working-tree status and HEAD; preserve locally generated DEM/material/model files and stashes. Do not reset, clean or overwrite untracked work. Inspect current `config/runtime.exs`, Core startup and the client build paths.
Start local Phoenix with both `SUNRACER_SCRIPTED_QUESTS=1` and `SUNRACER_EARTH_STRUCTURES=1`, retaining any existing terrain-pack environment settings. In IEx, confirm `Application.get_env(:core, :earth_structures_enabled)` is true and `length(Core.World.SurfaceStructureLayout.current().buildings)` is three. If not, inspect the survey/startup failure rather than bypassing terrain validation. Verify the structure payload reaches browser, desktop and phone SBS; the flag alone does not prove rendering. Do not activate production features.

## 1. Site design and physical constraints

Baseline from SurfaceStructureLayout, SurfaceStructures and EarthSettlementSurvey. Coordinates are arrival-local X/Z; north is negative Z. Retain exact server geometry, including the 84 x 84 pad and clear shuttle interaction area.

| Facility | X | Z | Height | Entrance |
| --- | --- | --- | --- | --- |
| Shuttle terminal | -70..-50 | -20..20 | 18 | East, 6 wide |
| Freight depot | 50..70 | -60..-20 | 24 | None; closed |
| Inspection office | 50..70 | 20..50 | 16 | West, 6 wide |

These are current game-unit dimensions; avatar/eye height is not yet physical-human scale. Do not introduce a global rescaling in this pass. Match visual proportions to existing avatar, doors, camera, wall and furniture descriptors; record any mismatches for a separate scale migration.

### Ground and arrival pad (first visual slice)

- Replace the plain gray pad material with tiled weathered concrete PBR; keep dimensions and elevation.
- Add slab seams, restrained painted perimeter, legible shuttle designation and passenger/service direction markings.
- Upgrade existing approach paths and restricted freight apron with pavement, painted boundaries and material transitions.
- Use flush/inlaid or low-profile decorative markings and emissive edge markers; no obstacles in the arrival/return route. Use a readable color hierarchy and avoid z-fighting.

### Three building exteriors (second visual slice)

- Terminal: light modular cladding, darker structural frames, opaque/glazing-style panels, framed entrance, passenger sign and canopy only where it cannot obstruct traversal. Keep real door gap clear.
- Freight depot: corrugated steel, heavy loading-bay trim, sealed shutter, bay identifiers and utility details. No new entrance.
- Inspection office: restrained concrete/metal cladding, window-style panels, reception sign, entry frame, realistic surface material and existing furniture treatment.
- Preserve wall/roof descriptors and server authority. Do not fake see-through openings or doors where server walls are solid.

### Site dressing (third visual slice)

- Reuse low-cost modular geometry for panel seams, vents, wall-mounted lights, cable conduits and exterior signage.
- Introduce a small approved set of utility props only if they fit existing solid footprints or unreachable restricted space; never create walk-through crates, bollards or barriers in public walkable areas. Ground-level solid props require a separate authoritative collider change and tests before commissioning; defer them otherwise.
- Avoid unverified foundations, new terrain edits, random placement and artificial settlement expansion.

## 2. Poly Haven asset pipeline

Verified candidates (not yet downloaded): [asphalt_floor](https://polyhaven.com/a/asphalt_floor), [concrete_pavement](https://polyhaven.com/a/concrete_pavement), [corrugated_iron](https://polyhaven.com/a/corrugated_iron), [utility_box_01](https://polyhaven.com/a/utility_box_01). [License](https://polyhaven.com/license): CC0 assets, commercial use and redistribution permitted. Check asset-specific identity, availability and acquisition terms; use only official permitted acquisition routes. Keep provenance even when attribution is optional. No external brand logos.

Implement a reproducible preparation/check script following the existing Earth tree scripts' patterns. Record asset IDs, source page and download URL, source resolution, license, exact SHA-256, processed files and hashes, dimensions/triangle count and conversion recipe. Separate raw cache from small distributable assets; avoid storing source-resolution archives or huge generated modules in Git. Make checks work offline without downloading; report missing or corrupt assets honestly.

Initial material set: concrete/paving and corrugated metal; one optional utility prop later. Use 1K textures initially, 2K only after measured need. Pack AO/roughness/metalness if supported by the existing pipeline, use OpenGL normals and correct linear vs sRGB color spaces. Use scale-aware UV repeats rather than stretching across entire walls; avoid expensive displacement, per-object texture copies and new required GLTF extensions without compatibility tests. Asset fallback must retain all wall meshes, signage, terrain and return transport if a material/model fails to load.

Bundle processed assets in the actual supported browser/Tauri/SBS asset path, verifying offline client loading. No runtime calls to Poly Haven or arbitrary external CDN; do not pass model binaries through world snapshots. Reuse existing local asset resolver, loader and disposal lifecycle; inspect desktop and SBS distribution scripts before selecting the final destination. Never hardcode developer-specific asset paths.

## 3. Implementation boundaries

Inspect:
- apps/core/lib/core/world/surface_structure_layout.ex
- apps/core/lib/core/world/surface_structures.ex
- apps/core/lib/core/world/earth_settlement_survey.ex
- apps/sunracer_web/assets/js/game/earth_surface_art.mjs
- apps/sunracer_web/assets/js/game/surface_structure_boxes.mjs
- existing facadePlan, surfaceSitePlan, surfaceOfficeArt helpers (locate their modules)
- apps/sunracer_web/assets/js/game/sbs_relay_world.mjs
- scripts/prepare_earth_tree_lods.py and related setup/check scripts

Use the existing server-supplied boxes as the source of truth. Derive decoration deterministically from valid facility IDs and geometry. Empty/malformed layout should never produce floating buildings. Retain current structure key/update and disposal behavior, and account for async texture/model cancellation on scene change. No gameplay dependency on downloaded art. Reuse materials and geometry, instance repeating decorative elements where useful, bound per-scene lights and draw calls; low-power SBS should use the same layout with simpler materials/dressing. Measure before/after frame time, draw calls, triangles and memory; no unmeasured FPS guarantees.

## 4. Acceptance gates

- Baseline: all three buildings visible when commissioned; absent when disabled, no invisible collisions. Existing pad, return attendant, Atlas markers and layout preserved.
- Ground: visibly improved concrete and markings in desktop and SBS; no clipping, flicker, blocked return route or floating details.
- Exteriors: each facility legible and distinct from pad; existing doors, swept collision, office furniture and restricted depot remain correct; safe restored poses.
- Assets: provenance/manifest validated, offline packaged client works, missing/corrupt optional art safely falls back; no runtime network dependency, no leaks after repeated scene entry/exit.
- Tests: `mix format`, focused Core structure tests, `mix precommit`, `npm test --prefix apps/sunracer_web/assets`, asset check and `mix assets.build`. Add targeted JS fixtures for deterministic placement, valid geometry and safe missing-asset behavior. Rebuild matching native and SBS viewers through the existing workflow.
- Manual: take before/after screenshots from same viewpoint, walk terminal/office doors, test depot wall, return shuttle, reconnect, Atlas and low-power SBS. Report measured performance, remaining limitations and exact files changed.
- Stop after each visual slice for owner review. No merge or deployment without approval.

## Next milestone (not authorized by this art pass)

Permanent Earth support NPCs, first Continental Operations survey mission issued at Green Starbase, concurrent side-quest tracking, then repeatable contract economy and Green Starbase modernization. No new NPCs, quest activation, pricing or story changes in this pass.
