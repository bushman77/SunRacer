import test from "node:test"
import assert from "node:assert/strict"
import {mkdtemp,mkdir,writeFile,readFile,rm} from "node:fs/promises"
import {tmpdir} from "node:os"
import {createHash} from "node:crypto"
import path from "node:path"
import {fileURLToPath} from "node:url"
import {stageSettlementPreview} from "../scripts/stage-settlement-preview.mjs"

test("local preview stages verified GLBs, rejects checksum mismatch",async()=>{
  const root=await mkdtemp(path.join(tmpdir(),"settlement-preview-"))
  try{
    const pack=path.join(root,"pack"),destination=path.join(root,"dist")
    await mkdir(path.join(pack,"buildings/unit"),{recursive:true})
    await mkdir(destination)
    const bytes=Buffer.alloc(24)
    bytes.write("glTF");bytes.writeUInt32LE(2,4);bytes.writeUInt32LE(bytes.length,8)
    const stats={sha256:createHash("sha256").update(bytes).digest("hex"),bytes:bytes.length,triangles:12}
    await writeFile(path.join(pack,"buildings/unit/near.glb"),bytes)
    await writeFile(path.join(pack,"infrastructure.glb"),bytes)
    await writeFile(path.join(destination,"index.html"),'<button id="preview-local">Preview</button>')
    const manifest={schema:"ai3d.settlement.game_pack.v1",
      buildings:[{id:"one",building:"unit",position:[1,2,0],yaw_deg:90,bounds_xy:[0,0,2,3]}],
      assets:{unit:{near:"buildings/unit/near.glb",near_stats:stats}},
      infrastructure:{file:"infrastructure.glb",stats}}
    await writeFile(path.join(pack,"pack.json"),JSON.stringify(manifest))
    const client=fileURLToPath(new URL("../",import.meta.url))
    const args={pack,client,destination}
    assert.equal((await stageSettlementPreview(args)).buildings,1)
    assert.match(await readFile(path.join(destination,"index.html"),"utf8"),/settlement-preview.html/)
    assert.deepEqual(await readFile(path.join(destination,"settlement-assets/unit.glb")),bytes)
    const data=JSON.parse(await readFile(path.join(destination,"settlement-assets/manifest.json"),"utf8"))
    assert.deepEqual(data.buildings[0].position,[1,2,0])
    assert.equal(data.assets.unit.file,"unit.glb")
    manifest.assets.unit.near_stats={...stats,sha256:"0".repeat(64)}
    await writeFile(path.join(pack,"pack.json"),JSON.stringify(manifest))
    await assert.rejects(stageSettlementPreview(args),/checksum mismatch/)
  }finally{await rm(root,{recursive:true,force:true})}
})
