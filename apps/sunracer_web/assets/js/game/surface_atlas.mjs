// Local Earth atlas: presentation only, shares the minimap relief raster.
// Coordinates follow Core.World.EarthArrival and StationAttendants.
import {TERRAIN_COVERAGE_HALF_M as HALF} from "./earth_terrain.mjs"

export const SHUTTLE = Object.freeze({x:0,z:0,name:"Earth Shuttle / Return to orbit"})
export const ATLAS_MIN_SPAN=1000
export const ATLAS_MAX_SPAN=HALF*2
const clamp=(v,min,max)=>Math.max(min,Math.min(max,v))
export function shuttleDirection(pose) {
  const dx=SHUTTLE.x-pose.x,dz=SHUTTLE.z-pose.z
  const distance=Math.hypot(dx,dz)
  const bearing=distance===0?null:((Math.atan2(dx,-dz)*180/Math.PI)%360+360)%360
  return {distance,bearing,bearingText:bearing===null?"HERE":String(Math.round(bearing)%360).padStart(3,"0")+"°"}
}
export function atlasView(x,z,span) {
  const s=clamp(Number.isFinite(span)?span:ATLAS_MAX_SPAN,ATLAS_MIN_SPAN,ATLAS_MAX_SPAN)
  // Allow the map to slide under the viewport at every zoom, including
  // full-region zoom. Keep the center within known coverage so the entire
  // region cannot be dragged out of sight; exterior remains blank.
  const center=value=>clamp(Number.isFinite(value)?value:0,-HALF,HALF) || 0
  return {x:center(x),z:center(z),span:s}
}
export function atlasPoint(view,x,z,size) {
  return {x:(.5+(x-view.x)/view.span)*size,y:(.5+(z-view.z)/view.span)*size}
}
export function atlasWorld(view,x,y,size) {
  return {x:view.x+(x/size-.5)*view.span,z:view.z+(y/size-.5)*view.span}
}
export function atlasZoom(view,factor,fx=.5,fy=.5) {
  const span=clamp(view.span*factor,ATLAS_MIN_SPAN,ATLAS_MAX_SPAN)
  return atlasView(view.x+(fx-.5)*(view.span-span),view.z+(fy-.5)*(view.span-span),span)
}
export function atlasPan(view,dx,dy,size) {
  return atlasView(view.x-dx*view.span/size,view.z-dy*view.span/size,view.span)
}
const SIZE=640

