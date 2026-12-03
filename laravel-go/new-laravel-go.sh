#!/usr/bin/env bash
# Creates a new Laravel for Go project following https://github.com/laravel/go
# Usage: ./new-laravel-go.sh   (Enter accepts the default value in brackets)

set -euo pipefail

# Ensure common toolchain bin directories are available in PATH
for bin_dir in "/usr/local/go/bin" "$HOME/go/bin" "$HOME/.laravel/bin" "$HOME/.local/bin" "$HOME/.cargo/bin"; do
  if [[ -d "$bin_dir" ]] && [[ ":$PATH:" != *":$bin_dir:"* ]]; then
    export PATH="$bin_dir:$PATH"
  fi
done

if command -v go >/dev/null 2>&1; then
  GOPATH_BIN="$(go env GOPATH 2>/dev/null || true)/bin"
  if [[ -n "$GOPATH_BIN" ]] && [[ "$GOPATH_BIN" != "/bin" ]] && [[ -d "$GOPATH_BIN" ]] && [[ ":$PATH:" != *":$GOPATH_BIN:"* ]]; then
    export PATH="$GOPATH_BIN:$PATH"
  fi
fi

ask() { # ask "question" "default" -> echoes reply
  local reply
  read -r -p "$1 [$2]: " reply
  echo "${reply:-$2}"
}

ask_yn() { # ask_yn "question" "Y|N"
  local r
  r=$(ask "$1 (y/n)" "$2")
  case "$(echo "$r" | tr '[:upper:]' '[:lower:]')" in
  y | yes) return 0 ;;
  *) return 1 ;;
  esac
}

parse_go_version() {
  go version | awk '{print $3}' | sed -E 's/^go//; s/(rc|beta|alpha).*//'
}

version_gte() { # version_gte "1.27.4" "1.27.0" -> 0 if $1 >= $2
  local v1_major v1_minor v1_patch v2_major v2_minor v2_patch
  IFS='.' read -r v1_major v1_minor v1_patch <<<"$1"
  IFS='.' read -r v2_major v2_minor v2_patch <<<"$2"
  v1_major=${v1_major:-0}
  v1_minor=${v1_minor:-0}
  v1_patch=${v1_patch:-0}
  v2_major=${v2_major:-0}
  v2_minor=${v2_minor:-0}
  v2_patch=${v2_patch:-0}

  if ((v1_major > v2_major)); then
    return 0
  elif ((v1_major < v2_major)); then
    return 1
  elif ((v1_minor > v2_minor)); then
    return 0
  elif ((v1_minor < v2_minor)); then
    return 1
  elif ((v1_patch >= v2_patch)); then
    return 0
  fi
  return 1
}

set_env_var() { # set_env_var "file" "KEY" "VALUE"
  local file="$1"
  local key="$2"
  local value="$3"
  local tmp
  if grep -q "^${key}=" "$file"; then
    tmp=$(mktemp)
    awk -v k="$key" -v v="$value" '
      index($0, k "=") == 1 { print k "=" v; next }
      { print }
    ' "$file" >"$tmp" && mv "$tmp" "$file"
  else
    printf '%s=%s\n' "$key" "$value" >>"$file"
  fi
}

unset_env_var() { # unset_env_var "file" "KEY"
  local file="$1"
  local key="$2"
  local tmp
  if grep -q "^${key}=" "$file"; then
    tmp=$(mktemp)
    awk -v k="$key" 'index($0, k "=") != 1 { print }' "$file" >"$tmp" && mv "$tmp" "$file"
  fi
}

replace_go_db_driver() { # replace_go_db_driver "bootstrap/app.go" "from" "to"
  local file="$1"
  local from_drv="$2"
  local to_drv="$3"
  local tmp
  if [[ -f "$file" ]] && grep -q "go.laravel.com/db/${from_drv}" "$file"; then
    tmp=$(mktemp)
    sed -e "s|\"go.laravel.com/db/${from_drv}\"|\"go.laravel.com/db/${to_drv}\"|g" \
      -e "s|${from_drv}\.Driver|${to_drv}.Driver|g" "$file" >"$tmp" && mv "$tmp" "$file"
  fi
}

ensure_gitignore_entry() { # ensure_gitignore_entry "pattern"
  local pattern="$1"
  [[ -f ".gitignore" ]] || return 0
  if ! grep -Fxq "$pattern" ".gitignore"; then
    printf '\n%s\n' "$pattern" >>".gitignore"
  fi
}

