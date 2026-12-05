#!/usr/bin/env bash
set -u

mkdir -p "$HOME/.config/hypr" "$HOME/.cache"
rm -f "$HOME/.cache/hypr-switch-pending"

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

# Always boot into Mining Mode after shutdown/reboot.
# $XDG_RUNTIME_DIR lives on tmpfs and is cleared automatically on every reboot.
BOOT_MARKER="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/hypr-boot-initialized"
if [ "${HYPR_SWITCH_REEXEC:-0}" != "1" ] && [ ! -f "$BOOT_MARKER" ]; then
  rm -f "$HOME/.cache/vr-mode-pending"
  touch "$HOME/.cache/mining-mode-active"
  cat > "$HOME/.config/hypr/gpu-mode.env" <<'ENV'
export AQ_DRM_DEVICES=/dev/dri/igpu
export MESA_VK_DEVICE_SELECT="1002:164e"
export MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE=1
export DRI_PRIME="pci-0000_13_00_0"
ENV
  systemctl --user --no-block stop wivrn 2>/dev/null || true
  touch "$BOOT_MARKER"

  # Wait for lactd GPU init in the background so boot stays instant, then verify Mining sticks.
  # Aborts immediately if the user manually switches out of Mining Mode first.
  (
    for _ in {1..80}; do
      [ -f "$HOME/.cache/mining-mode-active" ] || exit 0
      if lact cli list-gpus >/dev/null 2>&1 && lact cli profile list >/dev/null 2>&1; then
        break
      fi
      sleep 0.25
    done
    [ -f "$HOME/.cache/mining-mode-active" ] || exit 0
    set_lact_profile "Mining" 20
    sleep 2
    [ -f "$HOME/.cache/mining-mode-active" ] || exit 0
    set_lact_profile "Mining" 8
  ) >/dev/null 2>&1 &
fi
unset HYPR_SWITCH_REEXEC

HYPR_BIN="$(command -v start-hyprland || command -v Hyprland)"

while true; do
  unset AQ_DRM_DEVICES MESA_VK_DEVICE_SELECT MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE DRI_PRIME

  # Clear stale GPU variables from systemd --user before importing the new mode
  systemctl --user unset-environment \
    AQ_DRM_DEVICES MESA_VK_DEVICE_SELECT MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE DRI_PRIME 2>/dev/null || true

  if [ -f "$HOME/.config/hypr/gpu-mode.env" ]; then
    set -a
    source "$HOME/.config/hypr/gpu-mode.env"
    set +a
  fi

  # Update BOTH D-Bus and systemd user activation environments
  dbus-update-activation-environment --systemd \
    AQ_DRM_DEVICES MESA_VK_DEVICE_SELECT MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE DRI_PRIME 2>/dev/null || true

  # Sync any surviving tmux server so new panes don't inherit the previous GPU mode
  if tmux info &>/dev/null; then
    for var in AQ_DRM_DEVICES MESA_VK_DEVICE_SELECT MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE DRI_PRIME; do
      if [ -n "${!var:-}" ]; then
        tmux set-environment -g "$var" "${!var}"
      else
        tmux set-environment -gu "$var"
      fi
    done
  fi

  # Only start/restart WiVRn when entering VR Mode; keep it stopped in Mining and plain Gaming Mode
  if [ -f "$HOME/.cache/mining-mode-active" ]; then
    systemctl --user --no-block stop wivrn 2>/dev/null || true
  elif [ -f "$HOME/.cache/vr-mode-pending" ]; then
    systemctl --user --no-block restart wivrn 2>/dev/null || true
  else
    systemctl --user --no-block stop wivrn 2>/dev/null || true
  fi

  "$HYPR_BIN"

  if [ -f "$HOME/.cache/hypr-switch-pending" ]; then
    rm -f "$HOME/.cache/hypr-switch-pending"
    sleep 1
    # Re-exec the rebuilt binary so nixos-rebuild updates take effect without a full logout
    if [ -x /run/current-system/sw/bin/hypr-launch ]; then
      HYPR_SWITCH_REEXEC=1 exec /run/current-system/sw/bin/hypr-launch
    fi
  else
    break
  fi
done
