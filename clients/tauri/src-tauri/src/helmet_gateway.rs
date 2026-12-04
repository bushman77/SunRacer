//! Stage 2: explicitly started, time-limited HTTPS headset asset diagnostic.
//! This is not a game endpoint, authentication bridge or filesystem server.
use crate::sbs_relay_probe::{gateway_tls, parse_request, private_lan};
use std::{net::{Ipv4Addr, IpAddr, SocketAddr}, sync::{Arc, Mutex, OnceLock}, time::Duration};
use tauri::{AppHandle, WebviewWindow};
use tokio::{io::{AsyncReadExt, AsyncWriteExt, AsyncWrite}, net::{TcpListener, TcpStream}, sync::Semaphore, time::timeout};
use tokio_rustls::TlsAcceptor;

const PAGE: &str = include_str!("../../ui/helmet-gateway.html");
const BUNDLE: &str = "helmet_gateway.js";
// Separate from Phoenix's legacy HTTPS headset (4443) and telemetry (4455).
const GATEWAY_PORT: u16 = 4460;
const LIFETIME: Duration = Duration::from_secs(600);
const REQUEST_TIMEOUT: Duration = Duration::from_secs(12);
const MAX_HEADERS: usize = 8192;
static GATEWAY: OnceLock<Mutex<Option<tauri::async_runtime::JoinHandle<()>>>> = OnceLock::new();

fn active() -> &'static Mutex<Option<tauri::async_runtime::JoinHandle<()>>> {
    GATEWAY.get_or_init(|| Mutex::new(None))
}

fn bind_address(value: &str) -> Result<SocketAddr, String> {
    let ip: Ipv4Addr = value.parse().map_err(|_| "Enter a private IPv4 address.")?;
    if !private_lan(ip) || ip.to_string() != value {
        return Err("The gateway requires an explicit private IPv4 address.".into());
    }
    Ok(SocketAddr::from((ip, GATEWAY_PORT)))
}

#[derive(Debug, PartialEq, Eq)]
enum Route { Page, Bundle }

fn route(method: &str, path: &str) -> Option<Route> {
    match (method, path) {
        ("GET", "/helmet") => Some(Route::Page),
        ("GET", "/helmet_gateway.js") => Some(Route::Bundle),
        _ => None,
    }
}

fn bundled_renderer(app: &AppHandle) -> Result<Vec<u8>, String> {
    let resolver = app.asset_resolver();
    // The Tauri CLI may serve frontendDist from its dev server rather than
    // embed it. In debug builds, read ONLY the fixed staged bundle in that
    // case. Never accept an IPC/request-supplied filesystem path.
    let bytes = if let Some(key) = resolver.iter().find_map(|(key, _)| {
        (key.trim_start_matches('/') == BUNDLE).then(|| key.to_string())
    }) {
        resolver.get(key).ok_or("Cannot load packaged headset bundle.")?.bytes
    } else {
        #[cfg(debug_assertions)]
        {
            let path = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
                .join("../dist/ui").join(BUNDLE);
            std::fs::read(path).map_err(|error| format!(
                "Staged headset bundle missing: {error}. Run npm run dev from clients/tauri."
            ))?
        }
        #[cfg(not(debug_assertions))]
        {
            return Err("Packaged headset bundle missing. Rebuild native assets.".into());
        }
    };
    if bytes.is_empty() {
        return Err("Headset bundle is empty.".into());
    }
    // No index.html fallback or arbitrary file serving.
    if bytes.iter().copied().find(|byte| !byte.is_ascii_whitespace()) == Some(b'<') {
        return Err("Headset bundle resolved to HTML instead of JavaScript.".into());
    }
    Ok(bytes)
}

#[tauri::command]
pub async fn start_helmet_gateway(app: AppHandle, window: WebviewWindow, address: String) -> Result<String, String> {
    crate::network::require_local(&window)?;
    let address = bind_address(&address)?;
    let tls = TlsAcceptor::from(gateway_tls(&app)?);
    let bundle = Arc::new(bundled_renderer(&app)?);
    let listener = TcpListener::bind(address).await.map_err(|e| format!("Cannot bind headset gateway: {e}"))?;
    let mut state = active().lock().map_err(|_| "Gateway state locked.")?;
    if state.is_some() {
        return Err("Stop the previous gateway first.".into());
    }
    *state = Some(tauri::async_runtime::spawn(async move {
        let _ = timeout(LIFETIME, serve(listener, tls, bundle, address)).await;
    }));
    Ok(format!("https://{address}/helmet"))
}

