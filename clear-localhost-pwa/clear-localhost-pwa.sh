#!/usr/bin/env bash
# Clears PWA remnants (Service Workers, Cache Storage, IndexedDB, Local/Session Storage,
# Cookies, and macOS Web App shortcuts) for a local dev address in Google Chrome and Safari.
# Usage: ./clear-localhost-pwa.sh [ADDRESS|PORT]

set -euo pipefail

HOST="${HOST:-localhost}"
PORT="${PORT:-3000}"

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS] [ADDRESS]

Clears PWA remnants (Service Workers, Cache Storage, IndexedDB, Local/Session Storage,
Cookies, and macOS Web App shortcuts) for a local address in Google Chrome and Safari.

Arguments:
  ADDRESS              Port, host:port, or URL (default: localhost:3000)
                       Examples:
                         $(basename "$0")
                         $(basename "$0") 8000
                         $(basename "$0") :5173
                         $(basename "$0") 127.0.0.1:8000
                         $(basename "$0") http://localhost:4200

Options:
  -p, --port PORT      Target port (default: 3000)
  -H, --host HOST      Target host (default: localhost)
  -h, --help           Show this help message and exit

Environment:
  HOST                 Default host (default: localhost)
  PORT                 Default port (default: 3000)
EOF
}

parse_address() {
  local raw="$1"
  # Strip scheme (http:// or https://) and any trailing path
  raw="${raw#http://}"
  raw="${raw#https://}"
  raw="${raw%%/*}"

  if [[ "$raw" =~ ^[0-9]+$ ]]; then
    PORT="$raw"
  elif [[ "$raw" =~ ^:([0-9]+)$ ]]; then
    PORT="${BASH_REMATCH[1]}"
  elif [[ "$raw" =~ ^([^:]+):([0-9]+)$ ]]; then
    HOST="${BASH_REMATCH[1]}"
    PORT="${BASH_REMATCH[2]}"
  elif [[ -n "$raw" ]]; then
    HOST="$raw"
  fi
}

while (($# > 0)); do
  case "$1" in
  -h | --help)
    usage
    exit 0
    ;;
  -p | --port)
    if (($# < 2)); then
      echo "❌ Missing value for $1" >&2
      exit 1
    fi
    PORT="$2"
    shift 2
    ;;
  --port=*)
    PORT="${1#*=}"
    shift
    ;;
  -H | --host)
    if (($# < 2)); then
      echo "❌ Missing value for $1" >&2
      exit 1
    fi
    HOST="$2"
    shift 2
    ;;
  --host=*)
    HOST="${1#*=}"
    shift
    ;;
  -*)
    echo "❌ Unknown option: $1" >&2
    usage >&2
    exit 1
    ;;
  *)
    parse_address "$1"
    shift
    ;;
  esac
done

if ! [[ "$PORT" =~ ^[0-9]+$ ]] || ((PORT < 1 || PORT > 65535)); then
  echo "❌ Invalid port: '$PORT'. Must be an integer between 1 and 65535." >&2
  exit 1
fi

TARGET_ADDR="${HOST}:${PORT}"
TARGET_URL="http://${TARGET_ADDR}"

echo "=== 🧹 Clear PWA Remnants for ${TARGET_URL} ==="
echo

# 1. Check if port is already in use
if command -v lsof >/dev/null 2>&1; then
  if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "❌ Port ${PORT} is already in use:"
    lsof -nP -iTCP:"$PORT" -sTCP:LISTEN
    echo "   Stop the process using port ${PORT} and run this script again."
    exit 1
  fi
fi

# 2. Check for installed macOS PWA .app wrappers pointing to the target address
REMOVED_APPS=0
for apps_dir in "$HOME/Applications" "$HOME/Applications/Chrome Apps.localized"; do
  [[ -d "$apps_dir" ]] || continue
  while IFS= read -r -d '' plist; do
    if grep -q "$TARGET_ADDR" "$plist" 2>/dev/null; then
      app_bundle=$(dirname "$(dirname "$plist")")
      echo "🗑️  Removing installed PWA bundle: $app_bundle"
      rm -rf "$app_bundle"
      REMOVED_APPS=$((REMOVED_APPS + 1))
    fi
  done < <(find "$apps_dir" -maxdepth 3 -name "Info.plist" -print0 2>/dev/null || true)
done

if ((REMOVED_APPS == 0)); then
  echo "✅ No macOS PWA .app bundles found for ${TARGET_ADDR} in ~/Applications."
fi

