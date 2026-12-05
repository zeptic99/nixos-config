#!/usr/bin/env bash
set -euo pipefail

mkdir -p "$HOME/.config/hypr" "$HOME/.cache"
export PATH="/run/current-system/sw/bin:$HOME/.nix-profile/bin:$PATH"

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

launch_vr_apps() {
  systemctl --user start wivrn 2>/dev/null || true

  if command -v wivrn-dashboard >/dev/null 2>&1; then
    if ! pgrep -x wivrn-dashboard >/dev/null 2>&1; then
      nohup wivrn-dashboard </dev/null >/dev/null 2>&1 &
      disown || true
    fi
  fi

  if command -v steam >/dev/null 2>&1; then
    if ! pgrep -x steam >/dev/null 2>&1; then
      nohup steam </dev/null >/dev/null 2>&1 &
      disown || true
    fi
  fi
}

# Already in Gaming Mode: avoid restarting Hyprland, just apply LACT VR profile and launch apps
if [ ! -f "$HOME/.cache/mining-mode-active" ]; then
  command -v notify-send >/dev/null 2>&1 && \
    notify-send "VR Mode (RX 9070 XT)" "Already in Gaming Mode: setting LACT VR profile & opening WiVRn + Steam..." || true

  rm -f "$HOME/.cache/vr-mode-pending"
  set_lact_profile "vr"
  launch_vr_apps
  exit 0
fi

# Currently in Mining Mode: run full Gaming Mode transition + flag Hyprland to open WiVRn & Steam on start
command -v notify-send >/dev/null 2>&1 && \
  notify-send "VR Mode (RX 9070 XT)" "Stopping pearl-miner, switching to 9070 XT, setting LACT VR profile & opening WiVRn + Steam..." || true

rm -f "$HOME/.cache/mining-mode-active"
systemctl --user stop pearl-miner || true

for _ in {1..10}; do
  systemctl --user is-active --quiet pearl-miner || break
  sleep 0.5
done

set_lact_profile "vr"

cat > "$HOME/.config/hypr/gpu-mode.env" <<'ENV'
export AQ_DRM_DEVICES=/dev/dri/dgpu:/dev/dri/igpu
export MESA_VK_DEVICE_SELECT="1002:7550"
export MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE=1
export DRI_PRIME="pci-0000_03_00_0"
ENV

touch "$HOME/.cache/vr-mode-pending"
touch "$HOME/.cache/hypr-switch-pending"

LIVE_SIG="$(systemctl --user show-environment | sed -n 's/^HYPRLAND_INSTANCE_SIGNATURE=//p' || true)"
[ -n "$LIVE_SIG" ] && export HYPRLAND_INSTANCE_SIGNATURE="$LIVE_SIG"

hyprctl dispatch 'hl.dsp.exit()'