install_laravel_cli() {
  command -v curl >/dev/null 2>&1 || {
    echo "❌ Error: 'curl' is required to install the Laravel CLI."
    exit 1
  }
  echo "📦 Installing/updating Laravel CLI..."
  curl -fsSL https://laravel.com/install.sh | sh
  for bin_dir in "$HOME/.laravel/bin" "$HOME/.local/bin" "$HOME/.cargo/bin"; do
    if [[ -d "$bin_dir" ]] && [[ ":$PATH:" != *":$bin_dir:"* ]]; then
      export PATH="$bin_dir:$PATH"
    fi
  done
}

rewrite_go_module() { # rewrite_go_module "new_module"
  local new_mod="$1"
  [[ -f "go.mod" ]] || return 0

  local old_mod
  old_mod=$(awk '/^module /{print $2; exit}' go.mod)
  if [[ -z "$old_mod" ]] || [[ "$old_mod" == "$new_mod" ]]; then
    return 0
  fi

  echo "🔧 Updating Go module path ($old_mod -> $new_mod)..."
  go mod edit -module "$new_mod"

  local go_file tmp
  while IFS= read -r -d '' go_file; do
    if grep -q "\"${old_mod}" "$go_file"; then
      tmp=$(mktemp)
      awk -v old="\"${old_mod}/" -v new="\"${new_mod}/" -v old_exact="\"${old_mod}\"" -v new_exact="\"${new_mod}\"" '
        function replace_literal(str, target, repl,   idx, out, tlen) {
          tlen = length(target)
          out = ""
          while ((idx = index(str, target)) > 0) {
            out = out substr(str, 1, idx - 1) repl
            str = substr(str, idx + tlen)
          }
          return out str
        }
        {
          line = replace_literal($0, old, new)
          line = replace_literal(line, old_exact, new_exact)
          print line
        }
      ' "$go_file" >"$tmp" && mv "$tmp" "$go_file"
    fi
  done < <(find . -name '*.go' -not -path './vendor/*' -print0)
}

MIN_GO_VERSION="1.27.0"
LARAVEL_GO_REPO="https://github.com/laravel/go.git"

echo "=== 🐹 New Laravel for Go Project Setup ==="
echo "Reference: https://github.com/laravel/go"
echo

# 1. Check Go toolchain (Go >= 1.27.0)
if ! command -v go >/dev/null 2>&1; then
  echo "❌ Go ($MIN_GO_VERSION or later) was not found in PATH."
  echo "   Install Go from https://go.dev/dl/ or via Homebrew: brew install go"
  exit 1
fi

GO_VERSION=$(parse_go_version)
if ! version_gte "$GO_VERSION" "$MIN_GO_VERSION"; then
  echo "❌ Laravel Go requires Go $MIN_GO_VERSION or later (found $GO_VERSION)."
  echo "   Upgrade Go from https://go.dev/dl/ or via Homebrew: brew upgrade go"
  exit 1
fi
echo "✅ Go $GO_VERSION detected."

# 2. Check Node.js & Git
if ! command -v node >/dev/null 2>&1 || ! command -v npm >/dev/null 2>&1; then
  echo "⚠️  Node.js / npm not found. Node.js LTS is recommended for frontend assets and 'laravel dev'."
  ask_yn "Continue anyway?" "Y" || exit 0
else
  echo "✅ Node.js $(node --version) detected."
fi

HAS_GIT=N
if command -v git >/dev/null 2>&1; then
  HAS_GIT=Y
else
  echo "⚠️  Git not found. GitHub fallback and Git initialization will be unavailable."
fi

# 3. Check Laravel CLI (and verify it supports --go, with GitHub fallback)
CREATE_METHOD=""
if ! command -v laravel >/dev/null 2>&1; then
  echo "⚠️  'laravel' CLI was not found."
  if ask_yn "Install the Laravel CLI (https://laravel.com/install.sh) now?" "Y"; then
    install_laravel_cli
  fi
fi

if command -v laravel >/dev/null 2>&1; then
  if laravel new --help 2>&1 | grep -q -- '--go'; then
    CREATE_METHOD="cli"
    echo "✅ Laravel CLI detected ($(command -v laravel)) with '--go' support."
  else
    echo "⚠️  Your current 'laravel' binary ($(command -v laravel)) does not list '--go'."
    if ask_yn "Update the Laravel CLI via https://laravel.com/install.sh?" "Y"; then
      install_laravel_cli
      if laravel new --help 2>&1 | grep -q -- '--go'; then
        CREATE_METHOD="cli"
        echo "✅ Updated Laravel CLI detected ($(command -v laravel)) with '--go' support."
      fi
    fi
  fi
fi

