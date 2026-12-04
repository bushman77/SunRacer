import test from "node:test"
import assert from "node:assert/strict"
import {readFileSync} from "node:fs"

test("launcher provides direct recovery before launching or signing in", () => {
  const html = readFileSync(new URL("../ui/index.html", import.meta.url), "utf8")
  const js = readFileSync(new URL("../ui/launcher.mjs", import.meta.url), "utf8")
  assert.match(html, /<button type="button" id="reset-password" class="secondary">Reset password<\/button>/)
  assert.match(js, /resetPassword\.addEventListener\("click", \(\) => navigateTo\(passwordResetUrl\)\)/)
})

test("main launcher never navigates to a remote account page", () => {
  const launcher = readFileSync(new URL("../ui/launcher.mjs", import.meta.url), "utf8")
  const bootstrap = readFileSync(new URL("../ui/native_bootstrap.mjs", import.meta.url), "utf8")
  const main = readFileSync(new URL("../src-tauri/src/main.rs", import.meta.url), "utf8")
  const network = readFileSync(new URL("../src-tauri/src/network.rs", import.meta.url), "utf8")
  const config = JSON.parse(readFileSync(new URL("../src-tauri/tauri.conf.json", import.meta.url), "utf8"))
  assert.match(launcher, /invoke\("open_account_page", \{destination\}\)/)
  assert.doesNotMatch(launcher, /window\.location\.assign\(destination\)/)
  assert.match(bootstrap, /invoke\("open_account_page"/)
  assert.match(main, /on_navigation\(network::bundled_url\)/)
  assert.match(network, /WebviewWindowBuilder::new\(&app, "account", WebviewUrl::External\(url\)\)/)
  assert.deepEqual(config.app.security.capabilities[0].windows, ["main"])
  assert.equal(config.app.security.capabilities[0].remote, undefined)
  assert.ok(config.app.security.capabilities[0].permissions.includes("allow-open-account-page"))
  assert.doesNotMatch(network, /SUNRACER_USE_SOCKS_TUNNEL/)
})
