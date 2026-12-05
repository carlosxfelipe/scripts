#!/usr/bin/env bash
# Creates a modern nanodjango + Django Ninja single-file API project with UV and Python 3.14.
# Usage: ./new-nanodjango.sh   (Enter accepts the default value in brackets)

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

echo "=== ⚡ New nanodjango Single-File API Project Setup ==="

while true; do
  NAME=$(ask "Project name" "my_nanodjango_app")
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

USE_SCALAR=N
ask_yn "Use Scalar for interactive API docs (modern Swagger alternative)?" "Y" && USE_SCALAR=Y

USE_CORS=N
ask_yn "Configure django-cors-headers (recommended for Web/Mobile APIs)?" "Y" && USE_CORS=Y

USE_RUFF=N
ask_yn "Install Ruff (fast linter and code formatter by Astral) as dev dependency?" "Y" && USE_RUFF=Y

USE_DJANGO_STUBS=N
ask_yn "Install django-stubs (typing and editor autocomplete) as dev dependency?" "Y" && USE_DJANGO_STUBS=Y

USE_PYTEST=N
ask_yn "Install pytest and scaffold integration tests in 'tests/'?" "Y" && USE_PYTEST=Y

CREATE_SAMPLE_APP=N
ask_yn "Scaffold a sample Todo model, Admin & CRUD API endpoints?" "Y" && CREATE_SAMPLE_APP=Y

USE_BRAZIL_LOCALE=N
ask_yn "Configure Brazilian Portuguese locale & timezone (pt-br / America/Fortaleza)?" "Y" && USE_BRAZIL_LOCALE=Y

CREATE_SCRIPTS=N
ask_yn "Create helper scripts (run.sh with port cleanup and fmt.sh)?" "Y" && CREATE_SCRIPTS=Y

RUN_MIGRATIONS=N
ask_yn "Run initial database migrations?" "Y" && RUN_MIGRATIONS=Y

INIT_GIT=N
ask_yn "Initialize git repository and initial commit?" "Y" && INIT_GIT=Y

echo
echo "=========================================="
echo "Project:        $NAME"
echo "Directory:      $DIR"
echo "Python:         $PYTHON_VERSION"
echo "Scalar Docs:    $USE_SCALAR"
echo "CORS:           $USE_CORS"
echo "Ruff:           $USE_RUFF"
echo "Django Stubs:   $USE_DJANGO_STUBS"
echo "Pytest:         $USE_PYTEST"
echo "Sample Todos:   $CREATE_SAMPLE_APP"
echo "Brazil Locale:  $USE_BRAZIL_LOCALE"
echo "Helper Scripts: $CREATE_SCRIPTS"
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
rm -f main.py

echo "📦 2. Installing dependencies..."
DEPS=("nanodjango")
[[ "$USE_SCALAR" == "Y" ]] && DEPS+=("scalar-ninja")
[[ "$USE_CORS" == "Y" ]] && DEPS+=("django-cors-headers")

uv add "${DEPS[@]}"

DEV_DEPS=()
[[ "$USE_RUFF" == "Y" ]] && DEV_DEPS+=("ruff")
[[ "$USE_DJANGO_STUBS" == "Y" ]] && DEV_DEPS+=("django-stubs")
[[ "$USE_PYTEST" == "Y" ]] && DEV_DEPS+=("pytest")

