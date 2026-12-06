#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$HOME/nixos-config"
cd "$REPO_DIR"

echo "=== 1. Checking Proton-CachyOS releases ==="
python3 "$REPO_DIR/scripts/update-proton-cachyos.py" "$REPO_DIR/pkgs/proton-cachyos.nix"

echo "=== 2. Updating flake inputs ==="
nix flake update

echo "=== 3. Rebuilding NixOS (#ZeteonMK3) ==="
sudo nixos-rebuild switch --flake "$REPO_DIR#ZeteonMK3"

echo "=== 4. Committing and pushing updates ==="
git add flake.lock pkgs/proton-cachyos.nix
if ! git diff --cached --quiet; then
  git commit -m "chore: update flake inputs and proton-cachyos"
  git push
else
  echo "Nothing changed to commit."
fi
