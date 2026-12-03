// Local revision-two terrain contract. Keep in parity with Core.World.EarthTerrain.
export const GRID_STEP = 10
export function terrainVertex(x, z) {
  const t = Math.max(0, Math.min(1, (Math.max(Math.abs(x), Math.abs(z)) - 70) / 330))
  const blend = t*t*(3-2*t)
  const broad = 45 + 35*Math.sin(x/310)*Math.cos(z/380)
  const detail = 8*Math.sin((x+z)/63)+5*Math.cos((x-z)/39)
  const ridge = 220*Math.exp(-Math.pow((z+930+180*Math.sin(x/480))/260,2))
  const hill = 95*Math.exp(-(Math.pow((x-520)/280,2)+Math.pow((z-340)/410,2)))
  return blend*(broad+detail+ridge+hill)
}
export function terrainHeight(x,z) {
  const x0 = Math.floor(x/GRID_STEP)*GRID_STEP, z0 = Math.floor(z/GRID_STEP)*GRID_STEP
  const u = (x-x0)/GRID_STEP, v = (z-z0)/GRID_STEP
  const a = terrainVertex(x0,z0), b = terrainVertex(x0+GRID_STEP,z0)
  const c = terrainVertex(x0,z0+GRID_STEP), d = terrainVertex(x0+GRID_STEP,z0+GRID_STEP)
  return u+v <= 1 ? a+u*(b-a)+v*(c-a) : d+(1-u)*(c-d)+(1-v)*(b-d)
}
// Preserve the original interior model's vertical datum and eye height.
export const terrainOffset = (x,z) => terrainHeight(x,z)
