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
  notify-send "Gaming Mode (RX 9070 XT)" "Stopping pearl-miner, disabling HDMI & setting LACT Default profile..." || true

rm -f "$HOME/.cache/mining-mode-active" "$HOME/.cache/vr-mode-pending"
systemctl --user stop pearl-miner || true

for _ in {1..10}; do
  systemctl --user is-active --quiet pearl-miner || break
  sleep 0.5
done

set_lact_profile "Default"

cat > "$HOME/.config/hypr/gpu-mode.env" <<'ENV'
export AQ_DRM_DEVICES=/dev/dri/dgpu:/dev/dri/igpu
export MESA_VK_DEVICE_SELECT="1002:7550"
export MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE=1
export DRI_PRIME="pci-0000_03_00_0"
ENV

touch "$HOME/.cache/hypr-switch-pending"

LIVE_SIG="$(systemctl --user show-environment | sed -n 's/^HYPRLAND_INSTANCE_SIGNATURE=//p' || true)"
[ -n "$LIVE_SIG" ] && export HYPRLAND_INSTANCE_SIGNATURE="$LIVE_SIG"

hyprctl dispatch 'hl.dsp.exit()'
