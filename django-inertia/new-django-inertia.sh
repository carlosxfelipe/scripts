#!/usr/bin/env bash
# Creates a modern Django + Inertia.js + React + Tailwind CSS full-stack project with UV and Vite.
# Usage: ./new-django-inertia.sh   (Enter accepts the default value in brackets)

set -euo pipefail

ask() { # ask "question" "default" -> echoes reply
  local reply
  read -r -p "$1 [$2]: " reply
  echo "${reply:-$2}"
}

ask_yn() { # ask_yn "question" "Y|N"
  local r
  r=$(ask "$1 (y/n)" "$2")
  case "$(echo "$r" | tr '[:upper:]' '[:lower:]')" in y | yes) return 0 ;; *) return 1 ;; esac
}

command -v uv >/dev/null || {
  echo "❌ Error: 'uv' package manager was not found."
  echo "Install it via: curl -LsSf https://astral.sh/uv/install.sh | sh"
  exit 1
}

AVAILABLE_PMS=()
for pm in npm pnpm bun; do
  if command -v "$pm" >/dev/null 2>&1; then
    AVAILABLE_PMS+=("$pm")
  fi
done

if [[ ${#AVAILABLE_PMS[@]} -eq 0 ]]; then
  echo "❌ Error: No JavaScript package manager ('npm', 'pnpm', or 'bun') was found."
  echo "Install Node.js (https://nodejs.org) or Bun (https://bun.sh) first."
  exit 1
fi

DEFAULT_PM="${AVAILABLE_PMS[0]}"

echo "=== ⚡ New Django + Inertia.js + React + Tailwind Project Setup ==="

while true; do
  NAME=$(ask "Project name" "my_inertia_app")
  NAME=$(echo "$NAME" | tr '-' '_' | tr ' ' '_' | tr '[:upper:]' '[:lower:]')

  if [[ ! "$NAME" =~ ^[a-z_][a-z0-9_]*$ ]]; then
    echo "❌ Invalid project name: '$NAME'. Must be a valid Python identifier (only letters, numbers, and underscores, cannot start with a number)."
    continue
  fi

  # Check against reserved Python keywords using UV (isolated with --no-project)
  IS_KEYWORD=$(uv run --no-project python -c "import keyword, sys; print(keyword.iskeyword(sys.argv[1]))" "$NAME" 2>/dev/null || true)
  if [[ "$IS_KEYWORD" == "True" ]]; then
    echo "❌ '$NAME' is a reserved Python keyword. Please choose another name."
    continue
  fi

  # Fallback check against standard Python keywords if uv run could not execute
  if [[ -z "$IS_KEYWORD" ]]; then
    case "$NAME" in
    and | as | assert | async | await | break | class | continue | def | del | elif | else | except | finally | for | from | global | if | import | in | is | lambda | nonlocal | not | or | pass | raise | return | try | while | with | yield)
      echo "❌ '$NAME' is a reserved Python keyword. Please choose another name."
      continue
      ;;
    esac
  fi

  break
done

while true; do
  DIR=$(ask "Target directory" "$PWD/$NAME")
  if [[ -d "$DIR" ]] && [[ "$(ls -A "$DIR" 2>/dev/null)" ]]; then
    echo "⚠️  Directory '$DIR' already exists and is not empty."
    if ! ask_yn "Use this directory anyway? (Files may be overwritten)" "N"; then
      continue
    fi
  fi
  break
done

DEFAULT_PYTHON="3.14"
PYTHON_VERSION=$(ask "Python version" "$DEFAULT_PYTHON")

if [[ "$PYTHON_VERSION" != "$DEFAULT_PYTHON" ]]; then
  if [[ -z "$(uv python list "$PYTHON_VERSION" 2>/dev/null)" ]]; then
    echo "⚠️  Python version '$PYTHON_VERSION' was not found by UV. Falling back to default: $DEFAULT_PYTHON"
    PYTHON_VERSION="$DEFAULT_PYTHON"
  fi
fi

while true; do
  JS_PM=$(ask "Frontend package manager (${AVAILABLE_PMS[*]})" "$DEFAULT_PM")
  JS_PM=$(echo "$JS_PM" | tr '[:upper:]' '[:lower:]')
  case "$JS_PM" in
  npm | pnpm | bun)
    if ! command -v "$JS_PM" >/dev/null 2>&1; then
      echo "❌ '$JS_PM' is not installed on this system. Available: ${AVAILABLE_PMS[*]}"
      continue
    fi
    break
    ;;
  *)
    echo "❌ Invalid package manager '$JS_PM'. Choose one of: npm, pnpm, bun."
    ;;
  esac
done

USE_TS=N
ask_yn "Use TypeScript (.tsx) for React components?" "Y" && USE_TS=Y

