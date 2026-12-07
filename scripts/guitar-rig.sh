#!/usr/bin/env bash
set -euo pipefail

# Usage:
#   guitar-rig            -> toggle default host (reaper, or GUITAR_HOST=rigroom)
#   guitar-rig reaper     -> toggle REAPER
#   guitar-rig rigroom    -> toggle RigRoom
#   guitar-rig off        -> force stop & restore PipeWire quantum/rate
HOST="${1:-${GUITAR_HOST:-reaper}}"
STATE_FILE="$HOME/.cache/guitar-rig-active"
QUANTUM="${GUITAR_QUANTUM:-64}"
RATE="${GUITAR_RATE:-48000}"

notify() {
  command -v notify-send >/dev/null 2>&1 && notify-send "Guitar Rig" "$1" || true
}

stop_rig() {
  pkill -x reaper 2>/dev/null || true
  pkill -f '[rR]ig[rR]oom' 2>/dev/null || true
  rm -f "$STATE_FILE"
  pw-metadata -n settings 0 clock.force-quantum 0 >/dev/null 2>&1 || true
  pw-metadata -n settings 0 clock.force-rate 0 >/dev/null 2>&1 || true
  notify "Closed guitar rig & restored automatic PipeWire buffer."
}

if [ "$HOST" = "off" ] || pgrep -x reaper >/dev/null 2>&1 || pgrep -f '[rR]ig[rR]oom' >/dev/null 2>&1; then
  stop_rig
  exit 0
fi

mkdir -p "$HOME/.cache"
touch "$STATE_FILE"

# Lock PipeWire to low-latency 48 kHz / 64 samples (~1.33 ms per buffer) on MOTU M2
pw-metadata -n settings 0 clock.force-rate "$RATE" >/dev/null 2>&1 || true
pw-metadata -n settings 0 clock.force-quantum "$QUANTUM" >/dev/null 2>&1 || true

export PIPEWIRE_RATE="$RATE"
export PIPEWIRE_QUANTUM="$QUANTUM/$RATE"
export PIPEWIRE_LATENCY="$QUANTUM/$RATE"

case "$HOST" in
  reaper)
    notify "Launching REAPER at ${QUANTUM}/${RATE} (PipeWire-JACK)..."
    exec pw-jack reaper
    ;;
  rigroom)
    notify "Launching RigRoom at ${QUANTUM}/${RATE} (PipeWire-JACK)..."
    exec pw-jack rigroom
    ;;
  *)
    echo "Unknown host: $HOST (use: reaper | rigroom | off)" >&2
    exit 1
    ;;
esac
