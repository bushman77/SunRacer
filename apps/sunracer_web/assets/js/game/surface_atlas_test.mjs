import test from "node:test"
import assert from "node:assert/strict"
import {atlasView,atlasPoint,atlasWorld,atlasZoom,atlasPan,shuttleDirection} from "./surface_atlas.mjs"

test("full region fits exactly when centered and can pan at all zoom levels",()=>{
  assert.deepEqual(atlasView(2000,-1000,16000),{x:2000,z:-1000,span:16000})
  assert.deepEqual(atlasView(-2000,1000,16000),{x:-2000,z:1000,span:16000})
  assert.deepEqual(atlasView(-0,-0,4000),{x:0,z:0,span:4000})
  assert.deepEqual(atlasPoint(atlasView(0,0,16000),-8000,-8000,640),{x:0,y:0})
  assert.deepEqual(atlasPoint(atlasView(0,0,16000),8000,8000,640),{x:640,y:640})
  assert.deepEqual(atlasView(9000,-9000,10),{x:8000,z:-8000,span:1000})
})
test("zoom preserves the cursor world location away from edges",()=>{
  const v=atlasView(0,0,8000),w=atlasWorld(v,480,160,640)
  const next=atlasZoom(v,.5,.75,.25)
  assert.deepEqual(atlasWorld(next,480,160,640),w)
  assert.equal(atlasZoom(next,.001).span,1000)
  assert.equal(atlasZoom(next,100).span,16000)
})
test("drag moves the map in pointer direction and clamps its center",()=>{
  const v=atlasView(0,0,4000)
  assert.deepEqual(atlasPan(v,160,-160,640),{x:-1000,z:1000,span:4000})
  assert.equal(atlasPan(v,99999,0,640).x,-8000)
  const full=atlasView(0,0,16000)
  const moved=atlasPan(full,80,-40,640)
  assert.deepEqual(moved,{x:-2000,z:1000,span:16000})
  assert.deepEqual(atlasPoint(moved,0,0,640),{x:400,y:280})
  assert.deepEqual(atlasPan(moved,-80,40,640),full)
})
test("shuttle bearing agrees with north-zero clockwise heading",()=>{
  assert.equal(shuttleDirection({x:0,z:500}).bearing,0)
  assert.equal(shuttleDirection({x:-500,z:0}).bearing,90)
  assert.equal(shuttleDirection({x:0,z:-500}).bearing,180)
  assert.equal(shuttleDirection({x:500,z:0}).bearing,270)
  assert.equal(shuttleDirection({x:300,z:400}).distance,500)
  assert.equal(shuttleDirection({x:0,z:0}).bearingText,"HERE")
})
