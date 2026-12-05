#!/usr/bin/env bash
set -euo pipefail

mkdir -p "$HOME/.config/hypr" "$HOME/.cache"

set_lact_profile() {
  local want="$1"
  local matched=""
  if command -v lact >/dev/null 2>&1; then
    matched="$(lact cli profile list 2>/dev/null | grep -i -x -- "$want" | head -n1 || true)"
    if [ -n "$matched" ]; then
      lact cli profile set "$matched" || true
    else
      lact cli profile set "$want" || true
    fi
  fi
}

command -v notify-send >/dev/null 2>&1 && \
  notify-send "Mining Mode (RX 9070 XT)" "Switching Hyprland to iGPU (HDMI), disabling DP-1 & setting LACT mining profile..." || true

cat > "$HOME/.config/hypr/gpu-mode.env" <<'ENV'
export AQ_DRM_DEVICES=/dev/dri/igpu
export MESA_VK_DEVICE_SELECT="1002:164e"
export MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE=1
export DRI_PRIME="pci-0000_13_00_0"
ENV

pkill -x sunshine 2>/dev/null || true
pkill -x wivrn-dashboard 2>/dev/null || true
systemctl --user stop wivrn 2>/dev/null || true

rm -f "$HOME/.cache/vr-mode-pending"
touch "$HOME/.cache/mining-mode-active"
touch "$HOME/.cache/hypr-switch-pending"

set_lact_profile "Mining"

LIVE_SIG="$(systemctl --user show-environment | sed -n 's/^HYPRLAND_INSTANCE_SIGNATURE=//p' || true)"
[ -n "$LIVE_SIG" ] && export HYPRLAND_INSTANCE_SIGNATURE="$LIVE_SIG"

hyprctl dispatch 'hl.dsp.exit()'