USE_RUFF=N
ask_yn "Install Ruff (fast linter and code formatter by Astral) as dev dependency?" "Y" && USE_RUFF=Y

USE_DJANGO_STUBS=N
ask_yn "Install django-stubs (typing and editor autocomplete) as dev dependency?" "Y" && USE_DJANGO_STUBS=Y

CREATE_SAMPLE_APP=N
ask_yn "Scaffold a sample modular app in 'apps/core' with Inertia pages & shared props?" "Y" && CREATE_SAMPLE_APP=Y

USE_BRAZIL_LOCALE=N
ask_yn "Configure Brazilian Portuguese locale & timezone (pt-br / America/Fortaleza)?" "Y" && USE_BRAZIL_LOCALE=Y

BUILD_FRONTEND=N
ask_yn "Build initial production frontend bundle (vite build)?" "Y" && BUILD_FRONTEND=Y

RUN_MIGRATIONS=N
ask_yn "Run initial database migrations?" "Y" && RUN_MIGRATIONS=Y

INIT_GIT=N
ask_yn "Initialize git repository and initial commit?" "Y" && INIT_GIT=Y

echo
echo "=========================================="
echo "Project:        $NAME"
echo "Directory:      $DIR"
echo "Python:         $PYTHON_VERSION"
echo "JS Manager:     $JS_PM"
echo "TypeScript:     $USE_TS"
echo "Ruff:           $USE_RUFF"
echo "Django Stubs:   $USE_DJANGO_STUBS"
echo "Sample App:     $CREATE_SAMPLE_APP"
echo "Brazil Locale:  $USE_BRAZIL_LOCALE"
echo "Build Frontend: $BUILD_FRONTEND"
echo "Migrations:     $RUN_MIGRATIONS"
echo "Git Init:       $INIT_GIT"
echo "=========================================="
ask_yn "Confirm project creation?" "Y" || {
  echo "Cancelled."
  exit 0
}

mkdir -p "$DIR"
cd "$DIR"

echo
echo "🚀 1. Initializing UV project with Python $PYTHON_VERSION..."
if ! uv init . --python "$PYTHON_VERSION" --name "$NAME" >/dev/null; then
  echo "❌ Failed to initialize UV project in '$DIR'."
  echo "   Make sure the directory does not already contain a conflicting pyproject.toml."
  exit 1
fi

echo "📦 2. Installing Python dependencies..."
uv add django inertia-django django-vite

DEV_DEPS=()
[[ "$USE_RUFF" == "Y" ]] && DEV_DEPS+=("ruff")
[[ "$USE_DJANGO_STUBS" == "Y" ]] && DEV_DEPS+=("django-stubs")

if [[ ${#DEV_DEPS[@]} -gt 0 ]]; then
  echo "🛠️  2.1 Installing Python dev dependencies (${DEV_DEPS[*]})..."
  uv add --dev "${DEV_DEPS[@]}"
fi

echo "🏗️  3. Creating Django project structure..."
uv run django-admin startproject config .

mkdir -p apps templates static frontend/src/pages frontend/src/layouts
touch apps/__init__.py

# Configure static analysis search paths for editors/IDEs (Pyright, Pyrefly, ty)
cat <<'EOF' >>pyproject.toml

# The editor's static analysis doesn't run settings.py, so it can't see
# sys.path.insert(0, BASE_DIR / "apps"). Tell it where apps live.
[tool.pyrefly]
search-path = ["apps"]

[tool.pyright]
extraPaths = ["apps"]

[tool.ty.environment]
extra-paths = ["apps"]
EOF

if [[ "$USE_TS" == "Y" ]]; then
  EXT="tsx"
  VITE_CONFIG="vite.config.ts"
  MAIN_ENTRY="frontend/src/main.tsx"
else
  EXT="jsx"
  VITE_CONFIG="vite.config.js"
  MAIN_ENTRY="frontend/src/main.jsx"
fi

echo "⚛️  4. Setting up Frontend (Vite + React + Inertia.js + Tailwind CSS v4)..."

if [[ "$USE_TS" == "Y" ]]; then
  cat <<EOF >package.json
{
  "name": "$NAME",
  "private": true,
  "version": "0.1.0",
  "type": "module",
  "scripts": {
    "dev": "vite",
    "build": "tsc -b && vite build",
    "typecheck": "tsc --noEmit"
  }
}
EOF
else
  cat <<EOF >package.json
{
  "name": "$NAME",
  "private": true,
  "version": "0.1.0",
  "type": "module",
  "scripts": {
    "dev": "vite",
    "build": "vite build"
  }
}
EOF
fi

JS_DEPS=("react" "react-dom" "@inertiajs/react")
JS_DEV_DEPS=("vite" "@vitejs/plugin-react" "tailwindcss" "@tailwindcss/vite")
if [[ "$USE_TS" == "Y" ]]; then
  JS_DEV_DEPS+=("typescript" "@types/react" "@types/react-dom" "@types/node")
fi

case "$JS_PM" in
npm)
  npm install "${JS_DEPS[@]}"
  npm install -D "${JS_DEV_DEPS[@]}"
  ;;
pnpm)
  pnpm add "${JS_DEPS[@]}"
  pnpm add -D "${JS_DEV_DEPS[@]}"
  ;;
bun)
  bun add "${JS_DEPS[@]}"
  bun add -d "${JS_DEV_DEPS[@]}"
  ;;
