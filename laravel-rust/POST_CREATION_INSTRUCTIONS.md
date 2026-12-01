# Post-Creation Instructions

Guidelines for running, configuring, and building your **Laravel for Rust** project based on the [Laravel Rust Installation Documentation](https://laravel.com/rust/docs/installation).

## 1. Prerequisites

- **Rust:** `1.99.0` or later (update via `rustup update`)
- **Laravel CLI:** Installed via `curl -fsSL https://laravel.com/install.sh | sh`
- **Node.js LTS & npm:** Required for frontend assets (Vite, Inertia with React/Vue/Svelte, Tailwind CSS)
- **Git:** For version control

> **PATH Tip:** If you previously installed an older PHP-based Laravel installer or Laravel Herd, make sure the new Laravel CLI binary directory comes before it in your `PATH` so `laravel new --rust` works as expected.

## 2. Run the Development Environment

Navigate to your project directory and start the unified development server:

```bash
cd example-app
laravel dev
```

`laravel dev` starts the Rust application server, background workers, and frontend asset bundler concurrently.

## 3. Database Setup & Migrations

Configure your database connection in `.env`:

- **SQLite:**

  ```env
  DB_CONNECTION=sqlite
  DATABASE_URL=sqlite://storage/app/database.sqlite?mode=rwc
  ```

- **PostgreSQL:**

  ```env
  DB_CONNECTION=postgres
  DATABASE_URL=postgres://username:password@localhost:5432/database_name
  ```

Run migrations with:

```bash
laravel migrate
```

## 4. Build for Production & Run Tests

Build frontend assets (if applicable) and compile the optimized Rust release binary:

```bash
npm ci --audit false
npm run build
cargo build --release
```

Run Rust tests:

```bash
cargo test
```

## 5. Manual Setup (Alternative without Laravel CLI)

If you want to add `laravel-rust` to an existing Cargo project directly:

```bash
cargo add laravel-rust
```

Or add it to `Cargo.toml`:

```toml
[dependencies]
laravel-rust = "0.1.1"
```

## 6. Useful Resources

- [Laravel Rust Installation Docs](https://laravel.com/rust/docs/installation)
- [Laravel Rust API Docs (docs.rs)](https://docs.rs/laravel-rust)
- [laravel-rust on crates.io](https://crates.io/crates/laravel-rust)
