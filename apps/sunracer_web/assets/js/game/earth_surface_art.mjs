// Procedural Earth development terrain. Bounded local tile pool, with
// vertices and ground sampling matching the authoritative Core height field.
import {GRID_STEP, terrainVertex, terrainHeight, TERRAIN_COVERAGE_HALF_M} from "./earth_terrain.mjs"
import {DEM_SHA256} from "./earth_dem_data.mjs"
import {surfaceViewSpec} from "./surface_view_distance.mjs"
import {surfaceStructureBoxes} from "./surface_structure_boxes.mjs"
import {facadePlan,facadeStyle} from "./surface_facade.mjs"
import {surfaceSitePlan} from "./surface_site_art.mjs"
import {surfaceOfficeArt} from "./surface_office_art.mjs"
import {installEarthMaterials} from "./earth_materials.mjs"
export const SURFACE_ID = "sol:surface:earth:arrival_site"
export const SURFACE_HALF_M = TERRAIN_COVERAGE_HALF_M
export const TILE_M = 500
const GRID = SURFACE_HALF_M * 2 / TILE_M
const RING = 3

export function surfaceTiles(x, z, ring = RING) {
  if (!Number.isFinite(x) || !Number.isFinite(z) || !Number.isInteger(ring) || ring < 3 || ring > 8) return []
  const cell = value => Math.max(0, Math.min(GRID - 1,
    Math.floor((value + SURFACE_HALF_M) / TILE_M)))
  const cx = cell(x), cz = cell(z), tiles = []
  for (let j = Math.max(0, cz - ring); j <= Math.min(GRID - 1, cz + ring); j++) {
    for (let i = Math.max(0, cx - ring); i <= Math.min(GRID - 1, cx + ring); i++) {
      tiles.push({i, j, x: -SURFACE_HALF_M + (i + .5) * TILE_M,
        z: -SURFACE_HALF_M + (j + .5) * TILE_M})
    }
  }
  return tiles
}

// All tiles use the same world-grid samples and triangle diagonal. Normals
// use neighboring samples even at tile edges, eliminating lighting seams.
export function terrainTileData(tile) {
  const n = TILE_M / GRID_STEP, side = n + 1
  const positions = new Float32Array(side * side * 3)
  const normals = new Float32Array(positions.length)
  const colors = new Float32Array(positions.length)
  const indices = new Uint16Array(n*n*6)
  for (let j=0; j<=n; j++) {
    for (let i=0; i<=n; i++) {
      const lx = i*GRID_STEP - TILE_M/2, lz = j*GRID_STEP - TILE_M/2
      const x = tile.x + lx, z = tile.z + lz, h = terrainVertex(x,z)
      const dx = (terrainVertex(x+GRID_STEP,z)-terrainVertex(x-GRID_STEP,z))/(2*GRID_STEP)
      const dz = (terrainVertex(x,z+GRID_STEP)-terrainVertex(x,z-GRID_STEP))/(2*GRID_STEP)
      const length = Math.hypot(dx,1,dz)
      const k = (j*side+i)*3
      positions.set([lx,h,lz],k)
      normals.set([-dx/length,1/length,-dz/length],k)
      // Blend meadow, soil and exposed rock using the common height field.
      const rock = Math.max(0,Math.min(1,(Math.hypot(dx,dz)-.32)*1.7))
      const shade = .92 + .08*Math.sin(x/19)*Math.cos(z/23)
      const grass = [Math.max(.08,Math.min(.43,.20+.0002*h)),Math.max(.14,Math.min(.48,.34+.0001*h)),.105]
      const stone = [.37,.32,.26]
      for(let c=0;c<3;c++) colors[k+c]=(grass[c]*(1-rock)+stone[c]*rock)*shade
    }
  }
  let k=0
  for(let j=0;j<n;j++) for(let i=0;i<n;i++){
    const a=j*side+i,b=a+1,c=a+side,d=c+1
    indices.set([a,c,b,b,c,d],k);k+=6
  }
  return {positions,normals,colors,indices}
}

