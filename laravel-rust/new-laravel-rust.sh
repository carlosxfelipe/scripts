#!/usr/bin/env bash
# Creates a new Laravel for Rust project following https://laravel.com/rust/docs/installation
# Usage: ./new-laravel-rust.sh   (Enter accepts the default value in brackets)

set -euo pipefail

# Ensure common toolchain bin directories are available in PATH
for bin_dir in "$HOME/.cargo/bin" "$HOME/.laravel/bin" "$HOME/.local/bin"; do
  if [[ -d "$bin_dir" ]] && [[ ":$PATH:" != *":$bin_dir:"* ]]; then
    export PATH="$bin_dir:$PATH"
  fi
done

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

parse_rustc_version() {
  rustc --version | awk '{print $2}' | cut -d'-' -f1
}

version_gte() { # version_gte "1.99.0" "1.99.0" -> 0 if $1 >= $2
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

MIN_RUST_VERSION="1.99.0"

echo "=== 🦀 New Laravel for Rust Project Setup ==="
echo "Reference: https://laravel.com/rust/docs/installation"
echo

# 1. Check Rust toolchain (Rust >= 1.99.0)
if ! command -v rustc >/dev/null 2>&1 || ! command -v cargo >/dev/null 2>&1; then
  echo "⚠️  Rust toolchain ('rustc' / 'cargo') was not found."
  if ask_yn "Install Rust via rustup (https://sh.rustup.rs) now?" "Y"; then
    command -v curl >/dev/null 2>&1 || {
      echo "❌ Error: 'curl' is required to install rustup."
      exit 1
    }
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
    export PATH="$HOME/.cargo/bin:$PATH"
  else
    echo "❌ Rust $MIN_RUST_VERSION or later is required. Install from https://rustup.rs"
    exit 1
  fi
fi

RUST_VERSION=$(parse_rustc_version)
if ! version_gte "$RUST_VERSION" "$MIN_RUST_VERSION"; then
  echo "⚠️  Laravel Rust requires Rust $MIN_RUST_VERSION or later (found $RUST_VERSION)."
  if command -v rustup >/dev/null 2>&1; then
    if ask_yn "Run 'rustup update' to update your Rust toolchain now?" "Y"; then
      rustup update
      RUST_VERSION=$(parse_rustc_version)
      if ! version_gte "$RUST_VERSION" "$MIN_RUST_VERSION"; then
        echo "❌ Rust is still $RUST_VERSION (< $MIN_RUST_VERSION) after 'rustup update'."
        echo "   Please check your active rustup toolchain (e.g. 'rustup default stable') and try again."
        exit 1
      fi
    else
      echo "❌ Cancelled. Update Rust with 'rustup update' before creating a Laravel Rust project."
      exit 1
    fi
  else
    echo "❌ 'rustup' not found. Please upgrade Rust to >= $MIN_RUST_VERSION."
    exit 1
  fi
fi
echo "✅ Rust $RUST_VERSION detected."

# 2. Check Laravel CLI (and verify it supports --rust)
install_laravel_cli() {
  command -v curl >/dev/null 2>&1 || {
    echo "❌ Error: 'curl' is required to install the Laravel CLI."
    exit 1
  }
  echo "📦 Installing Laravel CLI..."
  curl -fsSL https://laravel.com/install.sh | sh
  for bin_dir in "$HOME/.laravel/bin" "$HOME/.local/bin" "$HOME/.cargo/bin"; do
    if [[ -d "$bin_dir" ]] && [[ ":$PATH:" != *":$bin_dir:"* ]]; then
      export PATH="$bin_dir:$PATH"
    fi
  done
}

if ! command -v laravel >/dev/null 2>&1; then
  echo "⚠️  'laravel' CLI was not found."
  if ask_yn "Install the Laravel CLI (https://laravel.com/install.sh) now?" "Y"; then
    install_laravel_cli
    if ! command -v laravel >/dev/null 2>&1; then
      echo "❌ 'laravel' was installed but is not in PATH."
      echo "   Reload your shell or add the Laravel CLI bin directory to PATH, then re-run this script."
      exit 1
    fi
  else
    echo "❌ Install the Laravel CLI via: curl -fsSL https://laravel.com/install.sh | sh"
    exit 1
  fi
fi

if ! laravel new --help 2>&1 | grep -q -- '--rust'; then
  echo "⚠️  Your current 'laravel' binary ($(command -v laravel)) does not appear to support '--rust'."
  echo "   This can happen if an older PHP-based Laravel installer or Herd binary precedes it in PATH."
  if ask_yn "Install/update the new Laravel CLI via https://laravel.com/install.sh?" "Y"; then
    install_laravel_cli
    if ! laravel new --help 2>&1 | grep -q -- '--rust'; then
      echo "❌ 'laravel new --help' still does not list '--rust'."
      echo "   Check your PATH order (e.g. Herd or Composer global bin) and ensure the new Laravel CLI comes first."
      exit 1
    fi
  else
    echo "❌ Cancelled. Ensure the latest Laravel CLI is active in PATH."
    exit 1
  fi
fi
echo "✅ Laravel CLI detected ($(command -v laravel))."

# 3. Check Node.js & Git (recommended prerequisites)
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
  echo "⚠️  Git not found. Git initialization will be skipped unless installed."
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
  as | async | await | break | const | continue | crate | dyn | else | enum | extern | false | fn | for | if | impl | in | let | loop | match | mod | move | mut | pub | ref | return | self | static | struct | super | trait | true | type | unsafe | use | where | while | abstract | become | box | do | final | macro | override | priv | try | typeof | unsized | virtual | yield | test)
    echo "❌ '$NAME' is a reserved Rust keyword. Please choose another name."
    continue
    ;;
  esac

  break