esac

cat <<EOF >"$VITE_CONFIG"
import { resolve } from "node:path";
import tailwindcss from "@tailwindcss/vite";
import react from "@vitejs/plugin-react";
import { defineConfig } from "vite";

export default defineConfig({
  base: "/static/dist/",
  plugins: [react(), tailwindcss()],
  resolve: {
    alias: {
      "@": resolve(import.meta.dirname, "frontend/src"),
    },
  },
  build: {
    manifest: "manifest.json",
    outDir: resolve(import.meta.dirname, "static/dist"),
    emptyOutDir: true,
    rollupOptions: {
      input: resolve(import.meta.dirname, "$MAIN_ENTRY"),
    },
  },
  server: {
    host: "localhost",
    port: 5173,
    strictPort: true,
    cors: true,
  },
});
EOF

if [[ "$USE_TS" == "Y" ]]; then
  cat <<'EOF' >tsconfig.json
{
  "compilerOptions": {
    "target": "ES2022",
    "useDefineForClassFields": true,
    "lib": ["ES2022", "DOM", "DOM.Iterable"],
    "module": "ESNext",
    "skipLibCheck": true,
    "moduleResolution": "bundler",
    "allowImportingTsExtensions": true,
    "isolatedModules": true,
    "moduleDetection": "force",
    "noEmit": true,
    "jsx": "react-jsx",
    "strict": true,
    "noUnusedLocals": true,
    "noUnusedParameters": true,
    "noFallthroughCasesInSwitch": true,
    "paths": {
      "@/*": ["./frontend/src/*"]
    }
  },
  "include": ["frontend/src", "vite.config.ts"]
}
EOF

  cat <<'EOF' >frontend/src/vite-env.d.ts
/// <reference types="vite/client" />
EOF
  if [[ "$CREATE_SAMPLE_APP" == "Y" ]]; then
    cat <<'EOF' >>frontend/src/vite-env.d.ts
import "@inertiajs/core";

declare module "@inertiajs/core" {
  export interface InertiaConfig {
    flashDataType: {
      messages?: Array<{
        level: string;
        message: string;
      }>;
    };
    sharedPageProps: {
      app_name?: string;
      auth?: {
        user: {
          id: number;
          username: string;
          email: string;
        } | null;
      };
    };
  }
}
EOF
  fi
fi

cat <<'EOF' >frontend/src/index.css
@import "tailwindcss";
EOF

if [[ "$USE_TS" == "Y" ]]; then
  cat <<'EOF' >frontend/src/main.tsx
import "vite/modulepreload-polyfill";
import "./index.css";

import { createInertiaApp } from "@inertiajs/react";
import type { ComponentType } from "react";
import { createRoot } from "react-dom/client";

type PageModule = {
  default: ComponentType<Record<string, unknown>>;
};

createInertiaApp({
  title: (title) => (title ? `${title} - Django Inertia` : "Django Inertia"),
  http: {
    xsrfCookieName: "csrftoken",
    xsrfHeaderName: "X-CSRFToken",
  },
  resolve: (name) => {
    const pages = import.meta.glob<PageModule>("./pages/**/*.tsx", {
      eager: true,
    });
    const page = pages[`./pages/${name}.tsx`];
    if (!page) {
      throw new Error(`Inertia page not found: ./pages/${name}.tsx`);
    }
    return page.default;
  },
  setup({ el, App, props }) {
    createRoot(el).render(<App {...props} />);
  },
  progress: {
    color: "#6366f1",
  },
});
EOF
else
  cat <<'EOF' >frontend/src/main.jsx
import "vite/modulepreload-polyfill";
import "./index.css";

import { createInertiaApp } from "@inertiajs/react";
import { createRoot } from "react-dom/client";

