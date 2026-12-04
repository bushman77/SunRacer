// Package the actual phone client and its renderer dependencies. Do not
// initialize a pilot session or connect to a server in this diagnostic.
import {HelmetClient} from "./game/helmet_client.mjs"

const secure = window.isSecureContext && location.protocol === "https:"
let webgl = false
try {
  const context = document.createElement("canvas").getContext("webgl2")
  webgl = Boolean(context)
  context?.getExtension("WEBGL_lose_context")?.loseContext()
} catch {}
const renderer = typeof HelmetClient === "function" && typeof HelmetClient.prototype.start === "function"
for (const [id, name, passed] of [
  ["secure", "HTTPS secure context", secure],
  ["webgl", "WebGL2", webgl],
  ["renderer", "Headset renderer bundle", renderer],
]) {
  document.getElementById(id).textContent = name + ": " + (passed ? "PASS" : "FAIL")
}
document.getElementById("result").textContent = secure && webgl && renderer
  ? "LOCAL GATEWAY READY — diagnostic passed. Pairing and telemetry not enabled."
  : "LOCAL GATEWAY TEST FAILED — check the items above."
