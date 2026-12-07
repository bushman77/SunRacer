// Offline, developer-only art preview. No sockets or pilot state.
import * as THREE from "./game/vendor/three.module.js"
import {GLTFLoader} from "./game/vendor/loaders/GLTFLoader.js"
import {terrainTileData} from "./game/earth_surface_art.mjs"

const canvas=document.querySelector("#scene")
const status=document.querySelector("#status")
const doorButton=document.querySelector("#doors")
const scene=new THREE.Scene()
scene.background=new THREE.Color(0xa9cfea)
scene.fog=new THREE.FogExp2(0xa9cfea,.0018)
const renderer=new THREE.WebGLRenderer({canvas,antialias:true})
renderer.setPixelRatio(Math.min(devicePixelRatio,1.5))
renderer.outputColorSpace=THREE.SRGBColorSpace
renderer.setClearColor(0xa9cfea)
const camera=new THREE.PerspectiveCamera(65,1,.1,2200)
camera.rotation.order="YXZ"
const keys=new Set(), animations=[]
let yaw=0,pitch=0,drag=false,opened=false
const clock=new THREE.Clock()
const loader=new GLTFLoader()

function aim(x,y,z,tx,ty,tz){
  camera.position.set(x,y,z)
  camera.lookAt(tx,ty,tz)
  yaw=camera.rotation.y;pitch=camera.rotation.x
}
function overview(){aim(85,82,105,-10,0,-12)}
function ground(){aim(0,2.2,28,-5,2,-12)}
overview()
document.querySelector("#overview").onclick=overview
document.querySelector("#walk").onclick=ground
window.addEventListener("keydown",e=>{
  if(["KeyW","KeyA","KeyS","KeyD","KeyQ","KeyE"].includes(e.code)){keys.add(e.code);e.preventDefault()}
})
window.addEventListener("keyup",e=>keys.delete(e.code))
window.addEventListener("blur",()=>{keys.clear();drag=false})
canvas.addEventListener("pointerdown",e=>{drag=true;canvas.setPointerCapture(e.pointerId)})
canvas.addEventListener("pointerup",()=>drag=false)
canvas.addEventListener("pointercancel",()=>drag=false)
canvas.addEventListener("pointermove",e=>{
  if(!drag)return
  yaw-=e.movementX*.003;pitch=THREE.MathUtils.clamp(pitch-e.movementY*.003,-1.52,1.52)
  camera.rotation.set(pitch,yaw,0,"YXZ")
})
canvas.addEventListener("wheel",e=>{
  e.preventDefault()
  camera.translateZ(Math.sign(e.deltaY)*5)
},{passive:false})
doorButton.onclick=()=>{
  opened=!opened
  doorButton.textContent=opened?"Close doors":"Open doors"
  for(const {action} of animations){
    if(opened){action.reset();action.timeScale=1}
    else {action.enabled=true;action.paused=false;action.time=action.getClip().duration;action.timeScale=-1}
    action.play()
  }
}
scene.add(new THREE.HemisphereLight(0xb9dcff,0x456038,2))
const sun=new THREE.DirectionalLight(0xfff1d0,2.7)
sun.position.set(-120,250,70);scene.add(sun)
// The same DEM/procedural terrain geometry as the live Earth surface.
// The surveyed central 140 m square is flat; the preview layout fits inside it.
const material=new THREE.MeshStandardMaterial({vertexColors:true,roughness:1})
for(const x of [-250,250])for(const z of [-250,250]){
  const data=terrainTileData({x,z})
  const geo=new THREE.BufferGeometry()
  for(const [name,array] of [["position",data.positions],["normal",data.normals],["color",data.colors]])
    geo.setAttribute(name,new THREE.BufferAttribute(array,3))
  geo.setIndex(new THREE.BufferAttribute(data.indices,1));geo.computeBoundingSphere()
  const mesh=new THREE.Mesh(geo,material);mesh.position.set(x,0,z);scene.add(mesh)
}
function resize(){
  const w=Math.max(1,canvas.clientWidth),h=Math.max(1,canvas.clientHeight)
  renderer.setSize(w,h,false);camera.aspect=w/h;camera.updateProjectionMatrix()
}
window.addEventListener("resize",resize);resize()
const forward=new THREE.Vector3(),right=new THREE.Vector3(),up=new THREE.Vector3(0,1,0)
const mixers=[]
function tick(){
  const dt=Math.min(clock.getDelta(),.05)
  const speed=12*dt
  forward.set(-Math.sin(yaw),0,-Math.cos(yaw));right.crossVectors(forward,up)
  if(keys.has("KeyW"))camera.position.addScaledVector(forward,speed)
  if(keys.has("KeyS"))camera.position.addScaledVector(forward,-speed)
  if(keys.has("KeyD"))camera.position.addScaledVector(right,speed)
  if(keys.has("KeyA"))camera.position.addScaledVector(right,-speed)
  if(keys.has("KeyQ"))camera.position.y-=speed
  if(keys.has("KeyE"))camera.position.y+=speed
  camera.position.y=Math.max(.6,camera.position.y)
  for(const mixer of mixers)mixer.update(dt)
  renderer.render(scene,camera)
  requestAnimationFrame(tick)
}
tick()
async function load(){
  const base=new URL("./settlement-assets/",location.href)
  const response=await fetch(new URL("manifest.json",base))
  if(!response.ok)throw Error("Local preview pack not staged")
  const data=await response.json()
  const infra=await loader.loadAsync(new URL(data.infrastructure,base).href)
  scene.add(infra.scene)
  let count=0
  for(const b of data.buildings){
    const gltf=await loader.loadAsync(new URL(data.assets[b.building].file,base).href)
    const root=new THREE.Group()
    const [x,y,z]=b.position
    root.position.set(x,z,-y)
    root.rotation.y=THREE.MathUtils.degToRad(b.yaw_deg)
    root.add(gltf.scene);scene.add(root)
    if(gltf.animations.length){
      const mixer=new THREE.AnimationMixer(gltf.scene);mixers.push(mixer)
      for(const clip of gltf.animations){
        const action=mixer.clipAction(clip)
        action.setLoop(THREE.LoopOnce,1);action.clampWhenFinished=true
        animations.push({action})
      }
    }
    status.textContent="Loaded "+(++count)+"/"+data.buildings.length+" buildings"
  }
  doorButton.disabled=!animations.length
  status.textContent=data.buildings.length+" buildings · "+animations.length+" door clips · near models"
}
load().catch(error=>{status.textContent="Preview failed: "+error.message;console.error(error)})