export class SurfaceAtlas {
  constructor(root,relief,{onOpen=()=>{},onClose=()=>{}}={}) {
    this.root=root;this.relief=relief;this.onOpen=onOpen;this.onClose=onClose
    this.isOpen=false;this.view=atlasView(0,0,ATLAS_MAX_SPAN)
    const doc=root.ownerDocument
    this.dialog=doc.createElement("dialog")
    this.dialog.setAttribute("aria-label","Earth surface atlas")
    this.dialog.style.cssText="margin:auto;padding:14px;box-sizing:border-box;width:min(96vw,780px);max-height:94vh;overflow:auto;background:#081421;color:#d1fae5;border:1px solid #638e81;border-radius:10px;font:12px monospace"
    const title=doc.createElement("h2")
    title.textContent="EARTH · SURFACE ATLAS"
    title.style.cssText="font:bold 18px monospace;margin:0 0 8px;color:#a7f3d0"
    const bar=doc.createElement("div")
    bar.style.cssText="display:flex;flex-wrap:wrap;gap:6px;margin-bottom:8px"
    const button=(label,fn)=>{
      const b=doc.createElement("button")
      b.type="button";b.textContent=label
      b.style.cssText="border:1px solid #638e81;border-radius:4px;padding:6px 9px;background:#142b32;color:#d1fae5;cursor:pointer"
      b.addEventListener("click",fn);bar.append(b);return b
    }
    this.closeButton=button("Close [Esc]",()=>this.close())
    button("Center on me",()=>{if(this.pose)this.setView(atlasView(this.pose.x,this.pose.z,Math.min(this.view.span,4000)))})
    button("Shuttle",()=>this.setView(atlasView(0,0,Math.min(this.view.span,4000))))
    button("Full region",()=>this.setView(atlasView(0,0,ATLAS_MAX_SPAN)))
    button("+",()=>this.setView(atlasZoom(this.view,.7)))
    button("−",()=>this.setView(atlasZoom(this.view,1/.7)))
    this.canvas=doc.createElement("canvas")
    this.canvas.width=this.canvas.height=SIZE*2
    this.canvas.style.cssText="display:block;width:min(100%,65vh);height:auto;aspect-ratio:1;margin:auto;background:#101827;cursor:grab;touch-action:none;border:1px solid #638e81"
    this.canvas.setAttribute("role","img")
    this.canvas.setAttribute("aria-label","Interactive north-up terrain atlas")
    this.ctx=this.canvas.getContext("2d")
    this.status=doc.createElement("p")
    this.status.style.cssText="margin:8px 0 4px;color:#f5d77a"
    const hint=doc.createElement("p")
    hint.textContent="Drag to pan · Scroll to zoom · White arrow = you · Gold diamond = shuttle · Straight-line bearing, not a safe route. Local terrain coverage only."
    hint.style.cssText="margin:4px 0;color:#9caeb8"
    this.dialog.append(title,bar,this.canvas,this.status,hint);root.append(this.dialog)
    this.dialog.addEventListener("cancel",e=>{e.preventDefault();this.close()})
    this.dialog.addEventListener("close",()=>{if(this.isOpen){this.isOpen=false;this.endDrag();this.onClose()}})
    this.canvas.addEventListener("wheel",e=>{
      if(!this.isOpen)return
      e.preventDefault()
      const rect=this.canvas.getBoundingClientRect()
      this.setView(atlasZoom(this.view,Math.exp(clamp(e.deltaY,-240,240)*.0025),
        clamp((e.clientX-rect.left)/rect.width,0,1),clamp((e.clientY-rect.top)/rect.height,0,1)))
    },{passive:false})
    this.canvas.addEventListener("pointerdown",e=>{
      if(!this.isOpen||e.button!==0||this.drag)return
      e.preventDefault()
      this.drag={id:e.pointerId,x:e.clientX,y:e.clientY}
      this.canvas.style.cursor="grabbing"
      // The native WebKit window may reject pointer capture. Window-level
      // move/release handlers still complete the gesture in that case.
      try {this.canvas.setPointerCapture?.(e.pointerId)} catch {}
    })
    doc.defaultView.addEventListener("pointermove",e=>{
      if(!this.isOpen||!this.drag||this.drag.id!==e.pointerId)return
      if(e.pointerType==="mouse" && !(e.buttons&1)){this.endDrag();return}
      const size=this.canvas.getBoundingClientRect().width
      if(size>0)this.setView(atlasPan(this.view,e.clientX-this.drag.x,e.clientY-this.drag.y,size))
      this.drag.x=e.clientX;this.drag.y=e.clientY
      e.preventDefault()
    },true)
    for(const event of ["pointerup","pointercancel"])
      doc.defaultView.addEventListener(event,e=>{if(this.drag?.id===e.pointerId)this.endDrag()},true)
    this.canvas.addEventListener("lostpointercapture",e=>{if(this.drag?.id===e.pointerId)this.endDrag()})
    doc.defaultView.addEventListener("blur",()=>this.endDrag())
    // Capture before walking/flight shortcuts are registered. Keep keyboard
    // activation and native modal focus behavior; block gameplay keys.
    doc.defaultView.addEventListener("keydown",e=>{
      if(!this.isOpen)return
      if(e.code==="Escape"){e.preventDefault();e.stopImmediatePropagation();this.close();return}
      if(e.code==="Tab"||e.code==="Enter"||e.code==="Space"&&e.target?.closest?.("button")){
        e.stopImmediatePropagation();return
      }
      if(["ArrowLeft","ArrowRight","ArrowUp","ArrowDown"].includes(e.code)){
        const dx=e.code==="ArrowLeft"?60:e.code==="ArrowRight"?-60:0
        const dy=e.code==="ArrowUp"?60:e.code==="ArrowDown"?-60:0
        this.setView(atlasPan(this.view,dx,dy,SIZE))
      }
      e.preventDefault();e.stopImmediatePropagation()
    },true)
    doc.defaultView.addEventListener("keyup",e=>{if(this.isOpen)e.stopImmediatePropagation()},true)
  }
  open(pose) {
    if(this.isOpen||!this.ctx)return
    this.pose=pose;this.view=atlasView(0,0,ATLAS_MAX_SPAN)
    this.dialog.showModal()
    this.isOpen=true;this.onOpen();this.closeButton.focus();this.draw()
  }
  endDrag() {
    const drag=this.drag
    this.drag=null;this.canvas.style.cursor="grab"
    if(drag){try {if(this.canvas.hasPointerCapture?.(drag.id))this.canvas.releasePointerCapture(drag.id)} catch {}}
  }
  close(focus=true) {
    if(!this.isOpen)return
    this.isOpen=false;this.endDrag()
    this.dialog.close()
    if(focus)this.onClose()
  }
  setView(view){this.view=view;this.draw()}
  update(pose,time){
    this.pose=pose
    if(time-(this.lastDraw??-Infinity)>=100){this.lastDraw=time;this.draw()}
  }
  draw() {
    if(!this.isOpen||!this.pose)return
    const c=this.ctx,s=SIZE,v=this.view
    c.setTransform(2,0,0,2,0,0);c.clearRect(0,0,s,s)
    c.fillStyle="#101827";c.fillRect(0,0,s,s)
    const corner=atlasPoint(v,-HALF,-HALF,s),extent=HALF*2*s/v.span
    c.drawImage(this.relief,corner.x,corner.y,extent,extent)
    const step=v.span>=8000?2000:v.span>=3000?1000:250
    // Do not imply mapped terrain outside the actual raster.
    c.save();c.beginPath();c.rect(corner.x,corner.y,extent,extent);c.clip()
    c.strokeStyle="rgba(225,244,235,.22)";c.lineWidth=1
    for(let m=Math.ceil((v.x-v.span/2)/step)*step;m<=v.x+v.span/2;m+=step){
      const p=atlasPoint(v,m,v.z,s)
      c.beginPath();c.moveTo(p.x,0);c.lineTo(p.x,s);c.stroke()
    }
    for(let m=Math.ceil((v.z-v.span/2)/step)*step;m<=v.z+v.span/2;m+=step){
      const p=atlasPoint(v,v.x,m,s)
      c.beginPath();c.moveTo(0,p.y);c.lineTo(s,p.y);c.stroke()
    }
    c.restore()
    c.strokeStyle="#a9c9bc";c.lineWidth=1;c.strokeRect(corner.x,corner.y,extent,extent)
    const home=atlasPoint(v,SHUTTLE.x,SHUTTLE.z,s),self=atlasPoint(v,this.pose.x,this.pose.z,s)
    c.save();c.beginPath();c.rect(0,0,s,s);c.clip()
    c.strokeStyle="#f5d77a";c.setLineDash([6,6]);c.beginPath();c.moveTo(self.x,self.y);c.lineTo(home.x,home.y);c.stroke();c.setLineDash([])
    const label=(p,text,color)=>{
      if(p.x<0||p.x>s||p.y<0||p.y>s)return
      c.font="bold 13px monospace";c.textAlign=p.x>s*.65?"right":"left"
      const x=p.x+(p.x>s*.65?-12:12),y=clamp(p.y-12,16,s-8)
      c.lineWidth=4;c.strokeStyle="#07121c";c.strokeText(text,x,y)
      c.fillStyle=color;c.fillText(text,x,y)
    }
    c.fillStyle="#f5d77a";c.beginPath();c.moveTo(home.x,home.y-8);c.lineTo(home.x+8,home.y);c.lineTo(home.x,home.y+8);c.lineTo(home.x-8,home.y);c.closePath();c.fill()
    label(home,"SHUTTLE / RETURN","#f5d77a")
    c.save();c.translate(self.x,self.y);c.rotate(this.pose.yaw)
    c.fillStyle="#fff";c.strokeStyle="#081421";c.lineWidth=2
    c.beginPath();c.moveTo(0,-12);c.lineTo(8,9);c.lineTo(0,5);c.lineTo(-8,9);c.closePath();c.fill();c.stroke();c.restore()
    label(self,"YOU","#fff");c.restore()
    c.fillStyle="#fff";c.font="bold 14px monospace";c.textAlign="center";c.fillText("N ↑",s/2,20)
    const scale=v.span>=8000?2000:v.span>=3000?1000:250
    c.fillRect(14,s-18,scale*s/v.span,3);c.textAlign="left";c.fillText(scale+" m",14,s-25)
    const info=shuttleDirection(this.pose)
    this.status.textContent="Shuttle: "+(info.distance/1000).toFixed(2)+" km · Bearing "+info.bearingText+" | E "+Math.round(this.pose.x)+" m · N "+Math.round(-this.pose.z)+" m | View "+(v.span/1000).toFixed(1)+" km"
  }
}
