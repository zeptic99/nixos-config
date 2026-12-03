#!/usr/bin/env bash
set -u
rm -f "$HOME/.cache/hypr-switch-pending"

HYPR_BIN="$(command -v start-hyprland || command -v Hyprland)"

# Seed default dGPU mode on first boot if gpu-mode.env does not exist yet
if [ ! -f "$HOME/.config/hypr/gpu-mode.env" ]; then
  mkdir -p "$HOME/.config/hypr"
  cat > "$HOME/.config/hypr/gpu-mode.env" <<'ENV'
export AQ_DRM_DEVICES=/dev/dri/dgpu:/dev/dri/igpu
ENV
fi

while true; do
  unset AQ_DRM_DEVICES MESA_VK_DEVICE_SELECT MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE DRI_PRIME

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

  "$HYPR_BIN"

  if [ -f "$HOME/.cache/hypr-switch-pending" ]; then
    rm -f "$HOME/.cache/hypr-switch-pending"
    sleep 1
    # Re-exec the rebuilt binary so nixos-rebuild updates take effect without a full logout
    if [ -x /run/current-system/sw/bin/hypr-launch ]; then
      exec /run/current-system/sw/bin/hypr-launch
    fi
  else
    break
  fi
done
