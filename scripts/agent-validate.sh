#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if [[ $# -ne 0 ]]; then
  echo "Usage: $0" >&2
  exit 2
fi

if [[ ! -f /etc/NIXOS ]]; then
  echo "Mac and standalone Home Manager targets are retired. Manage them with Mise; validate this flake on NixOS." >&2
  exit 1
fi

echo "→ Running nixfmt on all *.nix files..."
find . -name '*.nix' -not -path './.direnv/*' -print0 | xargs -0 nixfmt

echo "Format OK."

echo "→ nh os build -q --no-nom"
nh os build -q --no-nom
echo "Build OK. Apply: nh os switch"