// Sparse, repeatable vegetation. These are decorative meshes only, not
// harvestable entities or collision obstacles. Do not plant on the pad.
export function terrainTrees(tile) {
  const trees=[]
  for(let j=0;j<10;j++) for(let i=0;i<10;i++){
    const a=tile.i*10+i,b=tile.j*10+j
    const hash=(a*73856093+b*19349663)>>>0
    const x=tile.x-250+i*50+10+(hash%31)
    const z=tile.z-250+j*50+10+((hash>>>8)%31)
    if(Math.max(Math.abs(x),Math.abs(z))<120)continue
    // Clusters of forest alternate with open grassland.
    const forest=.5+.5*Math.sin(x/270)*Math.cos(z/330)
    if((hash%100)/100>forest*.65)continue
    const h=terrainHeight(x,z)
    if(h>230 && !DEM_SHA256)continue
    trees.push({x,z,h,size:11+(hash%13),yaw:(hash%628)/100})
  }
  return trees
}

export function buildEarthSurface(interior) {
  const T = interior.THREE
  const group = new T.Group()
  group.name = "SunRacer / Earth surface arrival"
  group.userData.nonInteractive = true
  interior.node = group
  interior.scene.add(group)
  const material = (color, basic = false) => {
    const m = basic ? new T.MeshBasicMaterial({color}) :
      new T.MeshStandardMaterial({color, roughness: .95})
    interior.materials.push(m)
    return m
  }
  const terrainMaterial = new T.MeshStandardMaterial({vertexColors:true,roughness:1})
  interior.materials.push(terrainMaterial)
  const surfaceMaterials=installEarthMaterials(T,terrainMaterial,{lowPower:interior.lowPower})
  const concrete = material(0x707b7d)
  const yellow = material(0xffd45b, true)
  const white = material(0xe8f1f2, true)
  const steel = material(0x455a65)
  const blue = material(0x357ea5)
  const ground = -4.75
  const pool = []
  const addSlot = () => {
    const geometry = new T.BufferGeometry()
    const mesh = new T.Mesh(geometry,terrainMaterial)
    mesh.visible = false
    group.add(mesh)
    const slot = {mesh,key:null}
    pool.push(slot)
    return slot
  }
  const trunkMaterial = material(0x69533c)
  const pineMaterial = material(0x315c31)
  const trunkGeometry = new T.CylinderGeometry(.13,.22,1,5)
  const pineGeometry = new T.ConeGeometry(1,1,7)
  interior.geometries.push(trunkGeometry,pineGeometry)
  const treeCapacity = 49*100
  const trunks = new T.InstancedMesh(trunkGeometry,trunkMaterial,treeCapacity)
  const crowns = new T.InstancedMesh(pineGeometry,pineMaterial,treeCapacity)
  for(const mesh of [trunks,crowns]){
    mesh.count=0
    mesh.instanceMatrix.setUsage(T.DynamicDrawUsage)
    mesh.frustumCulled=false
    group.add(mesh)
  }
  const transform = new T.Object3D()
  // Instance buffers need explicit disposal in addition to geometry/materials.
  interior.disposeSurface = () => {
    surfaceMaterials.dispose()
    trunks.dispose();crowns.dispose()
    for (const slot of pool) slot.mesh.geometry.dispose()
    pool.length = 0
  }
  const box = (w,h,d,m,x,y,z) => {
    const g = new T.BoxGeometry(w,h,d)
    const mesh = new T.Mesh(g,m)
    interior.geometries.push(g); mesh.position.set(x,y,z); group.add(mesh)
    return mesh
  }
  // The server sends the exact surveyed collision wall rectangles as boxes.
  // The ground offset is the same one used by terrain tiles; no local layout
  // or dimensions are invented. Roofs are overhead, not horizontal colliders.
  const structureWall = material(0x72848f)
  const structureRoof = material(0x354a58)
  const facadeMaterials = new Map()
  const facadeMaterial = (color,basic=false) => {
    const key = color+":"+basic
    if (!facadeMaterials.has(key)) facadeMaterials.set(key,material(color,basic))
    return facadeMaterials.get(key)
  }
  const structureGroup = new T.Group()
  group.add(structureGroup)
  let lastStructureInput = null, structureKey = ""
  const clearStructures = () => {
    for (const mesh of [...structureGroup.children]) {
      structureGroup.remove(mesh)
      mesh.geometry.dispose()
      if (mesh.userData.facadeSign) {
        mesh.material.map?.dispose()
        mesh.material.dispose()
      }
    }
  }
  const disposeTerrain = interior.disposeSurface
  interior.disposeSurface = () => { clearStructures(); disposeTerrain() }
  interior.setSurfaceStructures = input => {
    if (input === lastStructureInput) return
    lastStructureInput = input
    const boxes = surfaceStructureBoxes(input)
    const key = JSON.stringify(boxes)
    if (key === structureKey) return
    structureKey = key
    clearStructures()
    for (const b of boxes) {
      const geometry = new T.BoxGeometry(b.width_m,b.height_m,b.depth_m)
      const style = facadeStyle(b.facility_id)
      const surface = b.kind === "roof" ? structureRoof :
        b.kind === "counter" || b.kind === "workstation" ? facadeMaterial(0x344e54) :
        style ? facadeMaterial(style.shell) : structureWall
      const mesh = new T.Mesh(geometry,surface)
      mesh.position.set(b.x,ground+b.base_m+b.height_m/2,b.z)
      structureGroup.add(mesh)
    }
    for (const p of surfaceSitePlan(boxes)) {
      const geometry = new T.BoxGeometry(p.width_m,p.height_m,p.depth_m)
      const mesh = new T.Mesh(geometry,facadeMaterial(p.color,
        p.role === "edge" || p.role === "guide" || p.role === "hazard"))
      mesh.position.set(p.x,ground+p.base_m+p.height_m/2,p.z)
      structureGroup.add(mesh)
    }
    for (const p of surfaceOfficeArt(boxes)) {
      const geometry = new T.BoxGeometry(p.width_m,p.height_m,p.depth_m)
      const mesh = new T.Mesh(geometry,facadeMaterial(p.color,p.basic))
      mesh.position.set(p.x,ground+p.base_m+p.height_m/2,p.z)
      structureGroup.add(mesh)
    }
    const {parts,signs} = facadePlan(boxes)
    for (const p of parts) {
      const style = facadeStyle(p.facility_id)
      const color = p.color ?? (p.role === "glazing" ? 0x315968 :
        p.role === "industrial" ? 0x59615e : style.trim)
      const geometry = new T.BoxGeometry(p.width_m,p.height_m,p.depth_m)
      const mesh = new T.Mesh(geometry,facadeMaterial(color,p.basic ?? false))
      mesh.position.set(p.x,ground+p.base_m+p.height_m/2,p.z)
      structureGroup.add(mesh)
    }
    if (typeof document !== "undefined" && T.CanvasTexture && T.PlaneGeometry) {
      for (const s of signs) {
        const canvas = document.createElement("canvas")
        canvas.width=1024; canvas.height=192
        const ctx=canvas.getContext("2d")
        if (!ctx) continue
        ctx.fillStyle="#15272e";ctx.fillRect(0,0,1024,192)
        ctx.fillStyle="#"+s.color.toString(16).padStart(6,"0")
        ctx.fillRect(0,0,1024,10);ctx.fillRect(0,182,1024,10)
        ctx.font="bold 54px sans-serif";ctx.textAlign="center"
        ctx.fillText(s.text,512,120,980)
        const texture=new T.CanvasTexture(canvas)
        texture.colorSpace=T.SRGBColorSpace
        const m=new T.MeshBasicMaterial({map:texture,side:T.DoubleSide})
        const mesh=new T.Mesh(new T.PlaneGeometry(s.width,s.height),m)
        mesh.userData.facadeSign=true
        mesh.position.set(s.x,ground+s.y,s.z)
        mesh.rotation.y=s.yaw
        structureGroup.add(mesh)
      }
    }
  }
  box(84,.12,84,concrete,0,ground+.06,0)
  for (const x of [-38,38]) box(1,.04,76,yellow,x,ground+.14,0)
  for (const z of [-38,38]) box(76,.04,1,yellow,0,ground+.14,z)
  for (const x of [-10,10]) box(1.5,.04,20,white,x,ground+.14,-18)
  box(20,.04,1.5,white,0,ground+.14,-18)
  // Open-air return terminal. Keep all substantial equipment above the
  // shared walking plane rather than implying unsupported obstacle physics.
  box(14,.8,10,steel,0,5.7,-4)
  box(12,.3,1,blue,0,5.1,0.8)
  interior.signTexts.push("EARTH ARRIVAL / RETURN SHUTTLE")
  if (typeof document !== "undefined" && T.CanvasTexture && T.PlaneGeometry) {
    const canvas = document.createElement("canvas")
    canvas.width = 1024; canvas.height = 192
    const ctx = canvas.getContext("2d")
    if (ctx) {
      ctx.fillStyle="#19394c"; ctx.fillRect(0,0,1024,192)
      ctx.fillStyle="#ffffff"; ctx.font="bold 56px sans-serif"; ctx.textAlign="center"
      ctx.fillText("EARTH  /  RETURN SHUTTLE",512,118,970)
      const texture = new T.CanvasTexture(canvas)
      texture.colorSpace = T.SRGBColorSpace
      interior.textures.push(texture)
      const m = new T.MeshBasicMaterial({map:texture,side:T.DoubleSide})
      interior.materials.push(m)
      const g = new T.PlaneGeometry(14,2.625)
      interior.geometries.push(g)
      const sign = new T.Mesh(g,m); sign.position.set(0,7.1,1.2); group.add(sign)
    }
  }
  const ambient = new T.HemisphereLight(0xb9dcff,0x456038,2.0)
  const sun = new T.DirectionalLight(0xfff1d0,2.7)
  sun.position.set(-120,250,70)
  for (const light of [ambient,sun]) {
    interior.scene.add(light); interior.lights.push(light)
  }
  let previous = null
  let ring = 3
  interior.setSurfaceViewDistance = value => {
    ring = surfaceViewSpec(value, interior.lowPower).ring
  }
  interior.updateSurface = pose => {
    const x = pose?.x ?? 0, z = pose?.z ?? 0
    const tiles = surfaceTiles(x,z,ring)
    const key = ring+":"+tiles.map(t=>t.i+":"+t.j).join(",")
    if (key === previous) return
    previous = key
    const wanted = new Set(tiles.map(t=>t.i+":"+t.j))
    for(const slot of pool){
      if(!wanted.has(slot.key)){slot.key=null;slot.mesh.visible=false}
    }
    for(const tile of tiles){
      const id=tile.i+":"+tile.j
      if(pool.some(slot=>slot.key===id))continue
      const slot=pool.find(slot=>slot.key===null) || addSlot()
      const data=terrainTileData(tile)
      const geometry=slot.mesh.geometry
      // Keep a fixed allocation per mesh; update existing buffers on reuse.
      for(const [name,array] of [["position",data.positions],["normal",data.normals],["color",data.colors]]){
        const attr=geometry.getAttribute(name)
        if(attr){attr.array.set(array);attr.needsUpdate=true}
        else geometry.setAttribute(name,new T.BufferAttribute(array,3))
      }
      if(!geometry.index)geometry.setIndex(new T.BufferAttribute(data.indices,1))
      geometry.computeBoundingSphere()
      slot.key=id
      slot.mesh.position.set(tile.x,ground,tile.z)
      slot.mesh.visible=true
    }
    // Release unused GPU buffers when the view distance is reduced or the
    // pilot approaches the edge of the verified local terrain.
    for(let i=pool.length-1;i>=0;i--){
      const slot=pool[i]
      if(slot.key!==null)continue
      group.remove(slot.mesh)
      slot.mesh.geometry.dispose()
      pool.splice(i,1)
    }
    let count=0
    // Preserve the existing nearby vegetation budget, independent of terrain range.
    for(const tile of surfaceTiles(x,z))for(const tree of terrainTrees(tile)){
      if(interior.lowPower && count>=1000)break
      const {x,z,h,size,yaw}=tree
      transform.rotation.set(0,yaw,0)
      transform.position.set(x,ground+h+size*.23,z)
      transform.scale.set(size*.28,size*.46,size*.28)
      transform.updateMatrix()
      trunks.setMatrixAt(count,transform.matrix)
      transform.position.set(x,ground+h+size*.63,z)
      transform.scale.set(size*.23,size*.76,size*.23)
      transform.updateMatrix()
      crowns.setMatrixAt(count,transform.matrix)
      count++
    }
    trunks.count=count;crowns.count=count
    trunks.instanceMatrix.needsUpdate=true;crowns.instanceMatrix.needsUpdate=true
  }
  interior.updateSurface({x:0,z:0})
}