done

while true; do
  DIR=$(ask "Target directory" "$PWD/$NAME")
  if [[ -d "$DIR" ]] && [[ "$(ls -A "$DIR" 2>/dev/null)" ]]; then
    echo "⚠️  Directory '$DIR' already exists and is not empty."
    if ! ask_yn "Continue anyway? ('laravel new' may fail or overwrite files)" "N"; then
      continue
    fi
  fi
  break
done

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

replace_cargo_db_feature() { # replace_cargo_db_feature "Cargo.toml" "from" "to"
  local file="$1"
  local from_feat="$2"
  local to_feat="$3"
  local tmp
  if [[ -f "$file" ]] && grep -q "\"$from_feat\"" "$file"; then
    tmp=$(mktemp)
    sed "s/\"$from_feat\"/\"$to_feat\"/g" "$file" >"$tmp" && mv "$tmp" "$file"
  fi
}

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
  POSTGRES_URL=$(ask "PostgreSQL DATABASE_URL" "postgres://postgres@127.0.0.1/laravel")
fi

INSTALL_NPM=N
if command -v npm >/dev/null 2>&1; then
  ask_yn "Run 'npm install' if package.json is generated and node_modules is missing?" "Y" && INSTALL_NPM=Y
fi

RUN_MIGRATIONS=N
ask_yn "Run initial database migrations ('laravel migrate') after setup?" "Y" && RUN_MIGRATIONS=Y

INIT_GIT=N
if [[ "$HAS_GIT" == "Y" ]]; then
  ask_yn "Initialize git repository and initial commit (if not already present)?" "Y" && INIT_GIT=Y
fi

echo
echo "=========================================="
echo "Project:        $NAME"
echo "Directory:      $DIR"
echo "Rust Version:   $RUST_VERSION"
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
echo "🚀 1. Creating Laravel Rust project via 'laravel new $PROJECT_DIR_NAME --rust'..."
laravel new "$PROJECT_DIR_NAME" --rust

cd "$DIR"

echo "🗄️  Configuring database ($DB_CHOICE)..."
if [[ "$DB_CHOICE" == "sqlite" ]]; then
  replace_cargo_db_feature "Cargo.toml" "database-postgres" "database-sqlite"
  mkdir -p storage/app
  for env_file in .env .env.example; do
    if [[ -f "$env_file" ]]; then
      set_env_var "$env_file" "DB_CONNECTION" "sqlite"
      set_env_var "$env_file" "DATABASE_URL" "sqlite://storage/app/database.sqlite?mode=rwc"
    fi
  done
else
  replace_cargo_db_feature "Cargo.toml" "database-sqlite" "database-postgres"
  if [[ -f ".env" ]]; then
    set_env_var ".env" "DB_CONNECTION" "postgres"
    set_env_var ".env" "DATABASE_URL" "$POSTGRES_URL"
  fi
fi

if [[ "$INSTALL_NPM" == "Y" ]] && [[ -f "package.json" ]] && [[ ! -d "node_modules" ]]; then
  echo "📦 2. Installing frontend dependencies (npm install)..."
  npm install
fi

if [[ "$RUN_MIGRATIONS" == "Y" ]]; then
  echo "🗄️  3. Running initial database migrations..."
  if ! laravel migrate; then
    echo "⚠️  'laravel migrate' failed (e.g., database service may not be running yet)."
    echo "   Configure '.env' and run 'laravel migrate' manually when your database is ready."
  fi
fi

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
echo "🎉 Laravel Rust project '$PROJECT_DIR_NAME' created at:"
echo "   $DIR"
echo "============================================================"
echo
echo "🚀 Quick start:"
echo "   cd \"$DIR\""
echo "   laravel dev"
echo
echo "🛠️  Useful commands:"
echo "   laravel migrate        # Run database migrations"
echo "   cargo build --release  # Build production binary"
echo "   cargo test             # Run Rust tests"
echo
echo "📚 Documentation:"
echo "   https://laravel.com/rust/docs/installation"
echo
