#!/usr/bin/env bash
set -euo pipefail

SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SETUP_DIR/.." && pwd)"

# --- 1. Upstream CLI installers ---
command -v uv >/dev/null 2>&1      || curl -LsSf https://astral.sh/uv/install.sh | sh
command -v zed >/dev/null 2>&1     || curl -fsSL https://zed.dev/install.sh | sh
command -v mise >/dev/null 2>&1    || curl -fsSL https://mise.run | sh
command -v agy >/dev/null 2>&1     || curl -fsSL https://antigravity.google/cli/install.sh | bash
command -v aven >/dev/null 2>&1    || curl -fsSL https://raw.githubusercontent.com/raine/aven/main/scripts/install | bash
command -v workmux >/dev/null 2>&1 || curl -fsSL https://raw.githubusercontent.com/raine/workmux/main/scripts/install.sh | bash
[ -x "$HOME/.duckdb/cli/latest/duckdb" ] || curl -fsSL https://install.duckdb.org | bash

# --- 2. Kanata (SpaceFN keyboard remapper systemd service) ---
if [ ! -x /usr/local/bin/kanata ]; then
  TMP=$(mktemp -d)
  trap 'rm -rf "$TMP"' EXIT
  URL=$(curl -fsSL https://api.github.com/repos/jtroo/kanata/releases/latest \
    | jq -r '.assets[] | select(.name | test("linux-binaries-x64.*\\.zip$")) | .browser_download_url' | head -n1)
  curl -fsSL "$URL" -o "$TMP/kanata.zip"
  unzip -q "$TMP/kanata.zip" -d "$TMP/out"
  sudo install -m 0755 "$TMP/out/kanata_linux_x64" /usr/local/bin/kanata
fi

sudo tee /etc/systemd/system/kanata.service >/dev/null <<EOF
[Unit]
Description=Kanata keyboard remapper
Documentation=https://github.com/jtroo/kanata

[Service]
Type=simple
ExecStart=/usr/local/bin/kanata --cfg $HOME/.config/kanata/kanata.kbd
Restart=on-failure
RestartSec=1

[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now kanata.service

# --- 3. Zen Browser (tarball; wrapper, desktop entry, policies.json & profile are stowed) ---
ZEN_DIR="$HOME/.local/share/zen"
mkdir -p "$HOME/.local/share" "$HOME/.config/zen/default"

if [ ! -x "$ZEN_DIR/zen" ]; then
  curl -fsSL https://github.com/zen-browser/desktop/releases/latest/download/zen.linux-x86_64.tar.xz \
    | tar -xJ -C "$HOME/.local/share"
fi

# fx-autoconfig bootstrap & live userChrome.css hot-reload symlinks (relative, stow-compatible)
mkdir -p "$ZEN_DIR/defaults/pref" \
  "$HOME/.config/zen/default/chrome/utils" \
  "$HOME/.config/zen/default/chrome/JS"
for rel in \
  .local/share/zen/config.js \
  .local/share/zen/defaults/pref/config-prefs.js \
  .config/zen/default/chrome/utils/chrome.manifest \
  .config/zen/default/chrome/utils/boot.sys.mjs \
  .config/zen/default/chrome/JS/userchrome-hotreload.sys.mjs; do
  dst="$HOME/$rel"
  ln -sfn "$(realpath --relative-to="$(dirname "$dst")" "$REPO_ROOT/$rel")" "$dst"
done

# --- 4. Matugen + Papirus-Colors + KDE Plasma plasmoids ---
if [ ! -x /usr/local/bin/matugen ]; then
  TMP=$(mktemp -d)
  URL=$(curl -fsSL https://api.github.com/repos/InioX/matugen/releases/latest \
    | jq -r '.assets[] | select(.name | test("x86_64\\.tar\\.gz$")) | .browser_download_url' | head -n1)
  curl -fsSL "$URL" -o "$TMP/matugen.tar.gz"
  tar -xzf "$TMP/matugen.tar.gz" -C "$TMP"
  sudo install -m 0755 "$(find "$TMP" -type f -name matugen | head -n1)" /usr/local/bin/matugen
  rm -rf "$TMP"
fi

if [ ! -d "$HOME/.local/share/icons/Papirus-Colors-Dark" ]; then
  mkdir -p "$HOME/.local/share/icons"
  TMP=$(mktemp -d)
  curl -fsSL https://github.com/varlesh/papirus-colors/archive/refs/heads/main.tar.gz | tar -xz -C "$TMP"
  cp -a "$TMP"/papirus-colors-main/Papirus-Colors "$TMP"/papirus-colors-main/Papirus-Colors-Dark "$HOME/.local/share/icons/"
  rm -rf "$TMP"
fi

# Directory symlinks (KF6 KPackage rejects per-file symlinks from stow --no-folding)
mkdir -p "$HOME/.local/share/plasma/plasmoids"
for plasmoid in org.carlesoctav.matugen org.carlesoctav.wallpaper; do
  ln -sfn "$REPO_ROOT/.local/share/plasma/plasmoids/$plasmoid" \
    "$HOME/.local/share/plasma/plasmoids/$plasmoid"
done

if [ -e "$HOME/.config/systemd/user/matugen-kde.path" ]; then
  systemctl --user daemon-reload
  systemctl --user enable --now matugen-kde.path
fi

# --- 5. Sioyek (source build if not installed) ---
if [ ! -x /usr/bin/sioyek ]; then
  "$SETUP_DIR/utils/sioyek.sh"
fi
