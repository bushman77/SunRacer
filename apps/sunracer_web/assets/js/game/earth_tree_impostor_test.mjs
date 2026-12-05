import test from "node:test"
import assert from "node:assert/strict"
import * as T from "three"
import {billboardYaw,impostorGeometry,IMPOSTOR_SPAN,treePackStatus,tuneFoliageMaterial} from "./earth_tree_renderer.mjs"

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

test("pack status distinguishes the old near-only pack from complete tree LODs",()=>{
  const near={base64:"AAAA"}
  const image={base64:"iVBORw0KGgoAAAA",width:512,height:512}
  assert.deepEqual(treePackStatus({models:{pine:near}}).pine,{near:true,mid:false,impostor:false})
  assert.deepEqual(treePackStatus({models:{pine:near},middle:{pine:near},impostors:{pine:image}}).pine,
    {near:true,mid:true,impostor:true})
  assert.equal(treePackStatus({impostors:{pine:{...image,width:256}}}).pine.impostor,false)
})
test("thin needle cutoff is reduced only on textured cutout foliage",()=>{
  const texture=new T.Texture()
  const foliage=new T.MeshStandardMaterial({map:texture,alphaTest:.5})
  const bark=new T.MeshStandardMaterial({map:texture})
  assert.equal(tuneFoliageMaterial(T,foliage),true)
  assert.equal(foliage.alphaTest,.28)
  assert.equal(foliage.side,T.DoubleSide)
  assert.equal(tuneFoliageMaterial(T,bark),false)
  assert.equal(bark.alphaTest,0)
  foliage.dispose();bark.dispose();texture.dispose()
})