if [[ -z "$CREATE_METHOD" ]]; then
  if [[ "$HAS_GIT" == "Y" ]]; then
    echo "⚠️  Laravel CLI with '--go' is not available."
    if ask_yn "Clone starter template directly from https://github.com/laravel/go instead?" "Y"; then
      CREATE_METHOD="git"
    else
      echo "❌ Cancelled. Install/update Laravel CLI via: curl -fsSL https://laravel.com/install.sh | sh"
      exit 1
    fi
  else
    echo "❌ Neither 'laravel new --go' nor 'git' is available."
    exit 1
  fi
fi

echo

# 4. Project configuration prompts
while true; do
  NAME=$(ask "Project name" "example-app")
  NAME=$(echo "$NAME" | tr ' _' '-' | tr '[:upper:]' '[:lower:]')

  if [[ ! "$NAME" =~ ^[a-z][a-z0-9-]*$ ]]; then
    echo "❌ Invalid project name: '$NAME'. Use lowercase letters, numbers, and hyphens, starting with a letter."
    continue
  fi

  case "$NAME" in
  break | case | chan | const | continue | default | defer | else | fallthrough | for | func | go | goto | if | import | interface | map | package | range | return | select | struct | switch | type | var | test)
    echo "❌ '$NAME' is a reserved Go keyword. Please choose another name."
    continue
    ;;
  esac

  break
done

while true; do
  MODULE_NAME=$(ask "Go module path" "$NAME")
  if [[ ! "$MODULE_NAME" =~ ^[a-zA-Z0-9][a-zA-Z0-9._/-]*$ ]] || [[ "$MODULE_NAME" == *"//"* ]] || [[ "$MODULE_NAME" == */ ]]; then
    echo "❌ Invalid Go module path: '$MODULE_NAME'. Use a valid module path without spaces (e.g. 'example-app' or 'github.com/user/app')."
    continue
  fi
  break
done

while true; do
  DIR=$(ask "Target directory" "$PWD/$NAME")
  if [[ -d "$DIR" ]] && [[ "$(ls -A "$DIR" 2>/dev/null)" ]]; then
    echo "⚠️  Directory '$DIR' already exists and is not empty."
    if ! ask_yn "Continue anyway? (scaffold may fail or overwrite files)" "N"; then
      continue
    fi
  fi
  break
done

while true; do
  DB_CHOICE=$(ask "Database (sqlite/postgres)" "sqlite")
  DB_CHOICE=$(echo "$DB_CHOICE" | tr '[:upper:]' '[:lower:]')
  case "$DB_CHOICE" in
  sqlite | postgres) break ;;
  *) echo "❌ Invalid database '$DB_CHOICE'. Choose 'sqlite' or 'postgres'." ;;
  esac
done

POSTGRES_URL=""
if [[ "$DB_CHOICE" == "postgres" ]]; then
  POSTGRES_URL=$(ask "PostgreSQL DATABASE_URL" "postgres://postgres@127.0.0.1:5432/laravel")
fi

INSTALL_NPM=N
if command -v npm >/dev/null 2>&1; then
  ask_yn "Run 'npm install' if package.json is generated and node_modules is missing?" "Y" && INSTALL_NPM=Y
fi

RUN_MIGRATIONS=N
ask_yn "Run initial database migrations after setup?" "Y" && RUN_MIGRATIONS=Y

INIT_GIT=N
if [[ "$HAS_GIT" == "Y" ]]; then
  ask_yn "Initialize git repository and initial commit (if not already present)?" "Y" && INIT_GIT=Y
fi

echo
echo "=========================================="
echo "Project:        $NAME"
echo "Go Module:      $MODULE_NAME"
echo "Directory:      $DIR"
echo "Go Version:     $GO_VERSION"
echo "Scaffold Mode:  $CREATE_METHOD"
echo "Database:       $DB_CHOICE"
echo "NPM Install:    $INSTALL_NPM"
echo "Migrations:     $RUN_MIGRATIONS"
echo "Git Init:       $INIT_GIT"
echo "=========================================="
ask_yn "Confirm project creation?" "Y" || {
  echo "Cancelled."
  exit 0
}

PARENT_DIR=$(dirname "$DIR")
PROJECT_DIR_NAME=$(basename "$DIR")

mkdir -p "$PARENT_DIR"
cd "$PARENT_DIR"

echo
if [[ "$CREATE_METHOD" == "cli" ]]; then
  echo "🚀 1. Creating Laravel Go project via 'laravel new $PROJECT_DIR_NAME --go'..."
  laravel new "$PROJECT_DIR_NAME" --go
