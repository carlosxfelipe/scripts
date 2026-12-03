# 🧹 Clear Localhost PWA

A `bash` script with an embedded **Go** HTTP server that completely clears PWA remnants (Service Workers, Cache Storage, IndexedDB, Local/Session Storage, Cookies, and macOS `.app` Web App shortcuts) for any local development address in **Google Chrome** and **Safari**.

---

## 🤔 Why This Is Needed

When developing or testing Progressive Web Apps locally (e.g., on `localhost:3000`, `localhost:8000`, etc.), browsers aggressively persist:

- **Service Workers** that continue intercepting requests even after you stop or switch projects on the same port.
- **Cache Storage & IndexedDB** entries that serve stale assets or old app state.
- **macOS PWA `.app` wrappers** installed in `~/Applications` or `~/Applications/Chrome Apps.localized`.

Because browser storage APIs and the `Clear-Site-Data` HTTP header are **origin-scoped**, clearing them reliably requires serving an HTTP response from the exact same `host:port` origin.

---

## 📋 Prerequisites

- **macOS** (uses `open -a` for Google Chrome / Safari and checks `~/Applications` for `.app` bundles)
- **Go** (`go` available in `PATH`, `/usr/local/go/bin`, or `~/go/bin`)
- **`lsof`** (optional, used to check if the target port is already in use)

On macOS with Homebrew:

```bash
brew install go
```

---

## 🚀 Usage

Make the script executable (once):

```bash
chmod +x clear-localhost-pwa.sh
```

Clear the default address (`http://localhost:3000`):

```bash
./clear-localhost-pwa.sh
```

Clear a different port or address:

```bash
./clear-localhost-pwa.sh 8000
./clear-localhost-pwa.sh :5173
./clear-localhost-pwa.sh 127.0.0.1:8000
./clear-localhost-pwa.sh http://localhost:4200
```

Or use flags / environment variables:

```bash
./clear-localhost-pwa.sh --port 8000
./clear-localhost-pwa.sh --host 127.0.0.1 --port 8000
PORT=8000 ./clear-localhost-pwa.sh
```

Show all options:

```bash
./clear-localhost-pwa.sh --help
```

---

## ⚙️ How It Works

1. **Argument & Address Parsing**
   Defaults to `HOST=localhost` and `PORT=3000`. Accepts a bare port (`8000`, `:8000`), `host:port`, full URL (`http://localhost:8000`), `--host`/`--port` flags, or `HOST`/`PORT` environment variables.

2. **Port Availability Check (`lsof`)**
   Verifies nothing is currently listening on the target port so the temporary cleanup server can bind to it cleanly.

3. **macOS PWA Bundle Cleanup**
   Scans `~/Applications` and `~/Applications/Chrome Apps.localized` for `Info.plist` files referencing `<host>:<port>` and removes matching `.app` bundles.

4. **Temporary Go Cleanup Server**
   Writes a small `main.go` into a temporary directory (cleaned up on exit) and starts an HTTP server on `:<port>`:
   - Sends `Clear-Site-Data: "cache", "cookies", "storage"` and `Cache-Control: no-store, no-cache, must-revalidate` on every response.
   - Serves a self-unregistering Service Worker script if a browser requests a `.js` / `Service-Worker` script.
   - Serves an HTML/JS cleanup page that clears `localStorage`, `sessionStorage`, unregisters all Service Workers, deletes all `Cache Storage` entries, and deletes all `IndexedDB` databases.
   - Automatically opens `http://<host>:<port>` in **Google Chrome** and **Safari** (whichever are installed).
   - Shuts down as soon as all expected browsers POST back to `/_cleanup_done` (or after a 15-second timeout / `Ctrl+C`).
