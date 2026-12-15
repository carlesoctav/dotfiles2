#!/usr/bin/env bash
set -euo pipefail

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

(cd "$TMP" && curl -fsSL https://labs.iximiuz.com/cli/install.sh | bash)

mkdir -p "$HOME/.local/bin"
ln -sfn "$HOME/.iximiuz/labctl/bin/labctl" "$HOME/.local/bin/labctl"