createInertiaApp({
  title: (title) => (title ? `${title} - Django Inertia` : "Django Inertia"),
  http: {
    xsrfCookieName: "csrftoken",
    xsrfHeaderName: "X-CSRFToken",
  },
  resolve: (name) => {
    const pages = import.meta.glob("./pages/**/*.jsx", { eager: true });
    const page = pages[`./pages/${name}.jsx`];
    if (!page) {
      throw new Error(`Inertia page not found: ./pages/${name}.jsx`);
    }
    return page.default;
  },
  setup({ el, App, props }) {
    createRoot(el).render(<App {...props} />);
  },
  progress: {
    color: "#6366f1",
  },
});
EOF
fi

if [[ "$CREATE_SAMPLE_APP" == "Y" ]]; then
  echo "🧩 5. Scaffolding sample modular app 'core' in apps/..."
  mkdir -p apps/core
  uv run python manage.py startapp core apps/core

  cat <<'EOF' >apps/core/middleware.py
from inertia import share


def inertia_share_middleware(get_response):
    """Share global props lazily with every Inertia response."""

    def middleware(request):
        share(
            request,
            app_name="Django + Inertia",
            auth=lambda: {
                "user": (
                    {
                        "id": request.user.pk,
                        "username": request.user.username,
                        "email": request.user.email,
                    }
                    if request.user.is_authenticated
                    else None
                )
            },
        )
        return get_response(request)

    return middleware
EOF

  cat <<'EOF' >apps/core/views.py
import sys

import django
from django.contrib import messages
from django.shortcuts import redirect
from django.views.decorators.http import require_POST
from inertia import render


def home(request):
    """Render the home Inertia page."""
    return render(
        request,
        "Home",
        props={
            "counter": request.session.get("counter", 0),
            "stack": [
                {"name": "Django", "detail": f"v{django.get_version()} backend"},
                {"name": "Inertia.js", "detail": "SPA protocol without REST boilerplate"},
                {"name": "React", "detail": "Interactive UI components"},
                {"name": "Tailwind CSS v4", "detail": "Utility-first styling via Vite"},
            ],
        },
    )


@require_POST
def increment(request):
    """Increment the session counter and redirect back via Inertia."""
    counter = request.session.get("counter", 0) + 1
    request.session["counter"] = counter
    messages.success(request, f"Counter updated on the server to {counter}.")
    return redirect("core:home")


def about(request):
    """Render the about Inertia page."""
    return render(
        request,
        "About",
        props={
            "python_version": f"{sys.version_info.major}.{sys.version_info.minor}.{sys.version_info.micro}",
            "django_version": django.get_version(),
        },
    )
EOF

  cat <<'EOF' >apps/core/urls.py
from django.urls import path

from core import views

app_name = "core"

urlpatterns = [
    path("", views.home, name="home"),
    path("increment/", views.increment, name="increment"),
    path("about/", views.about, name="about"),
]
EOF

  if [[ "$USE_TS" == "Y" ]]; then
    cat <<'EOF' >frontend/src/layouts/AppLayout.tsx
import { Head, Link, usePage } from "@inertiajs/react";
import type { ReactNode } from "react";

interface AppLayoutProps {
  title: string;
  children: ReactNode;
}

export default function AppLayout({ title, children }: AppLayoutProps) {
  const page = usePage();
  const { app_name, auth } = page.props;
  const flashMessages = page.flash?.messages ?? [];
  const currentUrl = page.url;

  return (
    <div className="min-h-screen bg-slate-950 text-slate-100">
      <Head title={title} />

      <header className="border-b border-slate-800/80 bg-slate-900/70 backdrop-blur">
        <div className="mx-auto flex max-w-5xl items-center justify-between px-6 py-4">
          <Link
            href="/"
            className="flex items-center gap-2 text-lg font-semibold tracking-tight text-white"
          >
            <span className="inline-flex h-8 w-8 items-center justify-center rounded-lg bg-indigo-500/20 text-indigo-400 ring-1 ring-indigo-500/40">
              ⚡
            </span>
            <span>{app_name ?? "Django + Inertia"}</span>
          </Link>

          <nav className="flex items-center gap-6 text-sm font-medium">
            <Link
              href="/"
              className={
                currentUrl === "/"
                  ? "text-indigo-400"
                  : "text-slate-300 transition hover:text-white"
              }
            >
              Home
            </Link>
            <Link
              href="/about/"
              className={
                currentUrl.startsWith("/about")
                  ? "text-indigo-400"
                  : "text-slate-300 transition hover:text-white"
              }
            >
              About
            </Link>
            <a
              href="/admin/"
              className="rounded-md border border-slate-700 px-3 py-1.5 text-slate-300 transition hover:border-slate-500 hover:text-white"
            >
              {auth?.user ? auth.user.username : "Admin"}
            </a>
          </nav>
        </div>
      </header>

      <main className="mx-auto max-w-5xl px-6 py-10">
        {flashMessages.length > 0 && (
          <div className="mb-6 space-y-2">
            {flashMessages.map((flash, index) => (
              <div
                key={`${flash.level}-${index}`}
                className="rounded-xl border border-emerald-500/30 bg-emerald-500/10 px-4 py-3 text-sm text-emerald-300"
              >
                {flash.message}
              </div>
            ))}
          </div>
        )}

        {children}
      </main>
    </div>
  );
}
EOF

    cat <<'EOF' >frontend/src/pages/Home.tsx
