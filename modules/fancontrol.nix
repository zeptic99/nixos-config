{ config, lib, pkgs, ... }:

let
  # =========================================================================
  # 1. HEADER MAPPING (Verified via fanctl probe & 0% shutoff test)
  #    DO NOT include pwm2 (ASUS LC-360 Pump Fan) here.
  # =========================================================================
  pwmMap = {
    front_fd12   = 7; # SYS_FAN5 (3x DeepCool FD12 Front Intake)
    side_ub36r   = 6; # SYS_FAN4 (Thermalright TL-UB36R Side Intake)
    top_ft12     = 1; # CPU_FAN1 (3x DeepCool FT12 on ASUS LC-360)
    exhaust_fd14 = 4; # SYS_FAN2 (1x DeepCool FD14 Exhaust)
  };

  # Calibrated 4-state static PWM percentages + all-100% PANIC failsafe
  states = {
    SILENT = { front_fd12 = 26; side_ub36r = 22; top_ft12 = 15;  exhaust_fd14 = 36; };
    WORK   = { front_fd12 = 40; side_ub36r = 32; top_ft12 = 42;  exhaust_fd14 = 60; };
    PERF   = { front_fd12 = 50; side_ub36r = 40; top_ft12 = 55;  exhaust_fd14 = 80; };
    EMERG  = { front_fd12 = 50; side_ub36r = 40; top_ft12 = 100; exhaust_fd14 = 80; };
    PANIC  = { front_fd12 = 100; side_ub36r = 100; top_ft12 = 100; exhaust_fd14 = 100; };
  };

  fanConfigJson = pkgs.writeText "zeteon-fancontrol.json" (builtins.toJSON {
    inherit pwmMap states;
    dgpuPci = "0000:03:00.0";
    miningMarker = "/home/zeptic/.cache/mining-mode-active";
    overrideFile = "/run/zeteon-fancontrol/override";
    stateFile = "/run/zeteon-fancontrol/state.json";
    pollSec = 1.0;
    upDwellSec = 5.0;         # Ignores brief 1-2s 7800X3D boost spikes
    downDwellSec = 30.0;      # Prevents hunting/oscillation after load drops
    emergDownDwellSec = 15.0; # Hold FT12 100% until CPU stays <= 74C for 15s
    thresholds = {
      # SILENT -> WORK
      work_up    = { cpu = 65.0; gpu_edge = 52.0; gpu_hot = 62.0; gpu_mem = 64.0; gpu_watts = 65.0; };
      # WORK -> SILENT (must be below ALL for downDwellSec)
      work_down  = { cpu = 56.0; gpu_edge = 45.0; gpu_hot = 54.0; gpu_mem = 56.0; gpu_watts = 45.0; };
      # WORK -> PERF (or instant when miningMarker exists)
      perf_up    = { cpu = 74.0; gpu_edge = 64.0; gpu_hot = 76.0; gpu_mem = 76.0; gpu_watts = 180.0; };
      # PERF -> WORK (must be below ALL for downDwellSec and not mining)
      perf_down  = { cpu = 66.0; gpu_edge = 56.0; gpu_hot = 66.0; gpu_mem = 68.0; gpu_watts = 140.0; };
      # CPU Emergency (instant FT12 100% at >= 80C; clears <= 74C for emergDownDwellSec)
      emerg_up   = { cpu = 80.0; };
      emerg_down = { cpu = 74.0; };
      # Full-System Emergency Failsafe
      panic      = { cpu = 92.0; gpu_edge = 88.0; gpu_hot = 98.0; gpu_mem = 98.0; };
    };
  });

  fanDaemon = pkgs.writers.writePython3Bin "zeteon-fancontrold" { flakeIgnore = [ "E501" "W503" ]; } ''
    import glob
    import json
    import os
    import signal
    import sys
    import time

    with open("${fanConfigJson}", "r") as f:
        CFG = json.load(f)

    RUNNING = True
    ORIG_ENABLE = {}
    NCT_DIR = None


    def log(msg):
        print(f"[zeteon-fancontrol] {msg}", flush=True)


    def read_text(path):
        try:
            with open(path, "r") as f:
                return f.read().strip()
        except OSError:
            return None


    def write_text(path, val):
        try:
            with open(path, "w") as f:
                f.write(str(val))
            return True
        except OSError as e:
            log(f"WARN: failed writing {val} to {path}: {e}")
            return False


    def find_hwmon_by_name(prefix):
        for hw in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
            name = read_text(os.path.join(hw, "name")) or ""
            if name == prefix or name.startswith(prefix):
                return hw
        return None


    def find_dgpu_hwmon(pci_addr):
        matches = sorted(glob.glob(f"/sys/bus/pci/devices/{pci_addr}/hwmon/hwmon*"))
        if matches:
            return matches[0]
        for hw in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
            if read_text(os.path.join(hw, "name")) != "amdgpu":
                continue
            dev_id = (read_text(os.path.join(hw, "device", "device")) or "").lower()
            if dev_id == "0x7550":
                return hw
        return None


    def read_cpu_temp(k10_dir):
        if not k10_dir:
            return 0.0
        raw = read_text(os.path.join(k10_dir, "temp1_input"))
        return int(raw) / 1000.0 if raw and raw.lstrip("-").isdigit() else 0.0


    def read_gpu_metrics(gpu_dir):
        metrics = {"edge": 0.0, "junction": 0.0, "mem": 0.0, "watts": 0.0}
        if not gpu_dir:
            return metrics
        for lp in glob.glob(os.path.join(gpu_dir, "temp*_label")):
            label = (read_text(lp) or "").lower()
            inp = lp.replace("_label", "_input")
            raw = read_text(inp)
            if raw and raw.lstrip("-").isdigit():
                val = int(raw) / 1000.0
                if "edge" in label:
                    metrics["edge"] = val
                elif "junction" in label or "hotspot" in label:
                    metrics["junction"] = val
                elif "mem" in label:
                    metrics["mem"] = val
        for pf in ("power1_average", "power1_input"):
            raw = read_text(os.path.join(gpu_dir, pf))
            if raw and raw.isdigit():
                metrics["watts"] = int(raw) / 1_000_000.0
                break
        return metrics


    def pct_to_pwm(pct):
        return max(0, min(255, round(pct * 255.0 / 100.0)))


    def apply_state(nct_dir, state_name):
        targets = CFG["states"][state_name]
        for group, idx in CFG["pwmMap"].items():
            en_path = os.path.join(nct_dir, f"pwm{idx}_enable")
            pwm_path = os.path.join(nct_dir, f"pwm{idx}")
            if idx not in ORIG_ENABLE:
                cur = read_text(en_path)
                ORIG_ENABLE[idx] = cur if cur is not None else "99"
            if read_text(en_path) != "1":
                write_text(en_path, "1")
            target_val = str(pct_to_pwm(targets[group]))
            if read_text(pwm_path) != target_val:
                write_text(pwm_path, target_val)


    def restore_bios(*_args):
        global RUNNING
        RUNNING = False
        if NCT_DIR and ORIG_ENABLE:
            log("Restoring BIOS fan control on exit...")
            for idx, orig in ORIG_ENABLE.items():
                write_text(os.path.join(NCT_DIR, f"pwm{idx}_enable"), orig)


    def exceeds(cpu, gpu, th):
        return (
            cpu >= th["cpu"]
            or gpu["edge"] >= th["gpu_edge"]
            or gpu["junction"] >= th["gpu_hot"]
            or gpu["mem"] >= th["gpu_mem"]
            or ("gpu_watts" in th and gpu["watts"] >= th["gpu_watts"])
        )


    def below_all(cpu, gpu, th):
        return (
            cpu <= th["cpu"]
            and gpu["edge"] <= th["gpu_edge"]
            and gpu["junction"] <= th["gpu_hot"]
            and gpu["mem"] <= th["gpu_mem"]
            and gpu["watts"] <= th["gpu_watts"]
        )


    def main():
        global NCT_DIR
        signal.signal(signal.SIGTERM, restore_bios)
        signal.signal(signal.SIGINT, restore_bios)

        os.makedirs(os.path.dirname(CFG["stateFile"]), exist_ok=True)

        for _ in range(30):
            NCT_DIR = find_hwmon_by_name("nct6687")
            if NCT_DIR:
                break
            time.sleep(1.0)

        if not NCT_DIR:
            log("ERROR: nct6687 hwmon not found! Is nct6687 kernel module loaded?")
            sys.exit(1)

        k10_dir = find_hwmon_by_name("k10temp")
        gpu_dir = find_dgpu_hwmon(CFG["dgpuPci"])
        log(f"Started: nct={NCT_DIR} cpu={k10_dir} gpu={gpu_dir}")

        state = "SILENT"
        up_since = None
        down_since = None
        emerg_active = False
        emerg_clear_since = None
        th = CFG["thresholds"]

        while RUNNING:
            now = time.monotonic()
            if not k10_dir or not os.path.isdir(k10_dir):
                k10_dir = find_hwmon_by_name("k10temp")
            if not gpu_dir or not os.path.isdir(gpu_dir):
                new_gpu = find_dgpu_hwmon(CFG["dgpuPci"])
                if new_gpu != gpu_dir:
                    gpu_dir = new_gpu
                    log(f"GPU hwmon updated: {gpu_dir}")
            cpu = read_cpu_temp(k10_dir)
            gpu = read_gpu_metrics(gpu_dir)
            if gpu_dir and all(v == 0.0 for v in gpu.values()):
                new_gpu = find_dgpu_hwmon(CFG["dgpuPci"])
                if new_gpu and new_gpu != gpu_dir:
                    gpu_dir = new_gpu
                    log(f"GPU hwmon re-bound: {gpu_dir}")
                    gpu = read_gpu_metrics(gpu_dir)
            mining = os.path.exists(CFG["miningMarker"])

            override = read_text(CFG["overrideFile"])
            if override:
                override = override.upper()

            if cpu >= th["emerg_up"]["cpu"]:
                emerg_active = True
                emerg_clear_since = None
            elif emerg_active:
                if cpu <= th["emerg_down"]["cpu"]:
                    emerg_clear_since = emerg_clear_since or now
                    if now - emerg_clear_since >= CFG["emergDownDwellSec"]:
                        emerg_active = False
                        emerg_clear_since = None
                else:
                    emerg_clear_since = None

            if exceeds(cpu, gpu, th["panic"]) or override == "PANIC":
                next_state = "PANIC"
                up_since = down_since = None
            elif emerg_active:
                next_state = "EMERG"
                up_since = down_since = None
            elif override in ("SILENT", "WORK", "PERF", "EMERG"):
                next_state = override
                up_since = down_since = None
            elif mining:
                next_state = "PERF"
                up_since = down_since = None
            else:
                next_state = state
                if state in ("PANIC", "EMERG"):
                    if exceeds(cpu, gpu, th["perf_up"]):
                        next_state = "PERF"
                    elif exceeds(cpu, gpu, th["work_up"]):
                        next_state = "WORK"
                    else:
                        next_state = "SILENT"
                elif state == "SILENT":
                    if exceeds(cpu, gpu, th["perf_up"]):
                        up_since = up_since or now
                        if now - up_since >= CFG["upDwellSec"]:
                            next_state = "PERF"
                            up_since = None
                    elif exceeds(cpu, gpu, th["work_up"]):
                        up_since = up_since or now
                        if now - up_since >= CFG["upDwellSec"]:
                            next_state = "WORK"
                            up_since = None
                    else:
                        up_since = None
                elif state == "WORK":
                    if exceeds(cpu, gpu, th["perf_up"]):
                        down_since = None
                        up_since = up_since or now
                        if now - up_since >= CFG["upDwellSec"]:
                            next_state = "PERF"
                            up_since = None
                    elif below_all(cpu, gpu, th["work_down"]):
                        up_since = None
                        down_since = down_since or now
                        if now - down_since >= CFG["downDwellSec"]:
                            next_state = "SILENT"
                            down_since = None
                    else:
                        up_since = down_since = None
                elif state == "PERF":
                    if below_all(cpu, gpu, th["perf_down"]):
                        down_since = down_since or now
                        if now - down_since >= CFG["downDwellSec"]:
                            next_state = "WORK"
                            down_since = None
                    else:
                        down_since = None

            if next_state != state:
                log(
                    f"State {state} -> {next_state} "
                    f"(CPU={cpu:.1f}C GPU={gpu['edge']:.1f}/{gpu['junction']:.1f}/{gpu['mem']:.1f}C {gpu['watts']:.0f}W mining={mining})"
                )
                state = next_state

            apply_state(NCT_DIR, state)

            fans = {}
            for p in sorted(glob.glob(os.path.join(NCT_DIR, "fan*_input"))):
                bn = os.path.basename(p).replace("_input", "")
                fans[bn] = read_text(p)
            pwms = {}
            for p in sorted(glob.glob(os.path.join(NCT_DIR, "pwm[0-9]*"))):
                bn = os.path.basename(p)
                if bn.isdigit() or (bn.startswith("pwm") and bn[3:].isdigit()):
                    raw = read_text(p)
                    pwms[bn] = round(int(raw) * 100 / 255) if raw and raw.isdigit() else None

            tmp = CFG["stateFile"] + ".tmp"
            try:
                with open(tmp, "w") as sf:
                    json.dump(
                        {
                            "state": state,
                            "override": override or "AUTO",
                            "mining": mining,
                            "cpu_c": round(cpu, 1),
                            "gpu": {k: round(v, 1) for k, v in gpu.items()},
                            "pwm_map": CFG["pwmMap"],
                            "pwms_pct": pwms,
                            "fans_rpm": fans,
                        },
                        sf,
                        indent=2,
                    )
                os.replace(tmp, CFG["stateFile"])
            except OSError:
                pass

            time.sleep(CFG["pollSec"])


    if __name__ == "__main__":
        main()
  '';

  fanctlCli = pkgs.writeShellScriptBin "fanctl" ''
    set -euo pipefail
    OVR="/run/zeteon-fancontrol/override"
    STATE="/run/zeteon-fancontrol/state.json"

    case "''${1:-status}" in
      status)
        if [ -r "$STATE" ]; then
          cat "$STATE"
        else
          echo "zeteon-fancontrol is not running. Check: systemctl status zeteon-fancontrol"
        fi
        ;;
      auto)
        sudo rm -f "$OVR"
        echo "Mode set to AUTO (4-state automatic control)"
        ;;
      silent|work|perf|emerg|panic)
        sudo mkdir -p "$(dirname "$OVR")"
        echo "''${1^^}" | sudo tee "$OVR" >/dev/null
        echo "Pinned static state to ''${1^^} (thermal failsafes remain active)"
        ;;
      probe)
        echo "=== Probing nct6687 headers ==="
        NCT=""
        for h in /sys/class/hwmon/hwmon*; do
          if [ "$(cat "$h/name" 2>/dev/null || true)" = "nct6687" ]; then
            NCT="$h"; break
          fi
        done
        if [ -z "$NCT" ]; then
          echo "ERROR: nct6687 hwmon not found! Reboot after nixos-rebuild first."
          exit 1
        fi
        echo "Found $NCT"
        echo "Active RPM sensors right now:"
        for f in "$NCT"/fan*_input; do
          rpm="$(cat "$f" 2>/dev/null || echo 0)"
          lbl="$(cat "''${f%_input}_label" 2>/dev/null || basename "$f")"
          [ "$rpm" -gt 0 ] && printf "  %-16s (%s): %s RPM\n" "$lbl" "$(basename "$f")" "$rpm"
        done
        echo ""
        read -rp "Temporarily pause zeteon-fancontrol and pulse PWM channels to identify headers? [y/N] " ans
        [ "''${ans,,}" = "y" ] || exit 0
        sudo systemctl stop zeteon-fancontrol || true
        trap 'sudo systemctl start zeteon-fancontrol || true' EXIT
        for p in "$NCT"/pwm[0-9]*; do
          bn="$(basename "$p")"
          [[ "$bn" =~ ^pwm[0-9]+$ ]] || continue
          en="''${p}_enable"
          orig_en="$(cat "$en" 2>/dev/null || echo 99)"
          orig_v="$(cat "$p" 2>/dev/null || echo 128)"
          echo ""
          read -rp "Pulse $bn to 80% for 5s? (Skip your PUMP header!) [y/N/q] " yn
          [ "''${yn,,}" = "q" ] && break
          [ "''${yn,,}" = "y" ] || continue
          echo 1 | sudo tee "$en" >/dev/null || true
          echo 204 | sudo tee "$p" >/dev/null || true
          sleep 2
          echo "  RPMs while $bn = 80%:"
          for f in "$NCT"/fan*_input; do
            rpm="$(cat "$f" 2>/dev/null || echo 0)"
            lbl="$(cat "''${f%_input}_label" 2>/dev/null || basename "$f")"
            [ "$rpm" -gt 0 ] && printf "    %-16s: %s RPM\n" "$lbl" "$rpm"
          done
          sleep 3
          echo "$orig_v" | sudo tee "$p" >/dev/null || true
          echo "$orig_en" | sudo tee "$en" >/dev/null || true
        done
        echo "Probe finished; restarting zeteon-fancontrol."
        ;;
      *)
        echo "Usage: fanctl {status|auto|silent|work|perf|emerg|panic|probe}"
        exit 1
        ;;
    esac
  '';
in
{
  # Load Nuvoton NCT6687D-R driver for MSI MPG B650 EDGE WIFI and block conflicting nct6683
  boot.extraModulePackages = [ config.boot.kernelPackages.nct6687d ];
  boot.kernelModules = [ "nct6687" ];
  boot.blacklistedKernelModules = [ "nct6683" ];

  environment.systemPackages = [
    pkgs.lm_sensors
    fanctlCli
  ];

  systemd.services.zeteon-fancontrol = {
    description = "ZeteonMK3 4-State Static Fan Controller";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-modules-load.service" ];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${fanDaemon}/bin/zeteon-fancontrold";
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };
}
