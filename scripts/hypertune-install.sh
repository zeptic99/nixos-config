#!/usr/bin/env bash
set -euo pipefail

# Dedicated 64-bit Wine prefix for HyperTune METAL V2 / 1.3 (yabridge CLAP/VST3)
export WINEPREFIX="$HOME/.wine-guitar"
export WINEARCH="win64"

if [ "${1:-}" = "" ]; then
  echo "Usage: hypertune-install /path/to/HyperTune_Installer.exe"
  echo "   or: hypertune-install --sync   (re-sync yabridge paths only)"
  exit 1
fi

if [ "$1" != "--sync" ]; then
  if [ ! -d "$WINEPREFIX" ]; then
    echo "Initializing $WINEPREFIX..."
    wineboot -u
    wineserver -w
  fi
  echo "Running installer: $1"
  wine "$1"
  wineserver -w
fi

CLAP_DIR="$WINEPREFIX/drive_c/Program Files/Common Files/CLAP"
VST3_DIR="$WINEPREFIX/drive_c/Program Files/Common Files/VST3"
mkdir -p "$CLAP_DIR" "$VST3_DIR"

yabridgectl add "$CLAP_DIR"
yabridgectl add "$VST3_DIR"
yabridgectl sync --prune
yabridgectl status
