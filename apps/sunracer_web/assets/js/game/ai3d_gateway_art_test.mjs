import test from "node:test"
import assert from "node:assert/strict"
import {gatewayContract,matchesGateway} from "./ai3d_gateway_art.mjs"

test("local art requires all six exact server footprints and matching pack digest",()=>{
  const digest="0123456789abcdef"
  const ids=["terminal","freight","inspection","power","habitation","research"]
  const walls=ids.map((id,i)=>({kind:"wall",facility_id:"sol:surface:earth:ai3d_"+digest+":"+id,
    x:i*5,z:10,width_m:4,depth_m:6}))
  const contract=gatewayContract(walls)
  assert.ok(contract)
  const manifest={digest,buildings:ids.map((id,i)=>({id,bounds_xy:[i*5-2,-13,i*5+2,-7]}))}
  assert.equal(matchesGateway(manifest,contract),true)
  assert.equal(matchesGateway({...manifest,digest:"ffffffffffffffff"},contract),false)
  assert.equal(gatewayContract(walls.slice(1)),null)
  manifest.buildings[0].bounds_xy[0]+=1
  assert.equal(matchesGateway(manifest,contract),false)
})
