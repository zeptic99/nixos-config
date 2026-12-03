#!/usr/bin/env bash
set -euo pipefail

mkdir -p "$HOME/.config/hypr" "$HOME/.cache"

command -v notify-send >/dev/null 2>&1 && \
  notify-send "Gaming Mode (RX 9070 XT)" "Stopping pearl-miner & returning display to 9070 XT..." || true

rm -f "$HOME/.cache/mining-mode-active"
systemctl --user stop pearl-miner || true

for _ in {1..10}; do
  systemctl --user is-active --quiet pearl-miner || break
  sleep 0.5
done

# Optional bonus (after basic toggle works):
# lact cli profile set Default || true

cat > "$HOME/.config/hypr/gpu-mode.env" <<'ENV'
export AQ_DRM_DEVICES=/dev/dri/dgpu:/dev/dri/igpu
export MESA_VK_DEVICE_SELECT="1002:7550"
export MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE=1
export DRI_PRIME="pci-0000_03_00_0"
ENV

touch "$HOME/.cache/hypr-switch-pending"

# Optional bonus (after basic toggle works):
# ddcutil setvcp 60 0x11 || true   # Switch 321URX to HDMI (dGPU) once HDMI 2.1 cable arrives

LIVE_SIG="$(systemctl --user show-environment | sed -n 's/^HYPRLAND_INSTANCE_SIGNATURE=//p' || true)"
[ -n "$LIVE_SIG" ] && export HYPRLAND_INSTANCE_SIGNATURE="$LIVE_SIG"

hyprctl dispatch 'hl.dsp.exit()'