# 3. Ensure Go is available for the temporary Clear-Site-Data server
for bin_dir in "/usr/local/go/bin" "$HOME/go/bin"; do
  if [[ -d "$bin_dir" ]] && [[ ":$PATH:" != *":$bin_dir:"* ]]; then
    export PATH="$bin_dir:$PATH"
  fi
done

if ! command -v go >/dev/null 2>&1; then
  echo "❌ Go is required to run the temporary cleanup server on ${TARGET_URL}."
  exit 1
fi

HAS_CHROME=0
HAS_SAFARI=0
[[ -d "/Applications/Google Chrome.app" ]] && HAS_CHROME=1
if [[ -d "/Applications/Safari.app" ]] || [[ -d "/System/Applications/Safari.app" ]]; then
  HAS_SAFARI=1
fi

EXPECTED_BROWSERS=$((HAS_CHROME + HAS_SAFARI))
if ((EXPECTED_BROWSERS == 0)); then
  echo "⚠️  Neither Google Chrome nor Safari found in /Applications. Starting server anyway..."
  EXPECTED_BROWSERS=1
fi

TMP_DIR=$(mktemp -d)
cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

cat <<'EOF' >"$TMP_DIR/main.go"
package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"net"
	"net/http"
	"os"
	"os/exec"
	"os/signal"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"
)

const cleanupPage = `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>PWA Cleanup — %s</title>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; max-width: 620px; margin: 48px auto; padding: 0 20px; color: #111; line-height: 1.5; }
    code { background: #f3f4f6; padding: 2px 6px; border-radius: 4px; }
    pre { background: #f3f4f6; padding: 14px; border-radius: 8px; overflow-x: auto; font-size: 13px; }
    .ok { color: #047857; font-weight: 600; }
  </style>
</head>
<body>
  <h1>PWA Cleanup for <code>%s</code></h1>
  <p id="status">Running browser cleanup...</p>
  <pre id="log"></pre>
  <script>
    (async () => {
      const logEl = document.getElementById("log");
      const statusEl = document.getElementById("status");
      const lines = [];
      const add = (msg) => { lines.push(msg); logEl.textContent = lines.join("\n"); };

      add("Clear-Site-Data header received (cache, cookies, storage).");

      try { localStorage.clear(); add("localStorage cleared."); } catch (e) { add("localStorage: " + e.message); }
      try { sessionStorage.clear(); add("sessionStorage cleared."); } catch (e) { add("sessionStorage: " + e.message); }

      if ("serviceWorker" in navigator) {
        try {
          const regs = await navigator.serviceWorker.getRegistrations();
          await Promise.all(regs.map((r) => r.unregister()));
          add("Service Workers unregistered: " + regs.length);
        } catch (e) {
          add("Service Workers: " + e.message);
        }
      } else {
        add("Service Workers: API unavailable.");
      }

      if ("caches" in window) {
        try {
          const keys = await caches.keys();
          await Promise.all(keys.map((k) => caches.delete(k)));
          add("Cache Storage entries deleted: " + keys.length);
        } catch (e) {
          add("Cache Storage: " + e.message);
        }
      }

      if ("indexedDB" in window && typeof indexedDB.databases === "function") {
        try {
          const dbs = await indexedDB.databases();
          await Promise.all(dbs.map((db) => new Promise((resolve) => {
            if (!db.name) return resolve();
            const req = indexedDB.deleteDatabase(db.name);
            req.onsuccess = req.onerror = req.onblocked = () => resolve();
          })));
          add("IndexedDB databases deleted: " + dbs.length);
        } catch (e) {
          add("IndexedDB: " + e.message);
        }
      }

      statusEl.className = "ok";
      statusEl.textContent = "Cleanup complete! You can close this tab now.";

      try {
        await fetch("/_cleanup_done", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ lines }),
        });
      } catch (_) {}
    })();
  </script>
</body>
</html>`

func detectBrowser(ua string) string {
	switch {
	case strings.Contains(ua, "Edg/"):
		return "Edge"
	case strings.Contains(ua, "Chrome/") || strings.Contains(ua, "Chromium/"):
		return "Chrome"
	case strings.Contains(ua, "Safari/"):
		return "Safari"
	default:
		return "Browser"
	}
}

