export const DEFAULT_SERVER_URL = "https://spacenova.info"
export const LOCAL_SERVER_URL = "http://127.0.0.1:4000"

const LOOPBACK_HOSTS = new Set(["127.0.0.1", "localhost", "[::1]"])
const LAUNCH_ROUTES = new Set(["/", "/play", "/register", "/forgot-password"])

// Migrate the former public server origins to SpaceNova's HTTPS:443 origin.
export function initialServerOrigin(saved) {
  if (["https://sunracer.ddns.net", "https://sunracer.ddns.net:443", "https://sunracer.ddns.net:4000", DEFAULT_SERVER_URL].includes(saved)) return DEFAULT_SERVER_URL
  if (saved === "http://127.0.0.1") return LOCAL_SERVER_URL
  if (saved === "http://localhost") return "http://localhost:4000"
  return saved || DEFAULT_SERVER_URL
}

// Only accept a server origin. Never carry arbitrary paths, credentials or
// query strings into an authenticated Phoenix browser session.
export function serverOrigin(raw) {
  if (typeof raw !== "string" || raw.trim() === "") {
    throw new Error("Enter a server address.")
  }

  let url
  try {
    url = new URL(raw.trim())
  } catch {
    throw new Error("Enter an absolute HTTP or HTTPS server address.")
  }

  if (!["http:", "https:"].includes(url.protocol)) {
    throw new Error("Only HTTP and HTTPS servers are supported.")
  }
  if (url.username || url.password) {
    throw new Error("Do not include credentials in the server address.")
  }
  if (url.pathname !== "/" || url.search || url.hash) {
    throw new Error("Enter only the server address, without a path, query or fragment.")
  }
  if (url.protocol === "http:") {
    if (!LOOPBACK_HOSTS.has(url.hostname)) {
      throw new Error("Remote multiplayer servers must use HTTPS.")
    }
    if (url.port !== "4000") {
      throw new Error("Local HTTP development requires port 4000.")
    }
  } else if (url.port !== "" && url.port !== "4000") {
    throw new Error("Remote HTTPS must use standard port 443 or direct TLS port 4000.")
  }
  return url.origin
}

export function destinationUrl(raw, route) {
  if (!LAUNCH_ROUTES.has(route)) {
    throw new Error("Unsupported launcher destination.")
  }
  return new URL(route, serverOrigin(raw)).href
}

export function gameUrl(raw) {
  return destinationUrl(raw, "/play")
}

export function registrationUrl(raw) {
  return destinationUrl(raw, "/register")
}

export function homeUrl(raw) {
  return destinationUrl(raw, "/")
}

export function passwordResetUrl(raw) {
  return destinationUrl(raw, "/forgot-password")
}
