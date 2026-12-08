// Explicit dev-only staging. Never place licensed assets in the source tree.
import {mkdir, readFile, writeFile, realpath, stat, cp} from "node:fs/promises"
import {createHash} from "node:crypto"
import path from "node:path"

const id = /^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$/
const vector = (v,n) => Array.isArray(v) && v.length===n && v.every(Number.isFinite)
const check = (ok,message) => { if (!ok) throw Error(message) }

export async function stageSettlementPreview({pack,client,destination,collisionPath=null}) {
  const root = await realpath(pack)
  const raw = await readFile(path.join(root,"pack.json"))
  const digest = createHash("sha256").update(raw).digest("hex").slice(0,16)
  const manifest = JSON.parse(raw.toString("utf8"))
  check(manifest.schema==="ai3d.settlement.game_pack.v1","Unsupported AI3D pack")
  check(Array.isArray(manifest.buildings) && manifest.buildings.length>0 && manifest.buildings.length<=100,
    "Invalid building instances")
  const target=path.join(destination,"settlement-assets")
  const assets={}, seen=new Set()
  let total=0
  async function copyGLB(rel,expected,output) {
    check(expected && /^[a-f0-9]{64}$/.test(expected.sha256),"Missing asset checksum")
    const source=await realpath(path.join(root,rel))
    check(source.startsWith(root+path.sep),"Asset escaped pack")
    const info=await stat(source)
    check(info.isFile() && info.size===expected.bytes && info.size>20 &&
      info.size<=32*1024*1024,"Invalid asset size: "+rel)
    total+=info.size
    check(total<=160*1024*1024,"Preview exceeds 160 MiB asset budget")
    const bytes=await readFile(source)
    check(bytes.toString("ascii",0,4)==="glTF" && bytes.readUInt32LE(4)===2 &&
      bytes.readUInt32LE(8)===bytes.length,"Invalid GLB: "+rel)
    check(createHash("sha256").update(bytes).digest("hex")===expected.sha256,
      "Asset checksum mismatch: "+rel)
    await mkdir(path.dirname(path.join(target,output)),{recursive:true})
    await writeFile(path.join(target,output),bytes)
  }
  const buildings=[]
  for (const entry of manifest.buildings) {
    check(id.test(entry.id) && id.test(entry.building) && !seen.has(entry.id) &&
      vector(entry.position,3) && Number.isFinite(entry.yaw_deg) && vector(entry.bounds_xy,4),
      "Invalid building placement")
    seen.add(entry.id)
    const kind=entry.building
    if (!Object.hasOwn(assets,kind)) {
      const a=manifest.assets?.[kind]
      const rel="buildings/"+kind+"/near.glb"
      check(a?.near===rel,"Invalid building asset path")
      const output=kind+".glb"
      await copyGLB(rel,a.near_stats,output)
      assets[kind]={file:output,triangles:a.near_stats.triangles}
    }
    buildings.push({id:entry.id,building:kind,position:entry.position,
      yaw_deg:entry.yaw_deg,bounds_xy:entry.bounds_xy})
  }
  check(manifest.infrastructure?.file==="infrastructure.glb","Invalid infrastructure path")
  await copyGLB("infrastructure.glb",manifest.infrastructure.stats,"infrastructure.glb")
  await writeFile(path.join(target,"manifest.json"),JSON.stringify({digest,buildings,assets,
    infrastructure:"infrastructure.glb"},null,2))
  // Stage the same local v2 geometry used by the development server.
  // Never publish it in normal builds; a missing/mismatched file is optional.
  if(collisionPath){
    try{
      const info=await stat(collisionPath)
      if(info.isFile()&&info.size<=1000000){
        const text=await readFile(collisionPath,"utf8")
        if(["ai3d_gateway_v2\t"+digest,"ai3d_gateway_v3\t"+digest].includes(text.split(/\r?\n/,1)[0])){
          await writeFile(path.join(target,"camera-collision.tsv"),text)
          console.log("Local AI3D camera collision staged")
        }
      }
    }catch(error){
      if(error.code!=="ENOENT")throw error
    }
  }
  // Preview source is outside ui/ and never staged by normal builds.
  for(const name of ["settlement-preview.html","settlement-preview.mjs","settlement-preview.css"])
    await cp(path.join(client,"preview",name),path.join(destination,name))
  const launcher=path.join(destination,"index.html")
  const html=await readFile(launcher,"utf8")
  const marker='id="preview-local"'
  check(html.includes(marker),"Local render-check launcher entry missing")
  const end=html.indexOf("</button>",html.indexOf(marker))+9
  await writeFile(launcher,html.slice(0,end)+
    '\n<a class="text-button" href="./settlement-preview.html">Preview Continental Gateway (local assets)</a>'+
    html.slice(end))
  return {buildings:buildings.length,bytes:total}
}
