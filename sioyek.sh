#!/usr/bin/env bash
set -euo pipefail

# Use askpass when SUDO_ASKPASS is provided by the caller
if [ -n "${SUDO_ASKPASS:-}" ]; then
  sudo() { command sudo -A "$@"; }
fi

pkgs=(
  gcc gcc-c++ make cmake ninja-build
  qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtsvg-devel qt6-qtspeech-devel
  harfbuzz-devel sqlite-devel zlib-ng-compat-devel libglvnd-devel
  libX11-devel libXi-devel libXrandr-devel mesa-libGLU-devel
)

if ! rpm -q "${pkgs[@]}" >/dev/null 2>&1; then
  sudo dnf install -y "${pkgs[@]}"
fi

SIOYEK_SRC=$(mktemp -d)
trap 'rm -rf "${SIOYEK_SRC}"' EXIT

git clone --depth 1 --recurse-submodules --shallow-submodules -b development \
  https://github.com/ahrm/sioyek.git "${SIOYEK_SRC}"

cd "${SIOYEK_SRC}"
CC=/usr/bin/gcc CXX=/usr/bin/g++ make -C mupdf USE_SYSTEM_HARFBUZZ=yes -j"$(nproc)"
cmake -B build -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_C_COMPILER=/usr/bin/gcc \
  -DCMAKE_CXX_COMPILER=/usr/bin/g++
cmake --build build -j"$(nproc)"

# Remove any prior AppImage install so /usr/bin/sioyek takes precedence
rm -f \
  "$HOME/.local/bin/sioyek" \
  "$HOME/.local/share/sioyek/Sioyek-x86_64.AppImage" \
  "$HOME/.local/share/sioyek/sioyek-icon-linux.png" \
  "$HOME/.local/share/applications/sioyek.desktop"

sudo cmake --install build
update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
