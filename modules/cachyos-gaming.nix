{ config, lib, pkgs, ... }:

let
  proton-cachyos = pkgs.callPackage ../pkgs/proton-cachyos.nix { };

  # Exact CachyOS game-performance wrapper: sets AMD P-State EPP to performance & inhibits screensaver
  game-performance = pkgs.writeShellScriptBin "game-performance" ''
    export PATH="${lib.makeBinPath (with pkgs; [ power-profiles-daemon systemd gnugrep coreutils ])}:$PATH"

    if command -v powerprofilesctl &>/dev/null; then
      PROFILE_CMD="powerprofilesctl"
    else
      echo "Error: powerprofilesctl not found" >&2
      exec "$@"
    fi

    if ! "$PROFILE_CMD" list | grep -q 'performance:'; then
      exec "$@"
    fi

    if [ -n "''${GAME_PERFORMANCE_SCREENSAVER_ON:-}" ]; then
      exec "$PROFILE_CMD" launch -p performance \
        -r "Launched with CachyOS game-performance utility" -- "$@"
    else
      exec systemd-inhibit --why "CachyOS game-performance is running" \
        "$PROFILE_CMD" launch -p performance \
        -r "Launched with CachyOS game-performance utility" -- "$@"
    fi
  '';
in
{
  # Binary caches for native NixOS rebuilds so the CachyOS kernel never compiles locally
  nix.settings = {
    extra-substituters = [
      "https://cache.lantian.pub/lantian"
      "https://cache.xinux.uz"
    ];
    extra-trusted-public-keys = [
      "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
      "cache.xinux.uz:BXCrtqejFjWzWEB9YuGB7X2MV4ttBur1N8BkwQRdH+0="
    ];
  };

  # Latest CachyOS kernel (BORE scheduler, Clang+ThinLTO, Zen 4 tuned, 1000Hz, BBRv3, NTSync)
  boot.kernelPackages = pkgs.cachyosKernels."linuxPackages-cachyos-latest-lto-zen4";

  # Load native NTSync for Proton 11+ synchronization
  boot.kernelModules = [ "ntsync" ];

  # Blacklist hardware watchdog timers (matches CachyOS-Settings modprobe blacklist)
  boot.blacklistedKernelModules = [
    "sp5100_tco"
    "iTCO_wdt"
  ];

  # Watchdog off, active AMD P-State driver for 7800X3D, madvise THP baseline
  boot.kernelParams = [
    "nowatchdog"
    "nmi_watchdog=0"
    "amd_pstate=active"
    "transparent_hugepage=madvise"
  ];

  # CachyOS 70-cachyos-settings.conf + BBRv3 + SteamOS/CachyOS gaming map count
  boot.kernel.sysctl = {
    # Memory & I/O responsiveness (paired with zramSwap below)
    "vm.swappiness" = 100;
    "vm.vfs_cache_pressure" = 50;
    "vm.dirty_bytes" = 268435456;
    "vm.dirty_background_bytes" = 67108864;
    "vm.dirty_writeback_centisecs" = 1500;
    "vm.page-cluster" = 0;
    "vm.max_map_count" = 2147483642;

    # Gaming latency, stability & REISUB
    "kernel.nmi_watchdog" = 0;
    "kernel.split_lock_mitigate" = 0;
    "kernel.unprivileged_userns_clone" = 1;
    "kernel.kptr_restrict" = 2;
    "kernel.printk" = "3 3 3 3";
    "kernel.sysrq" = 1;

    # Networking (BBRv3 + CAKE) & open file descriptor ceiling
    "net.core.netdev_max_backlog" = 4096;
    "net.core.default_qdisc" = "cake";
    "net.ipv4.tcp_congestion_control" = "bbr";
    "fs.file-max" = 2097152;
  };

  # CachyOS default ZRAM swap (zstd compression)
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 100;
  };

  # Automatic process prioritization using CachyOS's maintained ruleset
  # (Do NOT enable programs.gamemode alongside ananicy-cpp per CachyOS Wiki)
  services.ananicy = {
    enable = true;
    package = pkgs.ananicy-cpp;
    rulesProvider = pkgs.ananicy-rules-cachyos;
  };

  # On-demand AMD P-State EPP switching via game-performance
  services.power-profiles-daemon.enable = true;

  # Fast service shutdowns & bounded journal size (matches CachyOS-Settings)
  systemd.settings.Manager = {
    DefaultTimeoutStopSec = "10s";
  };
  services.journald.settings.Journal = {
    SystemMaxUse = "50M";
  };

  # Transparent Huge Pages (tcmalloc/gaming + 6.12+ shrinker) & 3-day coredump cleanup
  systemd.tmpfiles.rules = [
    "w /sys/kernel/mm/transparent_hugepage/defrag - - - - defer+madvise"
    "w /sys/kernel/mm/transparent_hugepage/khugepaged/max_ptes_none - - - - 409"
    "e /var/lib/systemd/coredump - - - 3d"
  ];

  # CachyOS udev rules: I/O schedulers, DMA latency, HPET/RTC, NTSync, audio PM, SATA ALPM
  services.udev.extraRules = ''
    # I/O Schedulers: none for NVMe, mq-deadline for non-rotational SATA, bfq for HDD
    ACTION=="add|change", KERNEL=="nvme[0-9]*n[0-9]*", ATTR{queue/scheduler}="none"
    ACTION=="add|change", KERNEL=="sd[a-z]*|mmcblk[0-9]*", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="mq-deadline"
    ACTION=="add|change", KERNEL=="sd[a-z]*", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="bfq"

    # Low-latency CPU DMA, HPET, RTC, and NTSync access
    DEVPATH=="/devices/virtual/misc/cpu_dma_latency", OWNER="root", GROUP="audio", MODE="0660"
    KERNEL=="rtc0", GROUP="audio"
    KERNEL=="hpet", GROUP="audio"
    KERNEL=="ntsync", MODE="0660", TAG+="uaccess"

    # Disable snd_hda_intel power-saving pops on AC power
    ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x1022", ATTR{class}=="0x040300", ATTR{power/control}="on"

    # Force SATA ALPM to max_performance
    ACTION=="add", SUBSYSTEM=="scsi_host", KERNEL=="host*", ATTR{link_power_management_policy}="max_performance"
  '';

  # PAM realtime, memlock, nice, and file descriptor limits for gaming & pro-audio
  security.pam.loginLimits = [
    { domain = "@audio"; item = "rtprio";  type = "-"; value = "99"; }
    { domain = "@audio"; item = "memlock"; type = "-"; value = "unlimited"; }
    { domain = "@audio"; item = "nice";    type = "-"; value = "-20"; }
    { domain = "@wheel"; item = "nice";    type = "-"; value = "-20"; }
    { domain = "*";      item = "nofile";  type = "soft"; value = "524288"; }
    { domain = "*";      item = "nofile";  type = "hard"; value = "1048576"; }
  ];

  # Raise AMD Mesa shader cache ceiling from 1GB to 12GB (CachyOS Gaming Wiki)
  environment.sessionVariables = {
    MESA_SHADER_CACHE_MAX_SIZE = "12G";
  };

  # Steam + declarative Proton-CachyOS + Gamescope
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
    localNetworkGameTransfers.openFirewall = true;
    gamescopeSession.enable = true;
    extraCompatPackages = [
      proton-cachyos
    ];
  };

  programs.gamescope = {
    enable = true;
    capSysNice = true;
  };

  # Optional: test sched-ext (scx_lavd / scx_bpfland / scx_cosmos) instead of BORE later:
  # services.scx = {
  #   enable = true;
  #   scheduler = "scx_lavd";
  # };

  environment.systemPackages = with pkgs; [
    game-performance
    mangohud
    vulkan-tools
    protontricks
    scx.full
  ];
}
