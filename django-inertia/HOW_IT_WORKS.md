# ⚡ Modern Full-Stack Setup: Django + Inertia.js + React + Tailwind CSS

This guide and automated script provide a complete, modern full-stack monolith setup using **Django**, **Inertia.js (`inertia-django`)**, **React**, **Tailwind CSS v4**, **Vite (`django-vite`)**, and **UV** powered by **Python 3.14** and **Ruff**.

---

## ⚡ Method 1: Automated Project Creation via Script

An interactive setup script is included in this folder:

```bash
chmod +x new-django-inertia.sh
./new-django-inertia.sh
```

The script prompts for:
- Project name and target directory
- Python version (defaults to `3.14`, with automatic fallback if unrecognized)
- Frontend package manager (`npm`, `pnpm`, or `bun`)
- TypeScript (`.tsx`) or JavaScript (`.jsx`) for React
- Ruff (linter/formatter) and `django-stubs` (type stubs & IDE autocomplete)
- A modular sample app in `apps/core` (with Inertia views, shared props middleware, and sample React + Tailwind pages)
- Brazilian Portuguese locale/timezone (`pt-br` / `America/Fortaleza`)
- Initial frontend production build (`vite build`), database migrations, and Git initialization

---

## 🛠️ Method 2: Manual Step-by-Step Guide

If you prefer running the commands step-by-step in your terminal:

### 1. Initialize the project with UV and Python 3.14

```bash
uv init my_project --python 3.14
cd my_project
```

### 2. Install Django, Inertia, Vite Integration, and Dev Tools

```bash
# Core backend dependencies
uv add django inertia-django django-vite

# Development tools (Linter, Formatter & Type Stubs)
uv add --dev ruff django-stubs
```

### 3. Create the Django project structure

```bash
uv run django-admin startproject config .
mkdir -p apps templates static frontend/src/pages frontend/src/layouts
touch apps/__init__.py
```

### 4. Install Frontend Dependencies (React + Inertia + Tailwind CSS v4 + Vite)

```bash
npm install react react-dom @inertiajs/react
npm install -D vite @vitejs/plugin-react tailwindcss @tailwindcss/vite typescript @types/react @types/react-dom @types/node
```

### 5. Configure `vite.config.ts` and Tailwind CSS v4

Create `vite.config.ts` at the project root:

```ts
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
      input: resolve(import.meta.dirname, "frontend/src/main.tsx"),
    },
  },
  server: {
    host: "localhost",
    port: 5173,
    strictPort: true,
    cors: true,
  },
});
```

Create `frontend/src/index.css`:

```css
@import "tailwindcss";
```

### 6. Configure Inertia Client Entry (`frontend/src/main.tsx`)

Configure `createInertiaApp` with Django's CSRF cookie (`csrftoken`) and header (`X-CSRFToken`):

```tsx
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
});
```

### 7. Create Root HTML Layout (`templates/base.html`)

```html
{% load django_vite %}
<!DOCTYPE html>
<html lang="pt-br">
<head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>Django + Inertia</title>
    {% vite_hmr_client %}
    {% vite_react_refresh %}
    {% vite_asset 'frontend/src/main.tsx' %}
</head>
<body class="min-h-screen bg-slate-950 text-slate-100 antialiased">
    {% block inertia %}{% endblock %}
</body>
</html>
```

### 8. Configure `config/settings.py`

1. Allow direct imports for apps inside `apps/`:

```python
import sys
sys.path.insert(0, str(BASE_DIR / "apps"))
```

2. Register `django_vite`, `inertia`, and your apps in `INSTALLED_APPS`:

```python
INSTALLED_APPS = [
    "django_vite",
    "inertia",
    # Django built-in apps...
    "core",
]
```

3. Add `InertiaMiddleware` after `MessageMiddleware` in `MIDDLEWARE`:

```python
MIDDLEWARE = [
    # ...
    "django.contrib.messages.middleware.MessageMiddleware",
    "inertia.middleware.InertiaMiddleware",
    "core.middleware.inertia_share_middleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
]
```

4. Set template `DIRS`, static files, `INERTIA_LAYOUT`, and `DJANGO_VITE`:

```python
TEMPLATES = [
    {
        "BACKEND": "django.template.backends.django.DjangoTemplates",
        "DIRS": [BASE_DIR / "templates"],
        # ...
    }
]

STATIC_URL = "/static/"
STATIC_ROOT = BASE_DIR / "staticfiles"
STATICFILES_DIRS = [BASE_DIR / "static"]

INERTIA_LAYOUT = "base.html"

DJANGO_VITE = {
    "default": {
        "dev_mode": DEBUG,
        "static_url_prefix": "dist",
        "manifest_path": BASE_DIR / "static" / "dist" / "manifest.json",
    }
}
```

### 9. Run Migrations & Start Development Servers

```bash
uv run python manage.py migrate
```

Open two terminals:

- **Terminal 1 (Vite Dev Server with React Fast Refresh + Tailwind):**
  ```bash
  npm run dev
  ```
- **Terminal 2 (Django Server):**
  ```bash
  uv run python manage.py runserver
  ```

Visit [http://localhost:8000/](http://localhost:8000/).

---

## 🏗️ How to Create New Modular Apps

1. Create a new app inside `apps/`:
   ```bash
   uv run python manage.py startapp dashboard apps/dashboard
   ```
2. Add `'dashboard'` to `INSTALLED_APPS` in `config/settings.py`.
3. Render React pages directly from Django views using `inertia.render`:
   ```python
   from inertia import render

   def index(request):
       return render(request, "Dashboard/Index", props={"stats": {"users": 42}})
   ```
4. Create the matching React page at `frontend/src/pages/Dashboard/Index.tsx`.
5. Include `dashboard.urls` in `config/urls.py`.