import { router } from "@inertiajs/react";
import { useState } from "react";
import AppLayout from "@/layouts/AppLayout";

interface StackItem {
  name: string;
  detail: string;
}

interface HomeProps {
  counter: number;
  stack: StackItem[];
}

export default function Home({ counter, stack }: HomeProps) {
  const [processing, setProcessing] = useState(false);

  const handleIncrement = () => {
    router.post(
      "/increment/",
      {},
      {
        preserveScroll: true,
        onStart: () => setProcessing(true),
        onFinish: () => setProcessing(false),
      },
    );
  };

  return (
    <AppLayout title="Home">
      <section className="space-y-8">
        <div className="rounded-2xl border border-slate-800 bg-gradient-to-br from-slate-900 to-slate-900/50 p-8 shadow-xl">
          <span className="inline-flex items-center rounded-full border border-indigo-500/30 bg-indigo-500/10 px-3 py-1 text-xs font-medium text-indigo-300">
            Full-Stack Monolith Ready
          </span>
          <h1 className="mt-4 text-3xl font-bold tracking-tight text-white sm:text-4xl">
            Django + Inertia.js + React + Tailwind CSS
          </h1>
          <p className="mt-3 max-w-2xl text-base text-slate-300">
            Build modern single-page React applications powered directly by
            Django views, sessions, ORM, and CSRF protection — without writing
            an API client or duplicating routes.
          </p>

          <div className="mt-6 flex flex-wrap items-center gap-4">
            <button
              type="button"
              onClick={handleIncrement}
              disabled={processing}
              className="inline-flex cursor-pointer items-center gap-2 rounded-xl bg-indigo-600 px-5 py-2.5 text-sm font-semibold text-white shadow-sm transition hover:bg-indigo-500 disabled:cursor-not-allowed disabled:opacity-60"
            >
              <span>{processing ? "Updating..." : "Increment Server Counter"}</span>
              <span className="rounded-md bg-indigo-950/60 px-2 py-0.5 font-mono text-xs text-indigo-200">
                {counter}
              </span>
            </button>
          </div>
        </div>

        <div className="grid gap-4 sm:grid-cols-2">
          {stack.map((item) => (
            <div
              key={item.name}
              className="rounded-xl border border-slate-800 bg-slate-900/60 p-5 transition hover:border-slate-700"
            >
              <h2 className="text-base font-semibold text-white">
                {item.name}
              </h2>
              <p className="mt-1 text-sm text-slate-400">{item.detail}</p>
            </div>
          ))}
        </div>
      </section>
    </AppLayout>
  );
}
EOF

    cat <<'EOF' >frontend/src/pages/About.tsx
import { Link } from "@inertiajs/react";
import AppLayout from "@/layouts/AppLayout";

interface AboutProps {
  python_version: string;
  django_version: string;
}

export default function About({ python_version, django_version }: AboutProps) {
  return (
    <AppLayout title="About">
      <div className="rounded-2xl border border-slate-800 bg-slate-900/60 p-8">
        <h1 className="text-2xl font-bold text-white">Architecture Overview</h1>
        <p className="mt-3 text-slate-300">
          This page was navigated using Inertia&apos;s client-side router — no
          full browser reload, while props come straight from{" "}
          <code className="rounded bg-slate-800 px-1.5 py-0.5 text-indigo-300">
            apps/core/views.py
          </code>
          .
        </p>

        <dl className="mt-6 grid gap-4 sm:grid-cols-2">
          <div className="rounded-xl border border-slate-800 bg-slate-950/60 p-4">
            <dt className="text-xs font-medium uppercase tracking-wider text-slate-400">
              Python Runtime
            </dt>
            <dd className="mt-1 font-mono text-lg font-semibold text-white">
              {python_version}
            </dd>
          </div>
          <div className="rounded-xl border border-slate-800 bg-slate-950/60 p-4">
            <dt className="text-xs font-medium uppercase tracking-wider text-slate-400">
              Django Version
            </dt>
            <dd className="mt-1 font-mono text-lg font-semibold text-white">
              {django_version}
            </dd>
          </div>
        </dl>

        <div className="mt-6">
          <Link
            href="/"
            className="inline-flex items-center rounded-lg border border-slate-700 px-4 py-2 text-sm font-medium text-slate-200 transition hover:border-slate-500 hover:text-white"
          >
            ← Back to Home
          </Link>
        </div>
      </div>
    </AppLayout>
  );
}
EOF
  else
    cat <<'EOF' >frontend/src/layouts/AppLayout.jsx
