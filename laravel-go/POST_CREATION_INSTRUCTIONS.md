# Post-Creation Instructions

Guidelines for running, configuring, and building your **Laravel for Go** project based on [laravel/go](https://github.com/laravel/go) and the [Laravel Go Installation Documentation](https://laravel.com/go/docs/installation).

## 1. Prerequisites

- **Go:** `1.27.0` or later ([go.dev/dl](https://go.dev/dl/) or `brew install go`)
- **Laravel CLI:** Installed via `curl -fsSL https://laravel.com/install.sh | sh`
- **Node.js LTS & npm:** Required for frontend assets (Vite, Inertia with React/TypeScript, Tailwind CSS)
- **Git:** For version control

> **PATH Tip:** If you previously installed an older PHP-based Laravel installer or Laravel Herd, make sure the new Laravel CLI binary directory (`~/.laravel/bin`) comes before it in your `PATH` so `laravel new --go` works as expected.

## 2. Run the Development Environment

Navigate to your project directory and start the unified development server:

```bash
cd example-app
laravel dev
```

`laravel dev` starts the Go application server, background queue worker, and Vite frontend asset bundler concurrently. Without the `laravel` CLI, you can run `npm run dev` (or `go run .` for the HTTP server alone).

## 3. Database Setup & Migrations

Laravel Go selects the database driver from the `DATABASE_URL` scheme and the drivers registered in `bootstrap/app.go` (`Options.Drivers`):

- **SQLite:**
  1. Register `sqlite.Driver` (`"go.laravel.com/db/sqlite"`) in `bootstrap/app.go`:

     ```go
     Drivers: []db.Driver{sqlite.Driver},
     ```

  2. Configure `.env` (do not set `DB_CONNECTION=sqlite` unless you define a named `"sqlite"` connection in `cfg.Database.Connections`):

     ```env
     DATABASE_URL=sqlite:storage/app/database.sqlite
     ```

  3. Ensure `storage/app` exists and ignore local SQLite files in `.gitignore` (`/storage/app/*.sqlite*`).

- **PostgreSQL:**
  1. Register `postgres.Driver` (`"go.laravel.com/db/postgres"`) in `bootstrap/app.go`.
  2. Configure `.env`:

     ```env
     DATABASE_URL=postgres://username:password@localhost:5432/database_name
     ```

Run migrations with:

```bash
laravel migrate
# or without the CLI:
go run . migrate
```

## 4. Build for Production & Run Tests

Build frontend assets and compile the standalone Go binary:

```bash
npm ci --audit false
npm run build
go build -o app .
```

Run Go tests, vet, and frontend checks:

```bash
go test ./...
go vet ./...
npm run types:check
npm run check
```

## 5. Manual Setup (Alternative without Laravel CLI)

If `laravel new --go` is not available, clone the official starter repository directly or require `go.laravel.com` in a Go `1.27+` module:

```bash
git clone --depth 1 https://github.com/laravel/go.git example-app
cd example-app
rm -rf .git
cp .env.example .env
go mod tidy
go run . key:generate
```

Or add the framework module to an existing Go project:

```bash
go get go.laravel.com
```

## 6. Useful Resources

- [Laravel Go GitHub Repository](https://github.com/laravel/go)
- [Laravel Go Overview](https://laravel.com/go)
- [Laravel Go Installation Docs](https://laravel.com/go/docs/installation)
- [go.laravel.com on pkg.go.dev](https://pkg.go.dev/go.laravel.com)
