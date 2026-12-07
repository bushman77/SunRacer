// Local gameplay art, enabled only by the matching authoritative server layout.
const prefix = /^sol:surface:earth:ai3d_([0-9a-f]{16}):(terminal|freight|inspection|power|habitation|research)$/

export function gatewayContract(boxes) {
  const walls=boxes.filter(b=>b.kind==="wall")
  if(walls.length!==6)return null
  let digest=null
  const bounds={}
  for(const wall of walls){
    const match=prefix.exec(wall.facility_id||"")
    if(!match || (digest && digest!==match[1]) || Object.hasOwn(bounds,match[2]))return null
    digest=match[1]
    bounds[match[2]]=[wall.x-wall.width_m/2,-wall.z-wall.depth_m/2,
      wall.x+wall.width_m/2,-wall.z+wall.depth_m/2]
  }
  return {digest,bounds}
}

export function matchesGateway(manifest,contract){
  if(manifest?.digest!==contract.digest || manifest.buildings?.length!==6)return false
  const seen=new Set()
  return manifest.buildings.every(b=>{
    if(seen.has(b.id))return false
    seen.add(b.id)
    const expected=contract.bounds[b.id]
    return expected && Array.isArray(b.bounds_xy) && b.bounds_xy.length===4 &&
      b.bounds_xy.every((v,i)=>Number.isFinite(v)&&Math.abs(v-expected[i])<1e-6)
  })
}

function disposeRoots(roots){
  const resources=new Set()
  for(const root of roots)root.traverse(node=>{
    if(node.geometry)resources.add(node.geometry)
    for(const m of Array.isArray(node.material)?node.material:[node.material]){
      if(!m)continue
      resources.add(m)
      for(const v of Object.values(m))if(v?.isTexture)resources.add(v)
    }
  })
  for(const r of resources)r.dispose()
}

export function createGatewayArt(interior, parent, ground, onReady){
  const T=interior.THREE
  let disposed=false, generation=0, active=null, key=null
  function clear(){
    if(active){parent.remove(active);disposeRoots([active]);active=null}
    interior.ai3dGatewayActive=false
    onReady(false)
  }
  async function apply(contract){
    const next=contract?.digest??null
    if(next===key)return
    key=next
    const token=++generation
    clear()
    if(!contract || typeof document==="undefined" ||
      document.querySelector("#game-client")?.dataset.nativeClient!=="true" ||
      typeof interior.loadGltf!=="function")return
    const root=new T.Group()
    root.name="AI3D / Continental Gateway"
    root.position.y=ground
    try{
      const base=new URL("./settlement-assets/",document.baseURI)
      const response=await fetch(new URL("manifest.json",base))
      if(!response.ok)throw Error("AI3D pack not staged in native client")
      const manifest=await response.json()
      if(!matchesGateway(manifest,contract))throw Error("AI3D client and server layouts differ")
      const load=async file=>{
        if(!/^[a-z0-9_]+\.glb$/.test(file))throw Error("Invalid AI3D model name")
        const gltf=await interior.loadGltf(new URL(file,base).href)
        if(!gltf?.scene)throw Error("Missing GLB scene")
        return gltf.scene
      }
      root.add(await load(manifest.infrastructure))
      for(const b of manifest.buildings){
        if(disposed||token!==generation)throw Error("Cancelled")
        const holder=new T.Group()
        const [x,y,z]=b.position
        holder.position.set(x,z,-y)
        holder.rotation.y=T.MathUtils.degToRad(b.yaw_deg)
        holder.add(await load(manifest.assets[b.building].file))
        root.add(holder)
      }
      if(disposed||token!==generation)throw Error("Cancelled")
      parent.add(root)
      active=root
      interior.ai3dGatewayActive=true
      onReady(true)
      console.info("SpaceNova: loaded matching AI3D Continental Gateway",contract.digest)
    }catch(error){
      disposeRoots([root])
      if(!disposed&&token===generation)console.warn("SpaceNova AI3D gateway art unavailable:",error)
    }
  }
  return {apply,dispose(){disposed=true;++generation;clear()}}
}