else
  echo "🚀 1. Cloning Laravel Go starter from $LARAVEL_GO_REPO..."
  git clone --depth 1 "$LARAVEL_GO_REPO" "$PROJECT_DIR_NAME"
  rm -rf "$PROJECT_DIR_NAME/.git"
fi

cd "$DIR"

if [[ ! -f ".env" ]] && [[ -f ".env.example" ]]; then
  cp .env.example .env
fi

rewrite_go_module "$MODULE_NAME"

echo "🗄️  Configuring database ($DB_CHOICE)..."
if [[ "$DB_CHOICE" == "sqlite" ]]; then
  replace_go_db_driver "bootstrap/app.go" "postgres" "sqlite"
  if [[ -f "go.mod" ]]; then
    echo "📦 Tidying Go modules for SQLite driver..."
    if ! go mod tidy; then
      echo "⚠️  'go mod tidy' failed (check network/proxy access and run 'go mod tidy' manually)."
    fi
  fi
  mkdir -p storage/app
  ensure_gitignore_entry "/storage/app/*.sqlite*"
  for env_file in .env .env.example; do
    if [[ -f "$env_file" ]]; then
      unset_env_var "$env_file" "DB_CONNECTION"
      set_env_var "$env_file" "DATABASE_URL" "sqlite:storage/app/database.sqlite"
    fi
  done
else
  replace_go_db_driver "bootstrap/app.go" "sqlite" "postgres"
  if [[ -f ".env" ]]; then
    unset_env_var ".env" "DB_CONNECTION"
    set_env_var ".env" "DATABASE_URL" "$POSTGRES_URL"
  fi
fi

if [[ "$CREATE_METHOD" == "git" ]] && [[ -f "go.mod" ]]; then
  echo "📦 Tidying Go modules..."
  if ! go mod tidy; then
    echo "⚠️  'go mod tidy' failed (check network/proxy access and run 'go mod tidy' manually)."
  fi
  if [[ -f ".env" ]] && grep -q "^APP_KEY=$" ".env"; then
    if command -v laravel >/dev/null 2>&1; then
      laravel key:generate >/dev/null 2>&1 || true
    else
      go run . key:generate >/dev/null 2>&1 || true
    fi
  fi
fi

if [[ "$INSTALL_NPM" == "Y" ]] && [[ -f "package.json" ]] && [[ ! -d "node_modules" ]]; then
  echo "📦 2. Installing frontend dependencies (npm install)..."
  npm install
fi

if [[ "$RUN_MIGRATIONS" == "Y" ]]; then
  echo "🗄️  3. Running initial database migrations..."
  if command -v laravel >/dev/null 2>&1; then
    if ! laravel migrate; then
      echo "⚠️  'laravel migrate' failed; trying 'go run . migrate'..."
      if ! go run . migrate; then
        echo "⚠️  Migrations failed (e.g., database service may not be running yet)."
        echo "   Configure '.env' and run 'laravel migrate' (or 'go run . migrate') manually."
      fi
    fi
  else
    if ! go run . migrate; then
      echo "⚠️  'go run . migrate' failed (e.g., database service may not be running yet)."
      echo "   Configure '.env' and run 'go run . migrate' manually when your database is ready."
    fi
  fi
fi

ensure_gitignore_entry ".DS_Store"

if [[ "$INIT_GIT" == "Y" ]]; then
  if [[ ! -d ".git" ]]; then
    echo "🌱 4. Initializing Git repository..."
    git init -q
    git add .
    git commit -q -m "Initial commit"
  elif ! git rev-parse --verify HEAD >/dev/null 2>&1; then
    echo "🌱 4. Creating initial Git commit..."
    git add .
    if ! git diff --cached --quiet; then
      git commit -q -m "Initial commit"
    fi
  else
    echo "🌱 4. Git repository already initialized by Laravel CLI."
  fi
fi

echo
echo "============================================================"
echo "🎉 Laravel Go project '$PROJECT_DIR_NAME' created at:"
echo "   $DIR"
echo "============================================================"
echo
echo "🚀 Quick start:"
echo "   cd \"$DIR\""
if command -v laravel >/dev/null 2>&1; then
  echo "   laravel dev"
else
  echo "   go run ."
fi
echo
echo "🛠️  Useful commands:"
echo "   laravel migrate        # or: go run . migrate"
echo "   go test ./...          # Run Go tests"
echo "   go build -o app .      # Build production binary"
echo
echo "📚 Documentation:"
echo "   https://github.com/laravel/go"
echo "   https://laravel.com/go"
echo
