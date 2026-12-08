#!/usr/bin/env bash
set -euo pipefail

SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SETUP_DIR/.." && pwd)"

# 1. Extra Fedora repos (Terra for Ghostty, RPM Fusion for codecs, Docker CE)
if [ ! -f /etc/yum.repos.d/terra.repo ]; then
  sudo dnf install -y --nogpgcheck --repofrompath 'terra,https://repos.fyralabs.com/terra$releasever' terra-release
fi

if ! rpm -q rpmfusion-free-release >/dev/null 2>&1; then
  sudo dnf install -y \
    "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" \
    "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm"
fi

if [ ! -f /etc/yum.repos.d/docker-ce.repo ]; then
  sudo dnf config-manager addrepo --from-repofile https://download.docker.com/linux/fedora/docker-ce.repo
fi

# 2. DNF packages from setup/packages.txt
grep -vE '^\s*(#|$)' "$SETUP_DIR/packages.txt" | xargs sudo dnf install -y --allowerasing
sudo dnf install -y --enablerepo=google-chrome google-chrome-stable
sudo systemctl enable --now docker

# 3. Git config
git config --global user.email "carlesoctavianus@tuta.io"
git config --global user.name "carlesoctav"
git config --global push.recurseSubmodules on-demand
git config --global submodule.recurse true

# 4. Upstream tools (CLI binaries, Zen Browser, Kanata, Sioyek)
"$SETUP_DIR/upstream.sh"

# 5. Stow dotfiles & apply KDE settings
stow --restow --no-folding -d "$REPO_ROOT" -t "$HOME" .
"$SETUP_DIR/kde.sh"