if [[ ${#DEV_DEPS[@]} -gt 0 ]]; then
  echo "🛠️  2.1 Installing dev dependencies (${DEV_DEPS[*]})..."
  uv add --dev "${DEV_DEPS[@]}"
fi

if [[ "$USE_RUFF" == "Y" ]]; then
  cat <<'EOF' >>pyproject.toml

[tool.ruff]
line-length = 88
target-version = "py314"

[tool.ruff.lint]
select = ["E", "F", "I", "UP"]
EOF
fi

if [[ "$USE_PYTEST" == "Y" ]]; then
  cat <<'EOF' >>pyproject.toml

[tool.pytest.ini_options]
testpaths = ["tests"]
pythonpath = ["."]
EOF
fi

echo "🏗️  3. Generating single-file nanodjango app (app.py)..."
uv run python -c "
from pathlib import Path

name = '$NAME'
use_scalar = '$USE_SCALAR' == 'Y'
use_cors = '$USE_CORS' == 'Y'
create_sample = '$CREATE_SAMPLE_APP' == 'Y'
use_brazil = '$USE_BRAZIL_LOCALE' == 'Y'

lines = [
    f'\"\"\"Single-file nanodjango API project ({name}).\"\"\"',
    '',
    'from __future__ import annotations',
    '',
    'import os',
    'import platform',
    'import time',
]

if create_sample:
    lines.append('from enum import StrEnum')

lines.extend(['', 'from django.http import HttpResponse', 'from django.shortcuts import redirect'])

if create_sample:
    lines.extend([
        'from django.db import connection, models',
        'from django.db.models.signals import post_migrate',
        'from django.dispatch import receiver',
    ])

lines.extend([
    'from nanodjango import Django',
    '',
    'STARTED_AT = time.monotonic()',
    '',
    'app = Django(',
    '    DEBUG=os.getenv(\"DEBUG\", \"True\").lower() in (\"1\", \"true\", \"yes\"),',
    '    SECRET_KEY=os.getenv(\"SECRET_KEY\", \"django-insecure-nanodjango-dev-key\"),',
    '    ALLOWED_HOSTS=os.getenv(\"ALLOWED_HOSTS\", \"*\").split(\",\"),',
])

if use_cors:
    lines.extend([
        '    EXTRA_APPS=[\"corsheaders\"],',
        '    MIDDLEWARE=lambda m: [\"corsheaders.middleware.CorsMiddleware\"] + m,',
        '    CORS_ALLOW_ALL_ORIGINS=True,',
    ])

if use_brazil:
    lines.extend([
        '    LANGUAGE_CODE=\"pt-br\",',
        '    TIME_ZONE=\"America/Fortaleza\",',
        '    USE_I18N=True,',
        '    USE_TZ=True,',
    ])

lines.extend([
    '    STATICFILES_DIRS=[],',
    ')',
    '',
    '# Django Ninja and Scalar read Django settings on import, so they must be',
    '# imported after \`app = Django(...)\` configures settings.',
])

if create_sample:
    lines.extend([
        'from ninja import NinjaAPI, Path, Query, Schema, Status  # noqa: E402',
        'from pydantic import ConfigDict, Field  # noqa: E402',
    ])
else:
    lines.extend([
        'from ninja import NinjaAPI, Schema  # noqa: E402',
        'from pydantic import Field  # noqa: E402',
    ])

if use_scalar:
    lines.append('from scalar_ninja import Layout, ScalarConfig, ScalarViewer, Theme  # noqa: E402')

lines.append('')

if create_sample:
    lines.extend([
        '',
        'class Priority(models.TextChoices):',
        '    \"\"\"Allowed priority choices stored in SQLite.\"\"\"',
        '',
        '    LOW = \"low\", \"Low\"',
        '    NORMAL = \"normal\", \"Normal\"',
        '    HIGH = \"high\", \"High\"',
        '',
        '',
        '@app.admin(',
        '    list_display=(\"id\", \"title\", \"priority\", \"done\"),',
        '    list_filter=(\"priority\", \"done\"),',
        '    search_fields=(\"title\",),',
        ')',
        'class Todo(models.Model):',
        '    \"\"\"Todo item persisted via Django ORM and exposed in Django Admin.\"\"\"',
        '',
        '    title = models.CharField(max_length=255)',
        '    priority = models.CharField(',
        '        max_length=10,',
        '        choices=Priority.choices,',
        '        default=Priority.NORMAL,',
        '    )',
        '    done = models.BooleanField(default=False)',
        '',
        '    class Meta:',
        '        ordering = [\"id\"]',
        '',
        '    def __str__(self) -> str:',
        '        return self.title',
        '',
        '',
        'SEED_TODOS = (',
        '    {\"title\": \"Update README badges\", \"priority\": Priority.LOW, \"done\": True},',
        '    {\"title\": \"Review pull requests\", \"priority\": Priority.NORMAL, \"done\": False},',
        '    {\"title\": \"Deploy release v2.0\", \"priority\": Priority.HIGH, \"done\": False},',
        ')',
        '',
        '',
        '@receiver(post_migrate)',
        'def seed_initial_todos(sender, **kwargs) -> None:',
        '    \"\"\"Populate initial sample todos once after migrations run.\"\"\"',
        '    if sender.name != \"django.contrib.contenttypes\":',
        '        return',
        '    if (',
        '        Todo._meta.db_table in connection.introspection.table_names()',
        '        and not Todo.objects.exists()',
        '    ):',
        '        Todo.objects.bulk_create([Todo(**item) for item in SEED_TODOS])',
        '',
        '',
        'class PriorityLevel(StrEnum):',
        '    \"\"\"OpenAPI enum for todo priority values.\"\"\"',
        '',
        '    LOW = \"low\"',
        '    NORMAL = \"normal\"',
        '    HIGH = \"high\"',
        '',
        '',
        'class TodoFilter(Schema):',
        '    \"\"\"Optional query filters for listing todos.\"\"\"',
        '',
        '    done: bool | None = Field(default=None, description=\"Filter by completion status\")',
        '    priority: PriorityLevel | None = Field(',
        '        default=None,',
        '        description=\"Filter by task priority\",',
        '    )',
        '',
        '',
        'class CreateTodoIn(Schema):',
        '    \"\"\"Payload for creating a new todo item.\"\"\"',
        '',
        '    model_config = ConfigDict(extra=\"forbid\")',
        '',
        '    title: str = Field(',
        '        ...,',
        '        min_length=3,',
        '        description=\"Task title\",',
        '        examples=[\"Review pull requests\"],',
        '    )',
        '    priority: PriorityLevel = Field(',
        '        default=PriorityLevel.NORMAL,',
        '        description=\"Task priority\",',
        '        examples=[\"high\"],',
        '    )',
        '',
        '',
        'class UpdateTodoIn(Schema):',
        '    \"\"\"Payload for fully replacing an existing todo item (PUT).\"\"\"',
        '',
        '    model_config = ConfigDict(extra=\"forbid\")',
        '',
        '    title: str = Field(',
        '        ...,',
        '        min_length=3,',
        '        description=\"Task title\",',
        '        examples=[\"Review pull requests\"],',
        '    )',
        '    priority: PriorityLevel = Field(',
        '        ...,',
        '        description=\"Task priority\",',
        '        examples=[\"high\"],',
        '    )',
        '    done: bool = Field(',
        '        ...,',
        '        description=\"Completion status\",',
        '        examples=[True],',
        '    )',
        '',
        '',
        'class PatchTodoIn(Schema):',
        '    \"\"\"Payload for partially updating an existing todo item (PATCH).\"\"\"',
        '',
        '    model_config = ConfigDict(extra=\"forbid\")',
        '',
        '    title: str | None = Field(',
        '        default=None,',
        '        min_length=3,',
        '        description=\"Updated task title\",',
        '        examples=[\"Deploy release v2.1\"],',
        '    )',
        '    priority: PriorityLevel | None = Field(',
        '        default=None,',
        '        description=\"Updated task priority\",',
        '        examples=[\"high\"],',
        '    )',
        '    done: bool | None = Field(',
        '        default=None,',
        '        description=\"Updated completion status\",',
        '        examples=[True],',
        '    )',
        '',
        '',
        'class TodoOut(Schema):',
        '    \"\"\"Serialized todo response.\"\"\"',
        '',
        '    id: int = Field(..., description=\"Todo ID\", examples=[1])',
        '    title: str = Field(..., description=\"Task title\", examples=[\"Review pull requests\"])',
        '    priority: PriorityLevel = Field(',
        '        ...,',
        '        description=\"Task priority\",',
        '        examples=[\"normal\"],',
        '    )',
        '    done: bool = Field(..., description=\"Completion status\", examples=[False])',
        '',
        '',
        'class ErrorOut(Schema):',
        '    \"\"\"Standard JSON error payload.\"\"\"',
        '',
        '    error: str',
        '    status: int',
        '',
        '',
        'def _not_found(message: str = \"Todo not found\") -> Status[dict[str, object]]:',
        '    return Status(404, {\"error\": message, \"status\": 404})',
        '',
        '',
        'def _get_todo_or_none(todo_id: int) -> Todo | None:',
        '    return Todo.objects.filter(id=todo_id).first()',
    ])

lines.extend([
    '',
    '',
    'class HealthStatusOut(Schema):',
    '    \"\"\"Service liveness and runtime metadata.\"\"\"',
    '',
    '    status: str = Field(..., description=\"Service health state\", examples=[\"ok\"])',
    '    uptimeSeconds: int = Field(',
    '        ...,',
    '        description=\"Process uptime in seconds\",',
    '        examples=[42],',
    '    )',
    '    pythonVersion: str = Field(',
    '        ...,',
    '        description=\"Python runtime version\",',
    '        examples=[\"3.14.3\"],',
    '    )',
    '',
    '',
    'api = NinjaAPI(',
    f'    title=\"{name}\",',
    '    version=\"1.0.0\",',
    '    description=\"Single-file API built with nanodjango and Django Ninja.\",',
])

if use_scalar:
    lines.extend([
        '    docs=ScalarViewer(',
        '        ScalarConfig(',
        f'            title=\"{name}\",',
        '            openapi_url=\"/openapi.json\",',
        '            layout=Layout.CLASSIC,',
        '            theme=Theme.DEFAULT,',
        '        )',
        '    ),',
    ])

lines.append(')')

if create_sample:
    lines.extend([
        '',
        '',
        '@api.get(',
        '    \"/todos\",',
        '    response=list[TodoOut],',
        '    tags=[\"Todos\"],',
        '    summary=\"List all todos\",',
        '    description=(',
        '        \"Returns all todo items in the store, with optional filtering by \"',
        '        \"completion status and priority.\"',
        '    ),',
        ')',
        'def list_todos(request, filters: Query[TodoFilter]):',
        '    qs = Todo.objects.all()',
        '    if filters.done is not None:',
        '        qs = qs.filter(done=filters.done)',
        '    if filters.priority is not None:',
        '        qs = qs.filter(priority=filters.priority.value)',
        '    return qs',
        '',
        '',
        '@api.get(',
        '    \"/todos/{todo_id}\",',
        '    response={200: TodoOut, 404: ErrorOut},',
        '    tags=[\"Todos\"],',
        '    summary=\"Get todo by ID\",',
        '    description=\"Retrieves a single todo item by its unique identifier.\",',
        ')',
        'def get_todo(request, todo_id: int = Path(..., ge=1, description=\"Todo identifier\")):',
        '    todo = _get_todo_or_none(todo_id)',
        '    if todo is None:',
        '        return _not_found()',
        '    return Status(200, todo)',
        '',
        '',
        '@api.post(',
        '    \"/todos\",',
        '    response={201: TodoOut},',
        '    tags=[\"Todos\"],',
        '    summary=\"Create a new todo\",',
        '    description=\"Validates the input payload and creates a new todo item.\",',
        ')',
        'def create_todo(request, payload: CreateTodoIn):',
        '    todo = Todo.objects.create(',
        '        title=payload.title,',
        '        priority=payload.priority.value,',
        '        done=False,',
        '    )',
        '    return Status(201, todo)',
        '',
        '',
        '@api.put(',
        '    \"/todos/{todo_id}\",',
        '    response={200: TodoOut, 404: ErrorOut},',
        '    tags=[\"Todos\"],',
        '    summary=\"Replace a todo\",',
        '    description=\"Validates the full payload and replaces an existing todo item.\",',
        ')',
        'def update_todo(',
        '    request,',
        '    payload: UpdateTodoIn,',
        '    todo_id: int = Path(..., ge=1, description=\"Todo identifier\"),',
        '):',
        '    todo = _get_todo_or_none(todo_id)',
        '    if todo is None:',
        '        return _not_found()',
        '    todo.title = payload.title',
        '    todo.priority = payload.priority.value',
        '    todo.done = payload.done',
        '    todo.save()',
        '    return Status(200, todo)',
        '',
        '',
        '@api.patch(',
        '    \"/todos/{todo_id}\",',
        '    response={200: TodoOut, 404: ErrorOut},',
        '    tags=[\"Todos\"],',
        '    summary=\"Partially update a todo\",',
        '    description=\"Updates only the provided fields of an existing todo item.\",',
        ')',
        'def patch_todo(',
        '    request,',
        '    payload: PatchTodoIn,',
        '    todo_id: int = Path(..., ge=1, description=\"Todo identifier\"),',
        '):',
        '    todo = _get_todo_or_none(todo_id)',
        '    if todo is None:',
        '        return _not_found()',
        '',
        '    updates = payload.model_dump(exclude_unset=True)',
        '    for field, value in updates.items():',
        '        if value is None:',
        '            continue',
        '        if isinstance(value, StrEnum):',
        '            value = value.value',
        '        setattr(todo, field, value)',
        '',
        '    if updates:',
        '        todo.save()',
        '    return Status(200, todo)',
        '',
        '',
        '@api.delete(',
        '    \"/todos/{todo_id}\",',
        '    response={204: None, 404: ErrorOut},',
        '    tags=[\"Todos\"],',
        '    summary=\"Delete a todo\",',
        '    description=\"Deletes an existing todo item by its unique identifier.\",',
        ')',
        'def delete_todo(request, todo_id: int = Path(..., ge=1, description=\"Todo identifier\")):',
        '    todo = _get_todo_or_none(todo_id)',
        '    if todo is None:',
        '        return _not_found()',
        '    todo.delete()',
        '    return Status(204, None)',
    ])

lines.extend([
    '',
    '',
    '@api.get(',
    '    \"/health\",',
    '    response=HealthStatusOut,',
    '    tags=[\"System\"],',
    '    summary=\"Service health check\",',
    '    description=\"Returns service liveness and runtime uptime.\",',
    ')',
    'def health_check(request):',
    '    return {',
    '        \"status\": \"ok\",',
    '        \"uptimeSeconds\": int(time.monotonic() - STARTED_AT),',
    '        \"pythonVersion\": platform.python_version(),',
    '    }',
    '',
    '',
    '@api.get(',
    '    \"/ping\",',
    '    response={200: str},',
    '    tags=[\"System\"],',
    '    summary=\"Ping endpoint\",',
    '    description=\"Plain-text pong response exposed in OpenAPI docs.\",',
    ')',
    'def ping(request):',
    '    return HttpResponse(\"pong\", content_type=\"text/plain; charset=utf-8\")',
    '',
    '',
    '@app.route(\"\")',
    'def root_redirect(request):',
    '    \"\"\"Redirect root URL to interactive API documentation.\"\"\"',
    '    return redirect(\"/docs\")',
    '',
    '',
    'app.route(\"\", include=api.urls)',
    '',
    '',
    'if __name__ == \"__main__\":',
    '    app.invoke(default=\"run 0.0.0.0:3000\")',
])

Path('app.py').write_text('\n'.join(lines) + '\n', encoding='utf-8')
"

if [[ "$USE_PYTEST" == "Y" ]]; then
  echo "🧪 4. Scaffolding tests/test_api.py..."
  mkdir -p tests
  uv run python -c "
from pathlib import Path

name = '$NAME'
use_scalar = '$USE_SCALAR' == 'Y'
create_sample = '$CREATE_SAMPLE_APP' == 'Y'

lines = [
    '\"\"\"Integration tests for the nanodjango API.\"\"\"',
    '',
    'from __future__ import annotations',
    '',
]

if create_sample:
    lines.append('import json')
    lines.append('')

lines.extend([
    'import pytest',
    'from django.test import Client',
    'from django.test.utils import (',
    '    setup_databases,',
    '    setup_test_environment,',
    '    teardown_databases,',
    '    teardown_test_environment,',
    ')',
    '',
    'import app as nanodjango_app',
    '',
    '',
    '@pytest.fixture(scope=\"module\", autouse=True)',
    'def django_test_db():',
    '    \"\"\"Prepare nanodjango URLs and an isolated in-memory SQLite test database.\"\"\"',
    '    nanodjango_app.app._prepare(is_prod=False)',
    '    setup_test_environment()',
    '    old_config = setup_databases(verbosity=0, interactive=False)',
    '    try:',
    '        yield',
    '    finally:',
    '        teardown_databases(old_config, verbosity=0)',
    '        teardown_test_environment()',
    '',
    '',
    '@pytest.fixture()',
    'def client() -> Client:',
    '    return Client()',
    '',
    '',
    'def test_root_redirects_to_docs(client: Client):',
    '    resp = client.get(\"/\")',
    '    assert resp.status_code == 302',
    '    assert resp[\"Location\"] == \"/docs\"',
    '',
    '',
    'def test_docs_and_openapi(client: Client):',
    '    docs_resp = client.get(\"/docs\")',
    '    assert docs_resp.status_code == 200',
])

if use_scalar:
    lines.extend([
        '    body = docs_resp.content.decode(\"utf-8\")',
        '    assert \"Scalar.createApiReference\" in body',
        '    assert \"/openapi.json\" in body',
    ])

lines.extend([
    '',
    '    openapi_resp = client.get(\"/openapi.json\")',
    '    assert openapi_resp.status_code == 200',
    '    spec = openapi_resp.json()',
    f'    assert spec[\"info\"][\"title\"] == \"{name}\"',
    '    assert \"/health\" in spec[\"paths\"]',
    '    assert \"/ping\" in spec[\"paths\"]',
])

if create_sample:
    lines.extend([
        '    assert \"/todos\" in spec[\"paths\"]',
        '    assert \"/todos/{todo_id}\" in spec[\"paths\"]',
    ])

lines.extend([
    '',
    '',
    'def test_system_endpoints(client: Client):',
    '    health_resp = client.get(\"/health\")',
    '    assert health_resp.status_code == 200',
    '    health_data = health_resp.json()',
    '    assert health_data[\"status\"] == \"ok\"',
    '    assert isinstance(health_data[\"uptimeSeconds\"], int)',
    '    assert isinstance(health_data[\"pythonVersion\"], str)',
    '',
    '    ping_resp = client.get(\"/ping\")',
    '    assert ping_resp.status_code == 200',
    '    assert ping_resp[\"Content-Type\"].startswith(\"text/plain\")',
    '    assert ping_resp.content.decode(\"utf-8\") == \"pong\"',
])

if create_sample:
    lines.extend([
        '',
        '',
        'def test_seeded_todos_and_filters(client: Client):',
        '    all_resp = client.get(\"/todos\")',
        '    assert all_resp.status_code == 200',
        '    items = all_resp.json()',
        '    assert len(items) == 3',
        '    assert items[0][\"title\"] == \"Update README badges\"',
        '',
        '    done_resp = client.get(\"/todos\", {\"done\": \"true\"})',
        '    assert done_resp.status_code == 200',
        '    assert [item[\"title\"] for item in done_resp.json()] == [\"Update README badges\"]',
        '',
        '    high_resp = client.get(\"/todos\", {\"priority\": \"high\"})',
        '    assert high_resp.status_code == 200',
        '    assert [item[\"title\"] for item in high_resp.json()] == [\"Deploy release v2.0\"]',
        '',
        '',
        'def test_todo_crud_lifecycle(client: Client):',
        '    create_resp = client.post(',
        '        \"/todos\",',
        '        data=json.dumps({\"title\": \"Write nanodjango tests\"}),',
        '        content_type=\"application/json\",',
        '    )',
        '    assert create_resp.status_code == 201',
        '    created = create_resp.json()',
        '    assert created[\"title\"] == \"Write nanodjango tests\"',
        '    assert created[\"priority\"] == \"normal\"',
        '    assert created[\"done\"] is False',
        '    todo_id = created[\"id\"]',
        '',
        '    get_resp = client.get(f\"/todos/{todo_id}\")',
        '    assert get_resp.status_code == 200',
        '    assert get_resp.json()[\"id\"] == todo_id',
        '',
        '    put_resp = client.put(',
        '        f\"/todos/{todo_id}\",',
        '        data=json.dumps({',
        '            \"title\": \"Write full nanodjango tests\",',
        '            \"priority\": \"high\",',
        '            \"done\": True,',
        '        }),',
        '        content_type=\"application/json\",',
        '    )',
        '    assert put_resp.status_code == 200',
        '    assert put_resp.json() == {',
        '        \"id\": todo_id,',
        '        \"title\": \"Write full nanodjango tests\",',
        '        \"priority\": \"high\",',
        '        \"done\": True,',
        '    }',
        '',
        '    patch_resp = client.patch(',
        '        f\"/todos/{todo_id}\",',
        '        data=json.dumps({\"done\": False}),',
        '        content_type=\"application/json\",',
        '    )',
        '    assert patch_resp.status_code == 200',
        '    assert patch_resp.json() == {',
        '        \"id\": todo_id,',
        '        \"title\": \"Write full nanodjango tests\",',
        '        \"priority\": \"high\",',
        '        \"done\": False,',
        '    }',
        '',
        '    del_resp = client.delete(f\"/todos/{todo_id}\")',
        '    assert del_resp.status_code == 204',
        '    assert del_resp.content == b\"\"',
        '',
        '    missing_resp = client.get(f\"/todos/{todo_id}\")',
        '    assert missing_resp.status_code == 404',
        '    assert missing_resp.json() == {\"error\": \"Todo not found\", \"status\": 404}',
        '',
        '',
        'def test_validation_rejects_unknown_fields_and_invalid_payloads(client: Client):',
        '    extra_resp = client.post(',
        '        \"/todos\",',
        '        data=json.dumps({\"title\": \"Valid title\", \"unknownField\": 123}),',
        '        content_type=\"application/json\",',
        '    )',
        '    assert extra_resp.status_code == 422',
        '',
        '    short_resp = client.post(',
        '        \"/todos\",',
        '        data=json.dumps({\"title\": \"ab\"}),',
        '        content_type=\"application/json\",',
        '    )',
        '    assert short_resp.status_code == 422',
        '',
        '    bad_prio_resp = client.get(\"/todos\", {\"priority\": \"urgent\"})',
        '    assert bad_prio_resp.status_code == 422',
    ])

Path('tests/test_api.py').write_text('\n'.join(lines) + '\n', encoding='utf-8')
"
fi

echo "📝 5. Creating .gitignore, .env.example, and README.md..."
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

# Ruff & Pytest
.ruff_cache/
.pytest_cache/

# Django / nanodjango
*.log
local_settings.py
db.sqlite3
db.sqlite3-journal
media/
static-collected/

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

cat <<EOF >README.md
# $NAME

Single-file API built with **nanodjango**, **Django Ninja**, and **UV**.

## Quick Start

\`\`\`bash
$([[ "$CREATE_SCRIPTS" == "Y" ]] && echo "./run.sh" || echo "uv run python app.py")
\`\`\`

## Useful Commands

\`\`\`bash
uv run nanodjango manage app.py check
uv run nanodjango convert app.py ./exported_site --name=$NAME
$([[ "$USE_PYTEST" == "Y" ]] && echo "uv run pytest")
$([[ "$CREATE_SCRIPTS" == "Y" ]] && echo "./fmt.sh")
\`\`\`
EOF

if [[ "$CREATE_SCRIPTS" == "Y" ]]; then
  echo "🧰 6. Creating run.sh and fmt.sh..."
  cat <<'EOF' >run.sh
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

HOST="${HOST:-0.0.0.0}"
PORT="${PORT:-3000}"

find_listening_pids() {
  if command -v lsof >/dev/null 2>&1; then
    lsof -tiTCP:"$PORT" -sTCP:LISTEN 2>/dev/null || true
  elif command -v fuser >/dev/null 2>&1; then
    fuser -n tcp "$PORT" 2>/dev/null | tr -s ' ' '\n' | grep -E '^[0-9]+$' || true
  elif command -v ss >/dev/null 2>&1; then
    ss -lptn "sport = :$PORT" 2>/dev/null | grep -oE 'pid=[0-9]+' | cut -d= -f2 | sort -u || true
  else
    echo "⚠️  Neither lsof, fuser, nor ss found; skipping port check." >&2
  fi
}

free_port() {
  local pids
  pids="$(find_listening_pids)"
  if [[ -z "$pids" ]]; then
    return 0
  fi

  echo "🔌 Port $PORT is in use (PID(s): $(echo "$pids" | tr '\n' ' ')). Stopping..."
  for pid in $pids; do
    kill -TERM "$pid" 2>/dev/null || true
  done

  for _ in {1..30}; do
    pids="$(find_listening_pids)"
    if [[ -z "$pids" ]]; then
      echo "✅ Port $PORT is now free."
      return 0
    fi
    sleep 0.1
  done

  echo "⚡ Force-killing remaining process(es) on port $PORT..."
  for pid in $pids; do
    if ! kill -KILL "$pid" 2>/dev/null; then
      echo "❌ Failed to stop PID $pid on port $PORT (check permissions)." >&2
      exit 1
    fi
  done

  sleep 0.2
  if [[ -n "$(find_listening_pids)" ]]; then
    echo "❌ Port $PORT is still occupied." >&2
    exit 1
  fi
  echo "✅ Port $PORT is now free."
}

free_port
echo "🚀 Starting nanodjango API on http://${HOST}:${PORT}..."
if [[ $# -eq 0 ]]; then
  exec uv run python app.py run "${HOST}:${PORT}"
else
  exec uv run python app.py "$@"
fi
EOF

  cat <<'EOF' >fmt.sh
#!/usr/bin/env bash
set -e

# 1. Lint & format Python code with Ruff
if command -v uv >/dev/null 2>&1; then
  echo "🐍 Formatting Python code (uv run ruff)..."
  uv run ruff check --fix .
  uv run ruff format .
elif command -v ruff >/dev/null 2>&1; then
  echo "🐍 Formatting Python code (ruff)..."
  ruff check --fix .
  ruff format .
elif command -v uvx >/dev/null 2>&1; then
  echo "🐍 Formatting Python code (uvx ruff)..."
  uvx ruff check --fix .
  uvx ruff format .
else
  echo "⚠️  Neither 'uv', 'ruff', nor 'uvx' found. Skipping Python formatting."
fi

# 2. Format Shell scripts (prefers native shfmt, falls back to uvx)
if command -v shfmt >/dev/null 2>&1; then
  echo "📜 Formatting shell scripts (shfmt)..."
  shopt -s globstar 2>/dev/null || true
  if shopt -q globstar 2>/dev/null; then
    shfmt -i 2 -w **/*.sh
  else
    find . -name "*.sh" -not -path "*/.*" -exec shfmt -i 2 -w {} +
  fi
elif command -v uvx >/dev/null 2>&1; then
  echo "📜 Formatting shell scripts (uvx shfmt-py)..."
  shopt -s globstar 2>/dev/null || true
  if shopt -q globstar 2>/dev/null; then
    uvx --from shfmt-py shfmt -i 2 -w **/*.sh
  else
    find . -name "*.sh" -not -path "*/.*" -exec uvx --from shfmt-py shfmt -i 2 -w {} +
  fi
else
  echo "⚠️  Neither 'shfmt' nor 'uvx' found. Install with: brew install shfmt"
fi

echo "✅ Done!"
EOF

  chmod +x run.sh fmt.sh
fi

if [[ "$USE_RUFF" == "Y" ]]; then
  echo "✨ 7. Formatting and linting codebase with Ruff..."
  if ! uv run ruff check --fix . || ! uv run ruff format .; then
    echo
    echo "⚠️  Ruff encountered formatting or linting issues that could not be auto-fixed."
    echo "   Execution stopped before migrations/git to prevent committing unvalidated code."
    exit 1
  fi
fi

if [[ "$RUN_MIGRATIONS" == "Y" ]]; then
  echo "🗄️  8. Running initial database migrations..."
  if [[ "$CREATE_SAMPLE_APP" == "Y" ]]; then
    uv run nanodjango manage app.py makemigrations app
  fi
  uv run nanodjango manage app.py migrate
fi

if [[ "$INIT_GIT" == "Y" ]]; then
  echo "🌱 9. Initializing Git repository..."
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
echo "🚀 Quick start:"
echo "   cd \"$DIR\""
if [[ "$CREATE_SCRIPTS" == "Y" ]]; then
  echo "   ./run.sh"
else
  echo "   uv run python app.py"
fi
echo
echo "🌐 Available Endpoints:"
echo "   📖 API Docs:     http://localhost:3000/docs"
echo "   📄 OpenAPI Spec: http://localhost:3000/openapi.json"
echo "   🩺 Health Check: http://localhost:3000/health"
echo "   🏓 Ping:         http://localhost:3000/ping"
if [[ "$CREATE_SAMPLE_APP" == "Y" ]]; then
  echo "   ✅ Todos API:    http://localhost:3000/todos"
  echo "   🛠️  Admin:        http://localhost:3000/admin/"
fi
echo
if [[ "$USE_RUFF" == "Y" ]]; then
  echo "🧹 Code Quality (Ruff):"
  echo "   uv run ruff format .     # Format all code"
  echo "   uv run ruff check --fix  # Lint and auto-fix"
  echo
fi
if [[ "$USE_PYTEST" == "Y" ]]; then
  echo "🧪 Run Tests:"
  echo "   uv run pytest -v"
  echo
fi
if [[ "$USE_DJANGO_STUBS" == "Y" ]]; then
  echo "🛡️  Type Safety & Autocomplete (django-stubs):"
  echo "   Configured in dev dependencies."
  echo
fi
echo "🔄 Convert to a full Django project anytime:"
echo "   uv run nanodjango convert app.py ./exported_site --name=$NAME"
echo
