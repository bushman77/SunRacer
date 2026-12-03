import test from "node:test"
import assert from "node:assert/strict"
import {globalView,globalPan,globalZoom,globalPoint,localToGeo,geoTilePosition,globalKeys,buildGlobalRelief} from "./global_surface_atlas.mjs"
import {tileVertexDirection,SIDE} from "./planetary_terrain.mjs"
test("world map wraps longitude and clamps latitude at the poles",()=>{
  assert.deepEqual(globalView(190,80,360),{lon:-170,lat:0,span:360})
  assert.equal(globalPan(globalView(170,0,360),-40,0,640).lon,-167.5)
  assert.equal(globalView(0,99,20).lat,85)
  assert.equal(globalZoom(globalView(0,0,20),.1).span,2)
  assert.equal(globalPoint(globalView(179,0,20),-179,0,640).x,384)
})
test("local projection preserves anchor and east/north directions",()=>{
  assert.deepEqual(localToGeo(0,0),{lat:45,lon:-110})
  assert.ok(localToGeo(1000,0).lon>-110)
  assert.ok(localToGeo(0,-1000).lat>45)
  assert.ok(localToGeo(0,1000).lat<45)
})
test("inverse geographic cube lookup roundtrips tile vertices",()=>{
  assert.equal(globalKeys().length,24)
  for(const key of globalKeys()){
    const d=tileVertexDirection(key,8,24)
    const lat=Math.asin(d[2])*180/Math.PI,lon=Math.atan2(d[1],d[0])*180/Math.PI
    const p=geoTilePosition(lat,lon)
    assert.deepEqual(p.key,key)
    assert.ok(Math.abs(p.u-.25)<1e-9)
    assert.ok(Math.abs(p.v-.75)<1e-9)
  }
})
test("world raster shows all supplied coverage and leaves absent data blank",()=>{
  let image
  const ctx={createImageData:(w,h)=>({data:new Uint8ClampedArray(w*h*4)}),putImageData:i=>{image=i}}
  const tiles=globalKeys().map(key=>({key,heights:new Float64Array(SIDE*SIDE).fill(200)}))
  buildGlobalRelief(ctx,tiles,16,8)
  for(let i=3;i<image.data.length;i+=4)assert.equal(image.data[i],255)
  buildGlobalRelief(ctx,[],16,8)
  for(let i=3;i<image.data.length;i+=4)assert.equal(image.data[i],0)
})
