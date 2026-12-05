import test from "node:test"
import assert from "node:assert/strict"
import {surfaceStructureBoxes} from "./surface_structure_boxes.mjs"
import {surfaceSitePlan} from "./surface_site_art.mjs"
import {surfacePadPlan, PAD_HALF_M, siteSurfaceMaterial} from "./surface_pad_art.mjs"

// The authoritative commissioned layout, transcribed from a live development
// server: Core.World.SurfaceStructures.preview/0 with the owner-verified
// imported DEM (terrain fingerprint adfd4aad...), passed through
// SurfaceStructureLayout.build/1, which centres each wall rect and the bounds
// roof. Keeping the real geometry as the fixture is what proves the decoration
// derives from the server rather than from assumptions about it.
const id = name => "sol:surface:earth:continental_gateway:" + name
const centred = (facility, kind, [x0, x1, z0, z1], base, height) => ({
  facility_id: id(facility), kind,
  x: (x0 + x1) / 2, z: (z0 + z1) / 2,
  width_m: x1 - x0, depth_m: z1 - z0, base_m: base, height_m: height,
})

export const COMMISSIONED_BOXES = [
  // Shuttle terminal, 18 high, six-wide east entrance.
  ...[[-70, -50, -20, -19.6], [-70, -50, 19.6, 20], [-70, -69.6, -20, 20],
      [-50.4, -50, -20, -3.0], [-50.4, -50, 3.0, 20]]
    .map(rect => centred("shuttle_terminal", "wall", rect, 0, 18)),
  centred("shuttle_terminal", "roof", [-70, -50, -20, 20], 18, 0.3),
  // Freight depot, 24 high, closed.
  ...[[50, 70, -60, -59.6], [50, 70, -20.4, -20], [50, 50.4, -60, -20],
      [69.6, 70, -60, -20]]
    .map(rect => centred("freight_depot", "wall", rect, 0, 24)),
  centred("freight_depot", "roof", [50, 70, -60, -20], 24, 0.3),
  // Freight inspection office, 16 high, six-wide west entrance, two furniture pieces.
  ...[[50, 70, 20, 20.4], [50, 70, 49.6, 50], [50, 50.4, 20, 32.0],
      [50, 50.4, 38.0, 50], [69.6, 70, 20, 50]]
    .map(rect => centred("freight_office", "wall", rect, 0, 16)),
  centred("freight_office", "roof", [50, 70, 20, 50], 16, 0.3),
  centred("freight_office", "counter", [60, 63, 24, 31], 0, 4.5),
  centred("freight_office", "workstation", [60, 64, 40, 44], 0, 4.0),
]

test("the commissioned layout passes the client validator intact", () => {
  // Core's own structure test asserts this same count server-side.
  assert.equal(COMMISSIONED_BOXES.length, 19)
  assert.equal(surfaceStructureBoxes(COMMISSIONED_BOXES).length, 19)
  assert.deepEqual(surfaceStructureBoxes(COMMISSIONED_BOXES), COMMISSIONED_BOXES)
})

test("both public entrances get approach paving and the depot gets none", () => {
  const plan = surfaceSitePlan(COMMISSIONED_BOXES)
  const paving = plan.filter(p => p.role === "paving")
    .map(p => [p.facility_id, p.x - p.width_m / 2, p.x + p.width_m / 2,
      p.z - p.depth_m / 2, p.z + p.depth_m / 2])
  assert.deepEqual(paving, [
    [id("shuttle_terminal"), -50, -42, -2.8, 2.8],
    [id("freight_office"), 42, 50, 32.2, 37.8],
  ])
  const depot = plan.filter(p => p.facility_id === id("freight_depot"))
  assert.ok(depot.length > 0)
  assert.ok(depot.every(p => ["restricted_apron", "hazard"].includes(p.role)),
    "the closed depot must never receive a public walkway")
})

test("on-pad guidance meets the approach paving at the pad edge", () => {
  const paving = surfaceSitePlan(COMMISSIONED_BOXES).filter(p => p.role === "paving")
  const guides = surfacePadPlan().filter(p => p.role === "guide")
  const lanes = [...new Set(guides.map(p => p.z))]
  assert.equal(lanes.length, 2, "one guidance run per public approach")
  for (const z of lanes) {
    const run = guides.filter(p => p.z === z)
    const outer = run.reduce((a, p) => Math.abs(p.x) > Math.abs(a.x) ? p : a)
    const side = Math.sign(outer.x)
    // Guidance stays on the pad; the paving carries on from the pad edge.
    assert.ok(Math.abs(outer.x) + outer.width_m / 2 <= PAD_HALF_M,
      `guidance at z=${z} overhangs the pad edge`)
    const approach = paving.find(p => Math.sign(p.x) === side &&
      Math.abs(p.z - z) <= p.depth_m / 2)
    assert.ok(approach, `no approach paving aligns with the guidance run at z=${z}`)
    assert.equal(approach.x - side * approach.width_m / 2, side * PAD_HALF_M,
      "paving must start exactly at the pad edge, leaving no gap or overlap")
    // The run must point at the approach, not merely exist on the same side.
    const gap = side * PAD_HALF_M - (outer.x + side * outer.width_m / 2)
    assert.ok(Math.abs(gap) <= 4,
      `guidance at z=${z} stops ${Math.abs(gap).toFixed(1)} short of the paving`)
  }
})

test("approach surfaces resolve to the same architectural materials as the pad", () => {
  const plan = surfaceSitePlan(COMMISSIONED_BOXES)
  const surfaces = new Map()
  for (const p of plan) surfaces.set(p.role, siteSurfaceMaterial(p.role))
  assert.equal(surfaces.get("paving"), "concrete")
  assert.equal(surfaces.get("restricted_apron"), "asphalt")
  // Painted details stay untextured so they survive a missing asset pack.
  for (const role of ["edge", "guide", "hazard"]) {
    assert.equal(surfaces.get(role), null)
  }
})

test("an uncommissioned site produces no approach decoration", () => {
  assert.deepEqual(surfaceSitePlan([]), [])
  // Pad decals are independent of commissioning and must still be produced.
  assert.ok(surfacePadPlan().length > 0)
})
