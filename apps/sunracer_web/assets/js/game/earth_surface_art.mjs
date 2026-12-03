// Initial Earth ground slice. A flat 16 km square of local terrain is
// intentionally not a full planet renderer. Reuse a bounded tile pool
// around the pilot; no global Earth allocation or network mesh streaming.
export const SURFACE_ID = "sol:surface:earth:arrival_site"
export const SURFACE_HALF_M = 8000
export const TILE_M = 500
const GRID = SURFACE_HALF_M * 2 / TILE_M
const RING = 3

export function surfaceTiles(x, z) {
  if (!Number.isFinite(x) || !Number.isFinite(z)) return []
  const cell = value => Math.max(0, Math.min(GRID - 1,
    Math.floor((value + SURFACE_HALF_M) / TILE_M)))
  const cx = cell(x), cz = cell(z), tiles = []
  for (let j = Math.max(0, cz - RING); j <= Math.min(GRID - 1, cz + RING); j++) {
    for (let i = Math.max(0, cx - RING); i <= Math.min(GRID - 1, cx + RING); i++) {
      tiles.push({i, j, x: -SURFACE_HALF_M + (i + .5) * TILE_M,
        z: -SURFACE_HALF_M + (j + .5) * TILE_M})
    }
  }
  return tiles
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
  const grass = [0x648b48, 0x688e4b, 0x628748, 0x6b904f].map(c => material(c))
  const concrete = material(0x707b7d)
  const yellow = material(0xffd45b, true)
  const white = material(0xe8f1f2, true)
  const steel = material(0x455a65)
  const blue = material(0x357ea5)
  const ground = -4.75
  const geometry = new T.BoxGeometry(TILE_M, .2, TILE_M)
  interior.geometries.push(geometry)
  const pool = Array.from({length: 49}, () => {
    const mesh = new T.Mesh(geometry, grass[0])
    mesh.visible = false
    group.add(mesh)
    return mesh
  })
  // Shared lower-detail ground beyond the near tiles. The perimeter matches
  // the authoritative walking bounds. Fog hides the distant boundary.
  const box = (w,h,d,m,x,y,z) => {
    const g = new T.BoxGeometry(w,h,d)
    const mesh = new T.Mesh(g,m)
    interior.geometries.push(g); mesh.position.set(x,y,z); group.add(mesh)
    return mesh
  }
  box(16000,.2,16000,grass[0],0,ground-.31,0)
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
  interior.updateSurface = pose => {
    const tiles = surfaceTiles(pose?.x ?? 0, pose?.z ?? 0)
    const key = tiles.map(t=>t.i+":"+t.j).join(",")
    if (key === previous) return
    previous = key
    pool.forEach((mesh, i) => {
      const tile = tiles[i]
      mesh.visible = Boolean(tile)
      if (tile) {
        mesh.position.set(tile.x, ground-.1, tile.z)
        mesh.material = grass[(tile.i*31+tile.j*17)%grass.length]
      }
    })
  }
  interior.updateSurface({x:0,z:0})
}