import { Head, Link, usePage } from "@inertiajs/react";

export default function AppLayout({ title, children }) {
  const page = usePage();
  const { app_name, auth } = page.props;
  const flashMessages = page.flash?.messages ?? [];
  const currentUrl = page.url;

  return (
    <div className="min-h-screen bg-slate-950 text-slate-100">
      <Head title={title} />

      <header className="border-b border-slate-800/80 bg-slate-900/70 backdrop-blur">
        <div className="mx-auto flex max-w-5xl items-center justify-between px-6 py-4">
          <Link
            href="/"
            className="flex items-center gap-2 text-lg font-semibold tracking-tight text-white"
          >
            <span className="inline-flex h-8 w-8 items-center justify-center rounded-lg bg-indigo-500/20 text-indigo-400 ring-1 ring-indigo-500/40">
              ⚡
            </span>
            <span>{app_name ?? "Django + Inertia"}</span>
          </Link>

          <nav className="flex items-center gap-6 text-sm font-medium">
            <Link
              href="/"
              className={
                currentUrl === "/"
                  ? "text-indigo-400"
                  : "text-slate-300 transition hover:text-white"
              }
            >
              Home
            </Link>
            <Link
              href="/about/"
              className={
                currentUrl.startsWith("/about")
                  ? "text-indigo-400"
                  : "text-slate-300 transition hover:text-white"
              }
            >
              About
            </Link>
            <a
              href="/admin/"
              className="rounded-md border border-slate-700 px-3 py-1.5 text-slate-300 transition hover:border-slate-500 hover:text-white"
            >
              {auth?.user ? auth.user.username : "Admin"}
            </a>
          </nav>
        </div>
      </header>

      <main className="mx-auto max-w-5xl px-6 py-10">
        {flashMessages.length > 0 && (
          <div className="mb-6 space-y-2">
            {flashMessages.map((flash, index) => (
              <div
                key={`${flash.level}-${index}`}
                className="rounded-xl border border-emerald-500/30 bg-emerald-500/10 px-4 py-3 text-sm text-emerald-300"
              >
                {flash.message}
              </div>
            ))}
          </div>
        )}

        {children}
      </main>
    </div>
  );
}
EOF

    cat <<'EOF' >frontend/src/pages/Home.jsx
import { router } from "@inertiajs/react";
import { useState } from "react";
import AppLayout from "@/layouts/AppLayout";

export default function Home({ counter, stack }) {
  const [processing, setProcessing] = useState(false);

  const handleIncrement = () => {
    router.post(
      "/increment/",
      {},
      {
        preserveScroll: true,
        onStart: () => setProcessing(true),
        onFinish: () => setProcessing(false),
      },
    );
  };

  return (
    <AppLayout title="Home">
      <section className="space-y-8">
        <div className="rounded-2xl border border-slate-800 bg-gradient-to-br from-slate-900 to-slate-900/50 p-8 shadow-xl">
          <span className="inline-flex items-center rounded-full border border-indigo-500/30 bg-indigo-500/10 px-3 py-1 text-xs font-medium text-indigo-300">
            Full-Stack Monolith Ready
          </span>
          <h1 className="mt-4 text-3xl font-bold tracking-tight text-white sm:text-4xl">
            Django + Inertia.js + React + Tailwind CSS
          </h1>
          <p className="mt-3 max-w-2xl text-base text-slate-300">
            Build modern single-page React applications powered directly by
            Django views, sessions, ORM, and CSRF protection — without writing
            an API client or duplicating routes.
          </p>

          <div className="mt-6 flex flex-wrap items-center gap-4">
            <button
              type="button"
              onClick={handleIncrement}
              disabled={processing}
              className="inline-flex cursor-pointer items-center gap-2 rounded-xl bg-indigo-600 px-5 py-2.5 text-sm font-semibold text-white shadow-sm transition hover:bg-indigo-500 disabled:cursor-not-allowed disabled:opacity-60"
            >
              <span>{processing ? "Updating..." : "Increment Server Counter"}</span>
              <span className="rounded-md bg-indigo-950/60 px-2 py-0.5 font-mono text-xs text-indigo-200">
                {counter}
              </span>
            </button>
          </div>
        </div>

        <div className="grid gap-4 sm:grid-cols-2">
          {stack.map((item) => (
            <div
              key={item.name}
              className="rounded-xl border border-slate-800 bg-slate-900/60 p-5 transition hover:border-slate-700"
            >
              <h2 className="text-base font-semibold text-white">
                {item.name}
              </h2>
              <p className="mt-1 text-sm text-slate-400">{item.detail}</p>
            </div>
          ))}
        </div>
      </section>
    </AppLayout>
  );
}
EOF

    cat <<'EOF' >frontend/src/pages/About.jsx
