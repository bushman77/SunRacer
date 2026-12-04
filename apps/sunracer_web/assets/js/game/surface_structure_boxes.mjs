// Public presentation-only boxes. Reject invalid layouts in their entirety;
// never forward arbitrary nested server fields through the local SBS relay.
const numeric = ["x", "z", "base_m", "width_m", "depth_m", "height_m"]
export function surfaceStructureBoxes(input) {
  if (!Array.isArray(input) || input.length > 64) return []
  const result = []
  for (const box of input) {
    if (!box || !["wall", "roof"].includes(box.kind) ||
        !numeric.every(key => Number.isFinite(box[key])) ||
        Math.abs(box.x) > 8000 || Math.abs(box.z) > 8000 ||
        Math.abs(box.base_m) > 100000 ||
        !["width_m", "depth_m", "height_m"].every(key => box[key] > 0 && box[key] <= 200)) return []
    const picked = {kind: box.kind}
    for (const key of numeric) picked[key] = box[key]
    result.push(picked)
  }
  return result
}
