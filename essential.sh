#!/bin/bash
set -e

# main machine fedora
if [ ! -f /etc/yum.repos.d/terra.repo ]; then
  sudo dnf install -y --nogpgcheck --repofrompath 'terra,https://repos.fyralabs.com/terra$releasever' terra-release
fi
sudo dnf install -y git tmux stow neovim alacritty ghostty ripgrep fzf jq unzip gh tree-sitter-cli gcc gcc-c++ make android-tools
sudo dnf install -y fedora-workstation-repositories
sudo dnf install -y --enablerepo=google-chrome google-chrome-stable

# Full media codecs (H.264/HEVC/VA-API) for native browsers
if ! rpm -q rpmfusion-free-release >/dev/null 2>&1; then
  sudo dnf install -y \
    "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" \
    "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm"
fi
sudo dnf install -y --allowerasing ffmpeg mesa-va-drivers-freeworld openh264 mozilla-openh264

# Zen Browser (native tarball, no flatpak)
mkdir -p "$HOME/.local/share" "$HOME/.local/bin" "$HOME/.local/share/applications"
rm -rf "$HOME/.local/share/zen"
curl -fsSL https://github.com/zen-browser/desktop/releases/latest/download/zen.linux-x86_64.tar.xz | tar -xJ -C "$HOME/.local/share"
ln -sf "$HOME/.local/share/zen/zen" "$HOME/.local/bin/zen"
cat > "$HOME/.local/share/applications/zen.desktop" <<EOF
[Desktop Entry]
Name=Zen Browser
Comment=Experience tranquillity while browsing the web without people tracking you!
Keywords=web;browser;internet
Exec=$HOME/.local/share/zen/zen %u
Icon=$HOME/.local/share/zen/browser/chrome/icons/default/default128.png
Terminal=false
StartupNotify=true
StartupWMClass=zen
NoDisplay=false
Type=Application
MimeType=text/html;text/xml;application/xhtml+xml;application/vnd.mozilla.xul+xml;text/mml;x-scheme-handler/http;x-scheme-handler/https;
Categories=Network;WebBrowser;
Actions=new-window;new-blank-window;new-private-window;profile-manager-window;
[Desktop Action new-window]
Name=Open a New Window
Exec=$HOME/.local/share/zen/zen --new-window %u
[Desktop Action new-blank-window]
Name=Open a New Blank Window
Exec=$HOME/.local/share/zen/zen --blank-window %u
[Desktop Action new-private-window]
Name=Open a New Private Window
Exec=$HOME/.local/share/zen/zen --private-window %u
[Desktop Action profile-manager-window]
Name=Open the Profile Manager
Exec=$HOME/.local/share/zen/zen --ProfileManager
EOF

git config --global user.email "carlesoctavianus@tuta.io" 
git config --global user.name "carlesoctav"               
git config --global push.recurseSubmodules on-demand
git config --global submodule.recurse true

curl -LsSf https://astral.sh/uv/install.sh | sh
curl -f https://zed.dev/install.sh | sh
curl https://mise.run | sh
# curl -fsSL https://opencode.ai/install | bash
# curl -fsSL https://dev.meta.ai/install.sh | bash
curl -fsSL https://antigravity.google/cli/install.sh | bash
curl -fsSL https://raw.githubusercontent.com/raine/aven/main/scripts/install | bash
curl -fsSL https://raw.githubusercontent.com/raine/workmux/main/scripts/install.sh | bash
curl https://install.duckdb.org | bash

./ibm_fonts.sh


./zenmode.sh
./sioyek.sh



if [ ! -f /etc/yum.repos.d/docker-ce.repo ]; then
  sudo dnf config-manager addrepo --from-repofile https://download.docker.com/linux/fedora/docker-ce.repo
fi
sudo dnf install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
