import test from "node:test"
import assert from "node:assert/strict"
import {facadePlan,facadeStyle} from "./surface_facade.mjs"

const office = "sol:surface:earth:continental_gateway:freight_office"
const wall = {kind:"wall",facility_id:office,x:50.2,z:26,base_m:0,width_m:.4,depth_m:12,height_m:16}

test("office facade follows its existing wall and cannot fill the doorway", () => {
  const {parts,signs} = facadePlan([wall,{...wall,kind:"roof"}])
  assert.ok(parts.length>3)
  assert.equal(signs.length,1)
  assert.equal(signs[0].text,"FREIGHT INSPECTION")
  for (const p of parts) {
    assert.ok(p.z-p.depth_m/2>=20-1e-9 && p.z+p.depth_m/2<=32+1e-9)
    assert.ok(p.width_m<=wall.width_m+.13+1e-9)
    assert.ok(p.base_m>=0 && p.base_m+p.height_m<=16)
  }
  assert.ok(signs[0].x<50)
})

test("no geometry or labels are invented for anonymous or unknown facilities", () => {
  assert.deepEqual(facadePlan([{...wall,facility_id:undefined},{...wall,facility_id:"unknown"}]),{parts:[],signs:[]})
  assert.equal(facadeStyle("toString"),null)
  assert.deepEqual(facadePlan([]),{parts:[],signs:[]})
})
