import {HelmetClient} from "./helmet_client.mjs"
import {pilotBerthedInWorld} from "./green_starbase_interior_state.mjs"
import {localVisualPose} from "./local_visual_pose.mjs"
import {projectGatewayNavigation} from "./helmet_planetary_navigation.mjs"

// Reuse the existing presentation, never its Phoenix connection.
export class LocalGatewayHelmet extends HelmetClient {
  constructor(root) {
    super(root)
    this.credential = null
    this.lastFrameReceivedAt = -Infinity
    this.watchdog = null
    this.sessionEnded = false
  }
  startLocal() {
    this.setupImmersiveControls()
    this.message("Paired. Tap ENTER VR, rotate to landscape, then enter cockpit on the desktop.")
    window.addEventListener("resize", () => {
      this.resize()
      if (this.mode === "combat" && this.immersiveReady && !this.running) this.startRendering()
    })
    window.addEventListener("orientationchange", () => {
      this.headTracking.requestRecenter()
      this.resize()
    })
    document.addEventListener("visibilitychange", () => {
      this.screenWake.onVisibilityChange()
      if (document.hidden) {
        this.running = false
        this.cancelFrame()
      } else if (this.mode === "combat" && this.immersiveReady) this.startRendering()
    })
    window.addEventListener("pagehide", () => this.endLocal("Scan a new QR."), {once:true})
    this.watchdog = setInterval(() => {
      if (this.mode === "combat" && performance.now() - this.lastFrameReceivedAt > 5000) {
        this.setMode("standby")
        this.message("Waiting for fresh desktop telemetry.")
      }
    }, 1000)
  }
  acceptGatewayFrame({map, view}) {
    if (this.sessionEnded) return
    this.lastFrameReceivedAt = performance.now()
    const self = view?.self_id == null ? null : String(view.self_id)
    const own = self && map.entities.find(e => String(e.id) === self)
    if (view?.mode !== "combat" || !own || pilotBerthedInWorld(map, self)) {
      if (this.mode === "combat") this.setMode("standby")
      this.message(view?.mode !== "combat" ? "Waiting for desktop cockpit mode." :
        !own ? "Waiting for own-ship telemetry." : "Station interior not enabled on this flight headset.")
      return
    }
    const snap = this.mode !== "combat" || this.selfId !== self || this.mapId !== map.map_id
    this.selfId = self
    if (snap) this.entities.clear()
    this.mode = "combat"
    this.localRelayActive = true
    // Replace on every frame: departures and absent metadata clear old scenery.
    this.navComputer.solarNavigation = projectGatewayNavigation(view?.navigation)
    this.applyWorld(map, {snap})
    this.localVisualPose = localVisualPose(map, self, performance.now())
    if (this.immersiveReady && !this.running) this.startRendering()
  }
  // Read-only flight: no server-side gaze actions.
  updateHelmetGaze(target, time) {
    const update = this.gaze.update(target === "recenter" ? target : null, time,
      this.running && this.immersiveReady && this.headTracking.ready(time))
    this.view?.updateGazeFeedback(update)
    if (update.activated === "recenter" && this.headTracking.recenter()) this.gaze.reset()
  }
  updateModeIcon() { this.view?.setHelmetModeIcon({visible:false}) }
  updateSurrenderChoice() { this.view?.setHelmetSurrenderChoice({open:false}) }
  updateRespawnPanel() { this.view?.setHelmetDestroyed({destroyed:false}) }
  showWaitingForCockpit() { this.message("Waiting for desktop cockpit mode.") }
  report() {}
  persistCalibration() {}
  endLocal(message) {
    this.sessionEnded = true
    clearInterval(this.watchdog)
    this.watchdog = null
    this.setMode("standby")
    this.headTracking.stop()
    this.screenWake.disable()
    this.message(message)
  }
}