func main() {
	host := strings.TrimSpace(os.Getenv("CLEANUP_HOST"))
	if host == "" {
		host = "localhost"
	}
	port, err := strconv.Atoi(os.Getenv("CLEANUP_PORT"))
	if err != nil || port <= 0 {
		port = 3000
	}
	displayAddr := fmt.Sprintf("%s:%d", host, port)
	targetURL := fmt.Sprintf("http://%s", displayAddr)

	hasChrome := os.Getenv("HAS_CHROME") == "1"
	hasSafari := os.Getenv("HAS_SAFARI") == "1"
	expected := 0
	if hasChrome {
		expected++
	}
	if hasSafari {
		expected++
	}
	if expected == 0 {
		expected = 1
	}

	var mu sync.Mutex
	seen := map[string]bool{}
	allDone := make(chan struct{})
	var closeOnce sync.Once

	mux := http.NewServeMux()
	mux.HandleFunc("POST /_cleanup_done", func(w http.ResponseWriter, r *http.Request) {
		browser := detectBrowser(r.UserAgent())
		var payload struct {
			Lines []string `json:"lines"`
		}
		_ = json.NewDecoder(r.Body).Decode(&payload)

		mu.Lock()
		first := !seen[browser]
		seen[browser] = true
		count := len(seen)
		mu.Unlock()

		if first {
			log.Printf("✅ %s cleaned %s (%s)", browser, targetURL, strings.Join(payload.Lines, " | "))
		}
		w.WriteHeader(http.StatusNoContent)

		if count >= expected {
			closeOnce.Do(func() { close(allDone) })
		}
	})

	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		browser := detectBrowser(r.UserAgent())
		log.Printf("📥 %s %s from %s (%s)", r.Method, r.URL.Path, browser, r.RemoteAddr)
		w.Header().Set("Clear-Site-Data", `"cache", "cookies", "storage"`)
		w.Header().Set("Cache-Control", "no-store, no-cache, must-revalidate")

		if r.Header.Get("Service-Worker") == "script" || strings.HasSuffix(r.URL.Path, ".js") {
			w.Header().Set("Content-Type", "application/javascript; charset=utf-8")
			_, _ = fmt.Fprint(w, `self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (event) => {
  event.waitUntil((async () => {
    try {
      const keys = await caches.keys();
      await Promise.all(keys.map((k) => caches.delete(k)));
    } catch (_) {}
    await self.registration.unregister();
    const clients = await self.clients.matchAll({ type: "window" });
    for (const client of clients) {
      client.navigate(client.url);
    }
  })());
});
`)
			return
		}

		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		_, _ = fmt.Fprintf(w, cleanupPage, displayAddr, displayAddr)
	})

	ln, err := net.Listen("tcp", fmt.Sprintf(":%d", port))
	if err != nil {
		log.Fatalf("❌ Failed to listen on :%d: %v", port, err)
	}

	srv := &http.Server{
		Handler:           mux,
		ReadHeaderTimeout: 5 * time.Second,
	}

	errCh := make(chan error, 1)
	go func() {
		if err := srv.Serve(ln); err != nil && !errors.Is(err, http.ErrServerClosed) {
			errCh <- err
		}
		close(errCh)
	}()

	log.Printf("🌐 Temporary cleanup server listening at %s", targetURL)

	if hasChrome {
		log.Printf("🚀 Opening %s in Google Chrome...", targetURL)
		if out, err := exec.Command("open", "-a", "Google Chrome", targetURL).CombinedOutput(); err != nil {
			log.Printf("⚠️  Could not open Google Chrome automatically: %v (%s)", err, strings.TrimSpace(string(out)))
		}
	}
	if hasSafari {
		log.Printf("🚀 Opening %s in Safari...", targetURL)
		if out, err := exec.Command("open", "-a", "Safari", targetURL).CombinedOutput(); err != nil {
			log.Printf("⚠️  Could not open Safari automatically: %v (%s)", err, strings.TrimSpace(string(out)))
		}
	}

	quit := make(chan os.Signal, 1)
	signal.Notify(quit, syscall.SIGINT, syscall.SIGTERM)
	defer signal.Stop(quit)

	timer := time.NewTimer(15 * time.Second)
	defer timer.Stop()

	select {
	case err := <-errCh:
		if err != nil {
			log.Fatalf("❌ Server error: %v", err)
		}
	case <-allDone:
		log.Printf("🎉 All expected browsers reported cleanup complete!")
		time.Sleep(500 * time.Millisecond)
	case <-timer.C:
		log.Printf("⏱️  Timeout waiting for all browsers; shutting down cleanup server.")
	case <-quit:
		log.Printf("🛑 Interrupted; shutting down cleanup server.")
	}

	ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
	defer cancel()
	_ = srv.Shutdown(ctx)
}
EOF

CLEANUP_HOST="$HOST" CLEANUP_PORT="$PORT" HAS_CHROME="$HAS_CHROME" HAS_SAFARI="$HAS_SAFARI" go run "$TMP_DIR/main.go"