#[tauri::command]
pub fn stop_helmet_gateway(window: WebviewWindow) -> Result<(), String> {
    crate::network::require_local(&window)?;
    if let Some(task) = active().lock().map_err(|_| "Gateway state locked.")?.take() {
        task.abort();
    }
    Ok(())
}

async fn serve(listener: TcpListener, tls: TlsAcceptor, bundle: Arc<Vec<u8>>, address: SocketAddr) {
    let permits = Arc::new(Semaphore::new(8));
    // Keep accepted tasks owned by this listener so stop/expiry aborts them.
    let mut tasks = tokio::task::JoinSet::new();
    while let Ok((socket, peer)) = listener.accept().await {
        // Drain completed tasks before accepting another request. The semaphore
        // bounds live tasks; dropping the JoinSet aborts them on stop/expiry.
        // No tokio macros feature or new lockfile dependency is required.
        while tasks.try_join_next().is_some() {}
        if !matches!(peer.ip(), IpAddr::V4(ip) if private_lan(ip)) { continue }
        let Ok(permit) = Arc::clone(&permits).try_acquire_owned() else { continue };
        let tls = tls.clone();
        let bundle = Arc::clone(&bundle);
        tasks.spawn(async move {
            let _permit = permit;
            let _ = timeout(REQUEST_TIMEOUT, serve_one(socket, tls, bundle, address)).await;
        });
    }
}

async fn serve_one(socket: TcpStream, tls: TlsAcceptor, bundle: Arc<Vec<u8>>, address: SocketAddr) -> std::io::Result<()> {
    let mut stream = tls.accept(socket).await?;
    let mut data = Vec::new();
    let mut buffer = [0u8; 1024];
    while !data.windows(4).any(|w| w == b"\r\n\r\n") {
        let n = stream.read(&mut buffer).await?;
        if n == 0 { return Ok(()) }
        data.extend_from_slice(&buffer[..n]);
        if data.len() > MAX_HEADERS {
            return respond(&mut stream, "431 Request Header Fields Too Large", "text/plain", b"Request too large.").await;
        }
    }
    let request = std::str::from_utf8(&data).ok().and_then(|s| parse_request(s, address));
    match request {
        Some((method, path, None)) => match route(method, path) {
            Some(Route::Page) => respond(&mut stream, "200 OK", "text/html; charset=utf-8", PAGE.as_bytes()).await,
            Some(Route::Bundle) => respond(&mut stream, "200 OK", "text/javascript; charset=utf-8", bundle.as_slice()).await,
            None => respond(&mut stream, "404 Not Found", "text/plain", b"Not found.").await,
        },
        _ => respond(&mut stream, "400 Bad Request", "text/plain", b"Invalid request.").await,
    }
}

async fn respond<S: AsyncWrite + Unpin>(stream: &mut S, status: &str, content_type: &str, body: &[u8]) -> std::io::Result<()> {
    let header = format!(
        "HTTP/1.1 {status}\r\nContent-Type: {content_type}\r\nContent-Length: {}\r\n\
         Cache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nX-Content-Type-Options: nosniff\r\n\
         Content-Security-Policy: default-src 'none'; script-src 'self'; style-src 'unsafe-inline'; connect-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'\r\n\
         Connection: close\r\n\r\n", body.len());
    stream.write_all(header.as_bytes()).await?;
    stream.write_all(body).await?;
    stream.shutdown().await
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn private_explicit_bind_only() {
        assert_eq!(bind_address("192.168.0.48").unwrap().to_string(), "192.168.0.48:4460");
        for ip in ["0.0.0.0", "127.0.0.1", "8.8.8.8", "192.168.0.48:4443", "192.168.0.255", "https://192.168.0.48"] {
            assert!(bind_address(ip).is_err(), "{ip}");
        }
    }
    #[test]
    fn exact_read_only_assets_no_fallback() {
        assert_eq!(route("GET", "/helmet"), Some(Route::Page));
        assert_eq!(route("GET", "/helmet_gateway.js"), Some(Route::Bundle));
        for path in ["/", "/index.html", "/game.html", "/helmet?pair=x", "/api/native/login", "/relay/state", "/../helmet", "/%2e%2e/helmet_gateway.js"] {
            assert_eq!(route("GET", path), None, "{path}");
        }
        assert_eq!(route("POST", "/helmet"), None);
    }
}
