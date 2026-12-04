// Pure decorative geometry derived from commissioned wall boxes. No facade
// part creates a new doorway, window opening, solid prop or gameplay collider.
const prefix = "sol:surface:earth:continental_gateway:"
const styles = {
  [prefix+"shuttle_terminal"]: {shell:0x9bafb7, trim:0x344d60, accent:0x65d9ec, label:"SHUTTLE TERMINAL", front:1, industrial:false},
  [prefix+"freight_depot"]: {shell:0x8b8c80, trim:0x424b50, accent:0xe8b65e, label:"FREIGHT DEPOT / RESTRICTED", front:-1, industrial:true},
  [prefix+"freight_office"]: {shell:0x9ba9a5, trim:0x344a50, accent:0x86d9c6, label:"FREIGHT INSPECTION", front:-1, industrial:false},
}

export function facadeStyle(id) {
  return Object.hasOwn(styles,id) ? styles[id] : null
}

// Trim and opaque glazing-style panels lie flush against the wall faces;
// their maximum extension beyond the physical wall is 0.065 local metres.
export function facadePlan(boxes) {
  const parts = [], signs = []
  const signed = new Set()
  for (const b of [...boxes].sort((a,b)=>Math.abs(a.x)-Math.abs(b.x))) {
    const style = facadeStyle(b.facility_id)
    if (!style || b.kind !== "wall") continue
    const alongX = b.width_m >= b.depth_m
    const span = alongX ? b.width_m : b.depth_m
    const thickness = alongX ? b.depth_m : b.width_m
    if (thickness > 1 || span < 4 || b.height_m < 10) continue
    const panel = (offset, y, width, height, role) => {
      const depth = thickness + .13
      parts.push({
        facility_id:b.facility_id, role,
        x:b.x+(alongX?offset:0), z:b.z+(alongX?0:offset),
        base_m:b.base_m+y-height/2,
        width_m:alongX?width:depth, depth_m:alongX?depth:width,
        height_m:height,
      })
    }
    // Painted plinth and cornice, with segmented cladding between.
    panel(0,1.0,span-.1,1.8,"trim")
    panel(0,b.height_m-1.0,span-.1,1.2,"trim")
    const count = Math.min(7,Math.max(1,Math.floor(span/5)))
    const pitch = span/count
    for (let i=0;i<count;i++) {
      const offset = -span/2+pitch*(i+.5)
      panel(offset,b.height_m*.52,Math.max(1,pitch-.5),b.height_m*.24,
        style.industrial?"industrial":"glazing")
      if(i>0) panel(offset-pitch/2,b.height_m*.51,.12,b.height_m*.73,"trim")
    }
    // One sign per facility, on a pad-facing solid wall segment, above eye
    // level. The label never covers an opening or stands in a walking route.
    if (!alongX && Math.sign(-b.x)===style.front && span>=9 && !signed.has(b.facility_id)) {
      signed.add(b.facility_id)
      signs.push({
        facility_id:b.facility_id, text:style.label, color:style.accent,
        x:b.x+style.front*(thickness/2+.10), z:b.z,
        y:b.base_m+b.height_m*.79,
        width:Math.min(span-1,16), height:2.0,
        yaw:style.front*Math.PI/2,
      })
    }
  }
  return {parts,signs}
}
