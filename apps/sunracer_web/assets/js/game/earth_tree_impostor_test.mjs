import test from "node:test"
import assert from "node:assert/strict"
import * as T from "three"
import {billboardYaw,impostorGeometry,IMPOSTOR_SPAN} from "./earth_tree_renderer.mjs"

test("impostor geometry has 2 or 4 triangles and matches orthographic frame",()=>{
  for(const crossed of [false,true]){
    const g=impostorGeometry(T,crossed)
    assert.equal(g.index.count/3,crossed?4:2)
    assert.equal(g.getAttribute("uv").count,crossed?8:4)
    g.computeBoundingBox()
    assert.ok(Math.abs(g.boundingBox.min.y-(.5-IMPOSTOR_SPAN/2))<1e-6)
    assert.ok(Math.abs(g.boundingBox.max.y-(.5+IMPOSTOR_SPAN/2))<1e-6)
    g.dispose()
  }
})
test("far impostor normal faces viewer horizontally",()=>{
  for(const [x,z] of [[1,0],[-1,0],[0,1],[0,-1],[3,4]]){
    const yaw=billboardYaw(0,0,x,z)
    assert.ok(Math.abs(Math.sin(yaw)-x/Math.hypot(x,z))<1e-9)
    assert.ok(Math.abs(Math.cos(yaw)-z/Math.hypot(x,z))<1e-9)
  }
})
