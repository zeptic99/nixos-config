#!/usr/bin/env bash
set -euo pipefail

# Usage:
#   guitar-rig            -> toggle default host (reaper) + auto-patch MOTU M2 -> REAPER -> output
#   guitar-rig reaper     -> toggle REAPER
#   guitar-rig rigroom    -> toggle RigRoom
#   guitar-rig patch      -> re-apply the PipeWire patch to an already-running REAPER
#   guitar-rig off        -> force stop & restore PipeWire quantum/rate
#
# Output target:
#   GUITAR_OUT_MODE=speakers  -> USB Audio Speakers (playback_AUX0 / playback_AUX1) [current default]
#   GUITAR_OUT_MODE=motu      -> M Series Pro / MOTU M2 (playback_AUX0 / playback_AUX1)
HOST="${1:-${GUITAR_HOST:-reaper}}"
OUT_MODE="${GUITAR_OUT_MODE:-speakers}"
STATE_FILE="$HOME/.cache/guitar-rig-active"
QUANTUM="${GUITAR_QUANTUM:-64}"
RATE="${GUITAR_RATE:-48000}"

notify() {
  command -v notify-send >/dev/null 2>&1 && notify-send "Guitar Rig" "$1" || true
}

reset_pipewire() {
  rm -f "$STATE_FILE"
  pw-metadata -n settings 0 clock.force-quantum 0 >/dev/null 2>&1 || true
  pw-metadata -n settings 0 clock.force-rate 0 >/dev/null 2>&1 || true
}

patch_reaper() {
  local mode="$1"
  local timeout="${2:-20}"

  python3 - "$mode" "$timeout" <<'PY'
import json, re, subprocess, sys, time

out_mode = sys.argv[1]
timeout = float(sys.argv[2])

in_node_re = r"M Series Pro|MOTU[_ ]?M2"
if out_mode == "motu":
    out_node_re = r"M Series Pro|MOTU[_ ]?M2"
    out_l, out_r = "playback_AUX0", "playback_AUX1"
else:
    out_node_re = r"USB Audio Speakers|Generic_USB_Audio.*Speaker"
    out_l, out_r = "playback_AUX0", "playback_AUX1"

desired_specs = [
    (in_node_re,  "capture_AUX0", r"^REAPER$", "in1"),
    (in_node_re,  "capture_AUX1", r"^REAPER$", "in2"),
    (r"^REAPER$", "out1",         out_node_re, out_l),
    (r"^REAPER$", "out2",         out_node_re, out_r),
]

def dump_graph():
    raw = subprocess.check_output(["pw-dump"], text=True)
    objs = json.loads(raw)
    nodes = {}
    ports = []
    links = set()

    for o in objs:
        t = o.get("type")
        info = o.get("info") or {}
        props = info.get("props") or {}
        if t == "PipeWire:Interface:Node":
            labels = [
                str(props.get(k, ""))
                for k in ("node.name", "node.description", "node.nick", "application.name")
                if props.get(k)
            ]
            nodes[o["id"]] = {
                "name": str(props.get("node.name", "")),
                "labels": labels,
            }
        elif t == "PipeWire:Interface:Port":
            direction = str(info.get("direction") or props.get("port.direction") or "").lower()
            ports.append({
                "id": o["id"],
                "node_id": props.get("node.id"),
                "name": str(props.get("port.name", "")),
                "direction": direction,
            })
        elif t == "PipeWire:Interface:Link":
            out_p = info.get("output-port-id") or props.get("link.output.port")
            in_p = info.get("input-port-id") or props.get("link.input.port")
            if out_p is not None and in_p is not None:
                links.add((int(out_p), int(in_p)))

    return nodes, ports, links

def find_port(nodes, ports, node_re, port_name, dir_prefix):
    for p in ports:
        if p["name"] != port_name or not p["direction"].startswith(dir_prefix):
            continue
        node = nodes.get(p["node_id"])
        if not node:
            continue
        if any(re.search(node_re, lbl, re.I) for lbl in node["labels"]):
            return p["id"], f'{node["name"]}:{p["name"]}'
    return None, None

def apply_once():
    nodes, ports, links = dump_graph()
    resolved = []
    for src_re, src_p, dst_re, dst_p in desired_specs:
        sid, sname = find_port(nodes, ports, src_re, src_p, "out")
        did, dname = find_port(nodes, ports, dst_re, dst_p, "in")
        if sid is None or did is None:
            return None
        resolved.append((sid, sname, did, dname))

    reaper_port_ids = {
        p["id"]
        for p in ports
        if p["node_id"] in nodes
        and any(re.search(r"^REAPER$", lbl, re.I) for lbl in nodes[p["node_id"]]["labels"])
    }
    desired_pairs = {(sid, did) for sid, _, did, _ in resolved}

    # Remove only stale/wrong links attached to REAPER (leave desktop audio -> speakers intact)
    for out_p, in_p in links:
        if (out_p in reaper_port_ids or in_p in reaper_port_ids) and (out_p, in_p) not in desired_pairs:
            subprocess.run(["pw-link", "-d", str(out_p), str(in_p)], stderr=subprocess.DEVNULL)

    # Create any missing target links
    for sid, sname, did, dname in resolved:
        if (sid, did) not in links:
            subprocess.run(["pw-link", str(sid), str(did)], stderr=subprocess.DEVNULL)

    return resolved

deadline = time.monotonic() + timeout
matched = None
while time.monotonic() < deadline:
    matched = apply_once()
    if matched is not None:
        # Re-check once after 1s in case WirePlumber or REAPER adjusted links during startup
        time.sleep(1.0)
        matched = apply_once() or matched
        break
    time.sleep(0.25)

if matched is None:
    print("ERROR: Timed out waiting for REAPER, MOTU M2, or speaker PipeWire ports.", file=sys.stderr)
    sys.exit(1)

for _, sname, _, dname in matched:
    print(f"Linked: {sname} -> {dname}")
PY
}