import { Link } from "@inertiajs/react";
import AppLayout from "@/layouts/AppLayout";

export default function About({ python_version, django_version }) {
  return (
    <AppLayout title="About">
      <div className="rounded-2xl border border-slate-800 bg-slate-900/60 p-8">
        <h1 className="text-2xl font-bold text-white">Architecture Overview</h1>
        <p className="mt-3 text-slate-300">
          This page was navigated using Inertia&apos;s client-side router — no
          full browser reload, while props come straight from{" "}
          <code className="rounded bg-slate-800 px-1.5 py-0.5 text-indigo-300">
            apps/core/views.py
          </code>
          .
        </p>

        <dl className="mt-6 grid gap-4 sm:grid-cols-2">
          <div className="rounded-xl border border-slate-800 bg-slate-950/60 p-4">
            <dt className="text-xs font-medium uppercase tracking-wider text-slate-400">
              Python Runtime
            </dt>
            <dd className="mt-1 font-mono text-lg font-semibold text-white">
              {python_version}
            </dd>
          </div>
          <div className="rounded-xl border border-slate-800 bg-slate-950/60 p-4">
            <dt className="text-xs font-medium uppercase tracking-wider text-slate-400">
              Django Version
            </dt>
            <dd className="mt-1 font-mono text-lg font-semibold text-white">
              {django_version}
            </dd>
          </div>
        </dl>

        <div className="mt-6">
          <Link
            href="/"
            className="inline-flex items-center rounded-lg border border-slate-700 px-4 py-2 text-sm font-medium text-slate-200 transition hover:border-slate-500 hover:text-white"
          >
            ← Back to Home
          </Link>
        </div>
      </div>
    </AppLayout>
  );
}
EOF
  fi
else
  touch frontend/src/pages/.gitkeep
fi

echo "⚙️  6. Configuring config/settings.py and templates/base.html..."

HTML_LANG="en"
[[ "$USE_BRAZIL_LOCALE" == "Y" ]] && HTML_LANG="pt-br"

cat <<EOF >templates/base.html
{% load django_vite %}
<!DOCTYPE html>
<html lang="$HTML_LANG">
<head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>Django + Inertia</title>
    {% vite_hmr_client %}
    {% vite_react_refresh %}
    {% vite_asset '$MAIN_ENTRY' %}
</head>
<body class="min-h-screen bg-slate-950 text-slate-100 antialiased">
    {% block inertia %}{% endblock %}
</body>
</html>
EOF

uv run python -c "
from pathlib import Path

settings_file = Path('config/settings.py')
content = settings_file.read_text(encoding='utf-8')
lines = content.splitlines()
new_lines = []

use_core = '$CREATE_SAMPLE_APP' == 'Y'
use_brazil_locale = '$USE_BRAZIL_LOCALE' == 'Y'

