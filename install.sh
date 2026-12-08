#!/usr/bin/env bash
# Install all default Antigravity skills and plugins on macOS / Linux
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_SKILLS="$HOME/.gemini/config/skills"
TARGET_PLUGINS="$HOME/.gemini/config/plugins"

mkdir -p "$TARGET_SKILLS" "$TARGET_PLUGINS"

if [ -d "$REPO_ROOT/skills" ]; then
  for dir in "$REPO_ROOT/skills"/*/; do
    [ -d "$dir" ] || continue
    name="$(basename "$dir")"
    rm -rf "$TARGET_SKILLS/$name"
    cp -r "$dir" "$TARGET_SKILLS/$name"
    echo "[OK] Installed skill: $name -> $TARGET_SKILLS/$name"
  done
fi

if [ -d "$REPO_ROOT/plugins" ]; then
  for dir in "$REPO_ROOT/plugins"/*/; do
    [ -d "$dir" ] || continue
    name="$(basename "$dir")"
    rm -rf "$TARGET_PLUGINS/$name"
    cp -r "$dir" "$TARGET_PLUGINS/$name"
    echo "[OK] Installed plugin: $name -> $TARGET_PLUGINS/$name"
  done
fi

echo ""
echo "All default skills and plugins installed successfully!"
