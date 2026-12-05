# ⚡ Modern Single-File Setup: nanodjango + Django Ninja + Scalar + UV

This guide and automated script provide a fast, clean single-file API setup using **nanodjango**, **Django Ninja**, **Scalar**, **Django CORS Headers**, and **UV**, powered by **Python 3.14** and **Ruff**.

---

## ⚡ Method 1: Automated Project Creation via Script

An interactive setup script is included in this folder:

```bash
chmod +x new-nanodjango.sh
./new-nanodjango.sh
```

The script prompts for:
- Project name and target directory
- Python version (defaults to `3.14`, with automatic fallback if unrecognized)
- Scalar interactive API docs (`scalar-ninja`) vs default Swagger UI
- CORS (`django-cors-headers`)
- Ruff (linter/formatter), `django-stubs` (type stubs & IDE autocomplete), and `pytest` (integration tests)
- A sample Todo model (`@app.admin`), initial seed (`post_migrate`), and CRUD endpoints (`/todos`) alongside `/health` and `/ping`
- Brazilian Portuguese locale/timezone (`pt-br` / `America/Fortaleza`)
- Helper scripts (`run.sh` with automatic port cleanup and `fmt.sh`)
- Initial migrations and Git initialization

---

## 🛠️ Method 2: Manual Step-by-Step Guide

### 1. Initialize the project with UV and Python 3.14

```bash
uv init my_nanodjango_app --python 3.14
cd my_nanodjango_app
rm -f main.py
```

### 2. Install nanodjango, Scalar, CORS, and Dev Tools

```bash
# Core runtime dependencies
uv add nanodjango scalar-ninja django-cors-headers

# Development tools
uv add --dev ruff django-stubs pytest
```

### 3. Create `app.py`

In `nanodjango`, `app = Django(...)` configures Django's settings dynamically. Because `django-ninja` and `scalar-ninja` read `django.conf.settings` on import, import them **after** instantiating `Django(...)`:

```python
import os
from django.http import HttpResponse
from django.shortcuts import redirect
from nanodjango import Django

app = Django(
    DEBUG=os.getenv("DEBUG", "True").lower() in ("1", "true", "yes"),
    SECRET_KEY=os.getenv("SECRET_KEY", "django-insecure-nanodjango-dev-key"),
    ALLOWED_HOSTS=os.getenv("ALLOWED_HOSTS", "*").split(","),
    EXTRA_APPS=["corsheaders"],
    MIDDLEWARE=lambda m: ["corsheaders.middleware.CorsMiddleware"] + m,
    CORS_ALLOW_ALL_ORIGINS=True,
    LANGUAGE_CODE="pt-br",
    TIME_ZONE="America/Fortaleza",
    USE_I18N=True,
    USE_TZ=True,
    STATICFILES_DIRS=[],
)

from ninja import NinjaAPI  # noqa: E402
from scalar_ninja import Layout, ScalarConfig, ScalarViewer, Theme  # noqa: E402

api = NinjaAPI(
    title="My Nanodjango API",
    version="1.0.0",
    docs=ScalarViewer(
        ScalarConfig(
            title="My Nanodjango API",
            openapi_url="/openapi.json",
            layout=Layout.CLASSIC,
            theme=Theme.DEFAULT,
        )
    ),
)

@api.get("/ping", tags=["System"])
def ping(request):
    return HttpResponse("pong", content_type="text/plain; charset=utf-8")

@app.route("")
def root_redirect(request):
    return redirect("/docs")

app.route("", include=api.urls)

if __name__ == "__main__":
    app.invoke(default="run 0.0.0.0:3000")
```

### 4. Migrations, Run, and Convert

```bash
# Generate and apply migrations (if your script defines Django models)
uv run nanodjango manage app.py makemigrations app
uv run nanodjango manage app.py migrate

# Start development server (auto-migrates and creates an admin superuser on first run)
uv run python app.py

# Or convert to a full multi-file Django project when it grows
uv run nanodjango convert app.py ./exported_site --name=my_site
```