for line in lines:
    if line.startswith('ALLOWED_HOSTS = '):
        new_lines.append(\"ALLOWED_HOSTS = ['*']\")
        continue
    if line.startswith('STATIC_URL = '):
        new_lines.append('STATIC_URL = \"/static/\"')
        continue
    if \"'DIRS': [],\" in line:
        new_lines.append(line.replace(\"'DIRS': [],\", \"'DIRS': [BASE_DIR / 'templates'],\"))
        continue
    if use_brazil_locale:
        if line.startswith('LANGUAGE_CODE ='):
            new_lines.append(\"LANGUAGE_CODE = 'pt-br'\")
            continue
        if line.startswith('TIME_ZONE ='):
            new_lines.append(\"TIME_ZONE = 'America/Fortaleza'\")
            continue
        if line.startswith('USE_I18N ='):
            new_lines.append('USE_I18N = True')
            continue
        if line.startswith('USE_TZ ='):
            new_lines.append('USE_TZ = True')
            continue
    new_lines.append(line)
    if 'BASE_DIR = ' in line:
        new_lines.append('')
        new_lines.append('# Add apps directory to Python path for clean modular imports')
        new_lines.append('import sys')
        new_lines.append('sys.path.insert(0, str(BASE_DIR / \"apps\"))')
    elif 'INSTALLED_APPS = [' in line:
        new_lines.append('    \"django_vite\",')
        new_lines.append('    \"inertia\",')
        if use_core:
            new_lines.append('    \"core\",')
    elif 'django.contrib.messages.middleware.MessageMiddleware' in line:
        new_lines.append('    \"inertia.middleware.InertiaMiddleware\",')
        if use_core:
            new_lines.append('    \"core.middleware.inertia_share_middleware\",')

result = '\n'.join(new_lines) + '\n'
result += '''
# Static files & Vite integration
STATIC_ROOT = BASE_DIR / \"staticfiles\"
STATICFILES_DIRS = [BASE_DIR / \"static\"]

# Inertia.js Configuration
INERTIA_LAYOUT = \"base.html\"

# django-vite Configuration (uses Vite dev server when DEBUG=True, manifest.json otherwise)
DJANGO_VITE = {
    \"default\": {
        \"dev_mode\": DEBUG,
        \"static_url_prefix\": \"dist\",
        \"manifest_path\": BASE_DIR / \"static\" / \"dist\" / \"manifest.json\",
    }
}
'''

settings_file.write_text(result, encoding='utf-8')
"

echo "🗺️  7. Wiring routes into config/urls.py..."
if [[ "$CREATE_SAMPLE_APP" == "Y" ]]; then
  cat <<'EOF' >config/urls.py
from django.contrib import admin
from django.urls import include, path

urlpatterns = [
    path("admin/", admin.site.urls),
    path("", include("core.urls")),
]
EOF
else
  cat <<'EOF' >config/urls.py
from django.contrib import admin
from django.urls import path

urlpatterns = [
    path("admin/", admin.site.urls),
]
EOF
fi

echo "📝 8. Creating .gitignore and .env.example..."
cat <<'EOF' >.gitignore
# Python
__pycache__/
*.py[cod]
*$py.class
*.so
.Python
.venv/
env/
venv/
ENV/
build/
dist/
*.egg-info/

# Ruff
.ruff_cache/

# Django
*.log
local_settings.py
db.sqlite3
db.sqlite3-journal
media/
staticfiles/
static/dist/

# Node / Frontend
node_modules/
.vite/
*.tsbuildinfo

# Environment
.env
.env.local

# IDE & OS
.vscode/
.idea/
.DS_Store
Thumbs.db
EOF

cat <<'EOF' >.env.example
DEBUG=True
SECRET_KEY=django-insecure-change-this-in-production
ALLOWED_HOSTS=*
EOF

if [[ "$USE_RUFF" == "Y" ]]; then
  echo "✨ 9. Formatting and linting Python codebase with Ruff..."
  if ! uv run ruff format . || ! uv run ruff check --fix .; then
    echo
    echo "⚠️  Ruff encountered formatting or linting issues that could not be auto-fixed."
    echo "   Execution stopped before build/migrations/git to prevent committing unvalidated code."
    exit 1
  fi
fi

if [[ "$BUILD_FRONTEND" == "Y" ]]; then
  echo "🏗️  10. Building frontend production bundle..."
  case "$JS_PM" in
  npm) npm run build ;;
  pnpm) pnpm run build ;;
  bun) bun run build ;;
  esac
fi

if [[ "$RUN_MIGRATIONS" == "Y" ]]; then
  echo "🗄️  11. Running initial database migrations..."
  uv run python manage.py migrate
fi

if [[ "$INIT_GIT" == "Y" ]]; then
  echo "🌱 12. Initializing Git repository..."
  git init -q
  git add .
  git commit -q -m "Initial commit"
fi

echo
echo "============================================================"
echo "🎉 Project '$NAME' created successfully at:"
echo "   $DIR"
echo "============================================================"
echo
echo "🚀 Quick start (run in two terminals):"
echo "   Terminal 1 (Vite HMR + Tailwind):"
echo "     cd \"$DIR\" && $JS_PM run dev"
echo
echo "   Terminal 2 (Django Server):"
echo "     cd \"$DIR\" && uv run python manage.py runserver"
echo
echo "🌐 Available URLs:"
if [[ "$CREATE_SAMPLE_APP" == "Y" ]]; then
  echo "   🏠 App Home:     http://localhost:8000/"
  echo "   ℹ️  About Page:   http://localhost:8000/about/"
fi
echo "   🛠️  Admin:        http://localhost:8000/admin/"
echo
if [[ "$USE_RUFF" == "Y" ]]; then
  echo "🧹 Code Quality (Ruff):"
  echo "   uv run ruff format .     # Format Python code"
  echo "   uv run ruff check --fix  # Lint and auto-fix Python"
  echo
fi
if [[ "$USE_TS" == "Y" ]]; then
  echo "📘 TypeScript:"
  echo "   $JS_PM run typecheck     # Run tsc --noEmit"
  echo
fi
echo "💡 To create another app inside 'apps/':"
echo "   uv run python manage.py startapp my_app apps/my_app"
echo "   (1. Add 'my_app' to INSTALLED_APPS in config/settings.py)"
echo "   (2. Create views using: from inertia import render)"
echo "   (3. Create React pages in frontend/src/pages/ and wire urls in config/urls.py)"
echo
