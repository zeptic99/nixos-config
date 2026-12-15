#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$HOME/nixos-config"
ACTION="switch"

if [ "${1:-}" = "--boot" ]; then
  ACTION="boot"
elif [ -n "${1:-}" ]; then
  echo "Usage: nix-update [--boot]" >&2
  exit 1
fi

sudo -v
cd "$REPO_DIR"

echo "=== 1. Checking Proton-CachyOS and BzMiner releases ==="
python3 "$REPO_DIR/scripts/update-custom-pkgs.py" "$REPO_DIR"

echo "=== 2. Updating flake inputs ==="
nix flake update

echo "=== 3. Rebuilding NixOS (#ZeteonMK3, action=${ACTION}) ==="
sudo nixos-rebuild "$ACTION" --flake "$REPO_DIR#ZeteonMK3"

echo "=== 4. Committing and pushing updates ==="
git add flake.lock pkgs/proton-cachyos.nix pkgs/bzminer.nix
if ! git diff --cached --quiet; then
  git commit -m "chore: update flake inputs, proton-cachyos, and bzminer"
  git push
else
  echo "Already up to date; nothing to commit."
fi
