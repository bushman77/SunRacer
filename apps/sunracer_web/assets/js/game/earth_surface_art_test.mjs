import test from "node:test"
import assert from "node:assert/strict"
import {surfaceTiles, TILE_M, SURFACE_HALF_M, SURFACE_ID} from "./earth_surface_art.mjs"
import {stationLayout} from "./forward_refinery_art.mjs"

test("Earth surface has a bounded local terrain pool and a separate scene", () => {
  assert.equal(stationLayout(SURFACE_ID), "surface")
  assert.equal(stationLayout("sol:base:earth"), "refinery")
  assert.equal(surfaceTiles(0,0).length,49)
  const before = surfaceTiles(0,0)
  const after = surfaceTiles(TILE_M,0)
  assert.notDeepEqual(before,after)
  for (const [x,z] of [[0,0],[8000,8000],[-8000,-8000]]) {
    const tiles = surfaceTiles(x,z)
    assert.ok(tiles.length <= 49)
    assert.equal(new Set(tiles.map(t => t.i+":"+t.j)).size, tiles.length)
    assert.ok(tiles.every(t => Math.abs(t.x)+TILE_M/2 <= SURFACE_HALF_M &&
      Math.abs(t.z)+TILE_M/2 <= SURFACE_HALF_M))
  }
  assert.deepEqual(surfaceTiles(NaN,0),[])
})
