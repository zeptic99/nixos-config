#!/usr/bin/env bash
set -euo pipefail

mkdir -p "$HOME/.config/hypr" "$HOME/.cache"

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

stop_vr_stack() {
  local dash_re='(^|/)(\.)?wivrn-dashboard(-wrapped)?([[:space:]]|$)'
  local srv_re='(^|/)(\.)?(start-)?wivrn-server(-wrapped)?([[:space:]]|$)'
  local wayvr_re='(^|/)(\.)?wayvr(-wrapped)?([[:space:]]|$)'

  systemctl --user stop wivrn 2>/dev/null || true
  pkill -TERM -f "$dash_re" 2>/dev/null || true
  pkill -TERM -x '.wivrn-dashboar' 2>/dev/null || true
  pkill -TERM -f "$srv_re" 2>/dev/null || true
  pkill -TERM -f "$wayvr_re" 2>/dev/null || true
  pkill -TERM -f '/share/lovr-playspace' 2>/dev/null || true

  for _ in {1..10}; do
    if ! pgrep -f "$dash_re" >/dev/null 2>&1        && ! pgrep -x '.wivrn-dashboar' >/dev/null 2>&1        && ! pgrep -f "$srv_re" >/dev/null 2>&1; then
      break
    fi
    sleep 0.15
  done

  pkill -KILL -f "$dash_re" 2>/dev/null || true
  pkill -KILL -x '.wivrn-dashboar' 2>/dev/null || true
  pkill -KILL -f "$srv_re" 2>/dev/null || true
}

stop_miner() {
  local state
  state="$(systemctl --user is-active pearl-miner 2>/dev/null || true)"
  if [ -n "$state" ] && [ "$state" != "inactive" ]; then
    systemctl --user stop pearl-miner 2>/dev/null || true
  fi
}

# Already on RX 9070 XT (e.g. VR -> Gaming or already Gaming): skip Hyprland restart
if [ ! -f "$HOME/.cache/mining-mode-active" ] && grep -q '/dev/dri/dgpu' "$HOME/.config/hypr/gpu-mode.env" 2>/dev/null; then
  notify "Gaming Mode (RX 9070 XT)" "Closing WiVRn & switching LACT profile to Default..."
  rm -f "$HOME/.cache/vr-mode-pending"
  stop_vr_stack
  stop_miner
  set_lact_profile "Default" 12
  exit 0
fi

# Transitioning from Mining Mode -> Gaming Mode: full switch to RX 9070 XT
notify "Gaming Mode (RX 9070 XT)" "Stopping pearl-miner, disabling HDMI & setting LACT Default profile..."

rm -f "$HOME/.cache/mining-mode-active" "$HOME/.cache/vr-mode-pending"
stop_vr_stack
stop_miner
set_lact_profile "Default" 12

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
