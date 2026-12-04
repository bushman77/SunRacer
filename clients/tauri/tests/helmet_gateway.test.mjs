import assert from "node:assert/strict"
import test from "node:test"
import {readFileSync} from "node:fs"
const read = path => readFileSync(new URL(path, import.meta.url), "utf8")
const gateway = read("../src-tauri/src/helmet_gateway.rs")
const entry = read("../../../apps/sunracer_web/assets/js/helmet_gateway.js")
const control = read("../../../apps/sunracer_web/assets/js/game/helmet_control.mjs")
const config = JSON.parse(read("../src-tauri/tauri.conf.json"))
test("local gateway packages actual headset code without activating a pilot session", () => {
  assert.match(entry, /import \{HelmetClient\}/)
  assert.match(entry, /HelmetClient\.prototype\.start/)
  assert.doesNotMatch(entry, /new HelmetClient|\.start\(\)|\bfetch\(|\bWebSocket\b/)
  assert.match(read("../scripts/build-native-assets.mjs"), /sunracer_helmet_gateway/)
  assert.match(read("../scripts/stage-client.mjs"), /\["helmet_gateway\.js", "helmet_gateway\.js"\]/)
})
test("gateway has local-only permissions, strict HTTPS routes and an exact asset check", () => {
  const cap = config.app.security.capabilities[0]
  assert.equal(cap.local, true)
  assert.ok(cap.permissions.includes("allow-start-helmet-gateway"))
  assert.ok(cap.permissions.includes("allow-stop-helmet-gateway"))
  assert.match(gateway, /gateway_tls\(&app\)/)
  assert.match(gateway, /parse_request\(s, address\)/)
  assert.match(gateway, /resolver\.iter\(\)\.any/)
  assert.match(gateway, /connect-src 'none'/)
  assert.match(gateway, /timeout\(LIFETIME, serve/)
  assert.match(control, /invoke\("start_helmet_gateway", \{address\}\)/)
  assert.match(control, /invoke\("stop_helmet_gateway"\)/)
})

test("gateway uses bounded owned tasks without requiring Tokio macros", () => {
  assert.match(gateway, /Semaphore::new\(8\)/)
  assert.match(gateway, /JoinSet::new\(\)/)
  assert.match(gateway, /tasks\.try_join_next\(\)/)
  assert.match(gateway, /try_acquire_owned\(\)/)
  assert.doesNotMatch(gateway, /tokio::select!/)
})
