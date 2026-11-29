#!/bin/bash

OS="$(uname)"

if [[ "$OS" == *"MINGW"* ]] || [[ "$OS" == *"CYGWIN"* ]] || [[ "$OS" == *"MSYS"* ]]; then
  echo "❌ Error: This script is not compatible with Windows (Git Bash/Cygwin/MSYS)."
  echo "Please use a PowerShell script for Windows environments."
  exit 1
fi

echo "🧹 Starting system cache cleanup..."

echo "📦 1. Cleaning Dotnet..."
if command -v dotnet >/dev/null 2>&1; then
  dotnet workload clean --all
  dotnet nuget locals all --clear
fi

echo "📦 2. Cleaning NPM, pnpm & Yarn..."
if command -v npm >/dev/null 2>&1; then
  npm cache clean --force
fi
rm -rf ~/.npm/_npx
if command -v pnpm >/dev/null 2>&1; then
  pnpm store prune
fi
if [ "$OS" = "Darwin" ]; then
  rm -rf ~/Library/Caches/pnpm
else
  rm -rf ~/.cache/pnpm
fi
if command -v yarn >/dev/null 2>&1; then
  yarn cache clean
fi

echo "📦 3. Cleaning Bun..."
rm -rf ~/.bun/install/cache

echo "🦕 4. Cleaning Deno..."
if [ "$OS" = "Darwin" ]; then
  rm -rf ~/Library/Caches/deno
else
  rm -rf ~/.cache/deno
fi

echo "📱 5. Cleaning Flutter/Dart..."
if command -v flutter >/dev/null 2>&1; then
  flutter pub cache clean -f
fi
rm -rf ~/.pub-cache/hosted/

echo "🤖 6. Cleaning Android & SDKMAN..."
rm -rf ~/.gradle/caches/
if [ "$OS" = "Darwin" ]; then
  ANDROID_SDK="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
else
  ANDROID_SDK="${ANDROID_HOME:-$HOME/Android/Sdk}"
fi
if [ -d "$ANDROID_SDK" ]; then
  rm -rf "$ANDROID_SDK/system-images"
  rm -rf "$ANDROID_SDK/.downloadIntermediates" "$ANDROID_SDK/.temp"
fi
rm -rf ~/.android/avd
if [ -d ~/.sdkman/tmp ]; then
  rm -rf ~/.sdkman/tmp/*
fi

echo "🦀 7. Cleaning Rust (Cargo)..."
rm -rf ~/.cargo/registry/cache
rm -rf ~/.cargo/registry/src
rm -rf ~/.cargo/git/checkouts
rm -rf ~/.cargo/git/db

echo "🐹 8. Cleaning Go..."
if command -v go >/dev/null 2>&1; then
  go clean -cache
fi

echo "🐍 9. Cleaning Python (pip & uv)..."
pip cache purge 2>/dev/null
uv cache clean 2>/dev/null
if [ "$OS" = "Darwin" ]; then
  rm -rf ~/Library/Caches/pip
  rm -rf ~/Library/Caches/uv
else
  rm -rf ~/.cache/pip
  rm -rf ~/.cache/uv
fi

echo "🍺 10. Cleaning Homebrew..."
if command -v brew >/dev/null 2>&1; then
  brew cleanup --prune=all
fi

echo "✨ Cleanup completed successfully!"