stop_rig() {
  pkill -x reaper 2>/dev/null || true
  pkill -f '[rR]ig[rR]oom' 2>/dev/null || true
  reset_pipewire
  notify "Closed guitar rig & restored automatic PipeWire buffer."
}

if [ "$HOST" = "patch" ]; then
  patch_reaper "$OUT_MODE" 5
  exit $?
fi

if [ "$HOST" = "off" ] || pgrep -x reaper >/dev/null 2>&1 || pgrep -f '[rR]ig[rR]oom' >/dev/null 2>&1; then
  stop_rig
  exit 0
fi

mkdir -p "$HOME/.cache"
touch "$STATE_FILE"

# Lock PipeWire to low-latency 48 kHz / 64 samples (~1.33 ms per buffer)
pw-metadata -n settings 0 clock.force-rate "$RATE" >/dev/null 2>&1 || true
pw-metadata -n settings 0 clock.force-quantum "$QUANTUM" >/dev/null 2>&1 || true

export PIPEWIRE_RATE="$RATE"
export PIPEWIRE_QUANTUM="$QUANTUM/$RATE"
export PIPEWIRE_LATENCY="$QUANTUM/$RATE"
export GDK_SCALE=1
export GDK_DPI_SCALE=1

cleanup_if_idle() {
  if ! pgrep -x reaper >/dev/null 2>&1 && ! pgrep -f '[rR]ig[rR]oom' >/dev/null 2>&1; then
    reset_pipewire
  fi
}

case "$HOST" in
  reaper)
    notify "Launching REAPER at ${QUANTUM}/${RATE} & patching MOTU M2 -> ${OUT_MODE}..."
    trap cleanup_if_idle EXIT
    pw-jack reaper &
    HOST_PID=$!
    patch_reaper "$OUT_MODE" 20 || notify "REAPER opened, but auto-patch failed (run: guitar-rig patch)."
    wait "$HOST_PID" || true
    ;;
  rigroom)
    notify "Launching RigRoom at ${QUANTUM}/${RATE} (PipeWire-JACK)..."
    trap cleanup_if_idle EXIT
    pw-jack rigroom &
    HOST_PID=$!
    wait "$HOST_PID" || true
    ;;
  *)
    echo "Unknown host: $HOST (use: reaper | rigroom | patch | off)" >&2
    exit 1
    ;;
esac
