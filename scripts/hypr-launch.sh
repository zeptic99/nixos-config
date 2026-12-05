#!/usr/bin/env bash
set -u

mkdir -p "$HOME/.config/hypr" "$HOME/.cache"
rm -f "$HOME/.cache/hypr-switch-pending"

set_lact_profile() {
  local want="$1"
  local matched=""
  if command -v lact >/dev/null 2>&1; then
    for _ in {1..25}; do
      if lact cli profile list >/dev/null 2>&1; then
        break
      fi
      sleep 0.2
    done
    matched="$(lact cli profile list 2>/dev/null | grep -i -x -- "$want" | head -n1 || true)"
    if [ -n "$matched" ]; then
      lact cli profile set "$matched" || true
    else
      lact cli profile set "$want" || true
    fi
  fi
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
  systemctl --user stop wivrn 2>/dev/null || true
  set_lact_profile "Mining"
  touch "$BOOT_MARKER"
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

  # Keep WiVRn stopped in Mining Mode; restart it on the RX 9070 XT in Gaming/VR Mode
  if [ -f "$HOME/.cache/mining-mode-active" ]; then
    systemctl --user stop wivrn 2>/dev/null || true
  else
    systemctl --user --no-block restart wivrn 2>/dev/null || true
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
