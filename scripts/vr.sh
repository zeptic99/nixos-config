#!/usr/bin/env bash
set -euo pipefail

mkdir -p "$HOME/.config/hypr" "$HOME/.cache"
export PATH="/run/current-system/sw/bin:$HOME/.nix-profile/bin:$PATH"

notify() {
  if command -v notify-send >/dev/null 2>&1; then
    (timeout 2 notify-send "$@" >/dev/null 2>&1 || true) &
  fi
}

set_lact_profile() {
  local want="$1"
  local max_wait="${2:-12}"
  local matched="" current="" i
  command -v lact >/dev/null 2>&1 || return 0

  for ((i = 0; i < max_wait; i++)); do
    if lact cli list-gpus >/dev/null 2>&1 && lact cli profile list >/dev/null 2>&1; then
      break
    fi
    sleep 0.25
  done

  matched="$(lact cli profile list 2>/dev/null | grep -i -x -m1 -- "$want" || true)"
  [ -n "$matched" ] || matched="$want"

  for _ in 1 2 3 4 5; do
    lact cli profile set "$matched" >/dev/null 2>&1 || true
    current="$(lact cli profile get 2>/dev/null | tr -d '\r\n' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' || true)"
    if [ "${current,,}" = "${matched,,}" ]; then
      return 0
    fi
    sleep 0.3
  done
  return 0
}

stop_miner() {
  local state
  state="$(systemctl --user is-active pearl-miner 2>/dev/null || true)"
  if [ -n "$state" ] && [ "$state" != "inactive" ]; then
    systemctl --user stop pearl-miner 2>/dev/null || true
  fi
}

launch_vr_apps() {
  export MESA_VK_DEVICE_SELECT="1002:7550"
  export MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE=1
  export DRI_PRIME="pci-0000_03_00_0"
  export PRESSURE_VESSEL_IMPORT_OPENXR_1_RUNTIMES=1

  systemctl --user start wivrn 2>/dev/null || true

  if command -v wivrn-dashboard >/dev/null 2>&1; then
    if ! pgrep -f '(^|/)(\.)?wivrn-dashboard(-wrapped)?([[:space:]]|$)' >/dev/null 2>&1 && ! pgrep -x '.wivrn-dashboar' >/dev/null 2>&1; then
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

# Already on RX 9070 XT (Gaming Mode): skip Hyprland restart, just switch LACT to VR and launch apps
if [ ! -f "$HOME/.cache/mining-mode-active" ] && grep -q '/dev/dri/dgpu' "$HOME/.config/hypr/gpu-mode.env" 2>/dev/null; then
  notify "VR Mode (RX 9070 XT)" "Already in Gaming Mode: setting LACT VR profile & opening WiVRn + Steam..."
  rm -f "$HOME/.cache/vr-mode-pending"
  stop_miner
  set_lact_profile "VR" 12
  launch_vr_apps
  exit 0
fi

# Transitioning from Mining Mode -> VR Mode: full switch to RX 9070 XT + auto-launch VR apps on start
notify "VR Mode (RX 9070 XT)" "Stopping pearl-miner, switching to 9070 XT, setting LACT VR profile & opening WiVRn + Steam..."

rm -f "$HOME/.cache/mining-mode-active"
stop_miner
set_lact_profile "VR" 12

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
