#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$HOME/.config/best-setup-backups/$STAMP"
DRY_RUN=0

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
  esac
done

ask() {
  local prompt="$1" default="${2:-y}" reply
  if [ "$default" = "y" ]; then
    read -r -p "$prompt [Y/n] " reply || true
    reply="${reply:-y}"
  else
    read -r -p "$prompt [y/N] " reply || true
    reply="${reply:-n}"
  fi
  [[ "$reply" =~ ^[Yy]$ ]]
}

run_cmd() {
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "🧪 [dry-run] $*"
  else
    "$@"
  fi
}

backup_path() {
  local target="$1"
  if [ -e "$target" ] || [ -L "$target" ]; then
    run_cmd mkdir -p "$BACKUP_DIR"
    run_cmd mv "$target" "$BACKUP_DIR/"
    echo "📦 Backed up $(basename "$target") -> $BACKUP_DIR"
  fi
}

echo "✨ Best-Setup-Ever Installer (finalized edition) ✨"
[ "$DRY_RUN" -eq 1 ] && echo "🧪 Dry-run mode active — no files will be modified."
echo "🛡️  Safe mode: NO startx/X11/GPU/WM overrides are touched."

SRC_DIR="$ROOT/Linux/omalauncher/config"
[ -d "$SRC_DIR" ] || SRC_DIR="$ROOT/Linux (other)/omalauncher/config"

for app in fish micro tmux fastfetch; do
  if [ -d "$SRC_DIR/$app" ] && ask "Install $app config?"; then
    backup_path "$HOME/.config/$app"
    run_cmd mkdir -p "$HOME/.config/$app"
    run_cmd cp -r "$SRC_DIR/$app/." "$HOME/.config/$app/"
    echo "✅ Installed $app"
  fi
done

if [ -f "$ROOT/credits.md" ] && ask "Print Hall of Fame (credits.md)?" "n"; then
  echo "---"
  cat "$ROOT/credits.md"
  echo "---"
fi

echo "🎉 All done! Backups (if any): $BACKUP_DIR"
