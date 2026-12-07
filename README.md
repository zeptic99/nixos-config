# ZeteonMK3 — Declarative NixOS Flake Configuration

Complete system and user configuration for **ZeteonMK3**, an AMD dual-GPU (Ryzen 7 7800X3D iGPU + Radeon RX 9070 XT) NixOS workstation engineered for low-latency 4K 240 Hz gaming, OpenXR VR streaming, live zero-logout GPU compute/mining isolation, creative work with Davinci Resolve, and keyboard-first development on Hyprland (Lua).

---

## Table of Contents

1. [Design Philosophy](#1-design-philosophy)
2. [Hardware & Storage Topology](#2-hardware--storage-topology)
3. [Repository Architecture](#3-repository-architecture)
4. [Flake Inputs & Pinning Strategy](#4-flake-inputs--pinning-strategy)
5. [Boot Sequence & Zero-Greeter Autologin](#5-boot-sequence--zero-greeter-autologin)
6. [Dual-GPU Isolation & Live Mode Switching](#6-dual-gpu-isolation--live-mode-switching)
7. [ROCm Compute, Mining & LACT GPU Tuning](#7-rocm-compute-mining--lact-gpu-tuning)
8. [Hyprland (Lua) Desktop & Visual Stack](#8-hyprland-lua-desktop--visual-stack)
9. [Gaming, Pro-Audio & VR Stack](#9-gaming-pro-audio--vr-stack)
10. [Development, Editor & Shell Environment](#10-development-editor--shell-environment)
11. [Productivity, Browser & Communications](#11-productivity-browser--communications)
12. [Daily Workflow, Maintenance & Disaster Recovery](#12-daily-workflow-maintenance--disaster-recovery)

---

## 1. Design Philosophy

ZeteonMK3 was migrated from Arch Linux to NixOS around four architectural rules:

1. **Single Source of Truth (`~/nixos-config`):**
   System configuration (`configuration.nix` + `modules/*.nix`) and user configuration (Home Manager wired as a NixOS module with `useGlobalPkgs = true`, `useUserPackages = true`, and `backupFileExtension = "backup"`) evaluate from one flake. One rebuild updates kernel, udev rules, systemd services, packaged scripts, fonts, CLI tools, and dotfiles atomically.
2. **Strict Separation of Declarative Config and Mutable State (Public-Repo Safe):**
   Because this repository is public, **no private keys, credentials, or live databases enter Git or `/nix/store`** (the Nix store is world-readable and read-only).
   * **Declarative (Git + `/nix/store`):** NixOS/Home Manager modules, custom derivations (`bzminer`, `proton-cachyos`), dual-GPU switcher scripts, dotfiles, cursor builds, local font bundling, and reference LACT snapshots (`backups/lact-config.yaml`).
   * **Mutable & Local (`$HOME` / `/etc`):**
     * Git email override (`~/.config/git/local.inc`, using GitHub's noreply address)
     * Mining wallet environment (`~/.config/pearl-miner/env`)
     * SSH private key (`~/.ssh/id_ed25519`, `0600`) & GitHub CLI token (`~/.config/gh/hosts.yml`, `0600`)
     * Live app profiles & synced state (`~/.config/zen`, `~/.local/state/syncthing`, `~/.config/obsidian`, `~/Documents/HowISleepKnowing/howisleepknowing`, `~/.config/superProductivity`, `~/.config/discord/settings.json`)
     * LACT live config (`/etc/lact/config.yaml`, intentionally writable by leaving `services.lact.settings` unset)
     * Runtime GPU-mode markers (`~/.config/hypr/gpu-mode.env`, `~/.cache/hypr-switch-pending`, `~/.cache/mining-mode-active`, `~/.cache/vr-mode-pending`, `$XDG_RUNTIME_DIR/hypr-boot-initialized`)
     * Neovim plugin lockfile (`~/.local/share/nvim/lazy-lock.json`, moved out of read-only symlinked `~/.config/nvim`)
3. **Zero-Friction, Low-Latency Ergonomics:**
   * Power-button to Hyprland with **no boot menu wait, no graphical greeter, and no password prompt** (`systemd-boot` `timeout = 0` -> `greetd` `initial_session` -> `hypr-launch`), and always boots into **Mining Mode** regardless of the mode active before shutdown.
   * **Zero-reboot, zero-VFIO GPU switching:** Switching between Gaming Mode (RX 9070 XT driving Hyprland/games/VR/Sunshine) and Mining Mode (7800X3D iGPU driving Hyprland while RX 9070 XT mines exclusively) takes one hotkey and preserves your `tmux` server and panes.
   * **Latency-first compositor:** Animations off, 0 px gaps, 0 px rounding, fullscreen game rules stripping blur/borders/shadows with `immediate = true` and `idle_inhibit = "always"`.
4. **Nix-Native Packaging Over FHS Hacks:**
   Prebuilt FHS tools are handled cleanly per case: Mason LSP binaries are replaced by `programs.neovim.extraPackages` + generated `lua/nix_paths.lua`; closed-source `bzminer` is isolated in a declarative `buildFHSEnv` derivation (`pkgs/bzminer.nix`); `Fuchsia-Pop` is compiled into both XCursor and native Hyprcursor formats inside Nix.

---

## 2. Hardware & Storage Topology

| Component | Specification / Identifier | Notes |
| :--- | :--- | :--- |
| **Hostname / User** | `ZeteonMK3` / `zeptic` | Groups: `networkmanager`, `wheel`, `video`, `audio`, `render`, `input` |
| **Locale / Timezone** | `en_US.UTF-8` / `Asia/Dhaka` | `system.stateVersion = "26.11"` (tracking `nixos-unstable`) |
| **CPU / iGPU** | AMD Ryzen 7 7800X3D (RDNA 2 iGPU) | PCI `0000:13:00.0`, device `1002:164e`, symlink `/dev/dri/igpu` |
| **dGPU** | AMD Radeon RX 9070 XT (RDNA 4) | PCI `0000:03:00.0`, device `1002:7550`, symlink `/dev/dri/dgpu` |
| **BIOS Requirements** | iGPU Multi-Monitor: **Enabled**; UMA Framebuffer: **4 GB** | Keeps both GPUs active simultaneously with sufficient VRAM for 4K 240 Hz desktop scanout |
| **Primary Displays** | `DP-1` / `DP-4`: `3840x2160@240` (10-bit, scale `1.5`) | `DP-1`: sRGB + VRR on; `DP-4`: HDR + VRR off |
| **Secondary Display** | `HDMI-A-2`: `3840x2160@60` (10-bit, scale `1.5`, sRGB) | Workspaces `1`–`5`, `13` pinned to `DP-1`; `11`–`12` pinned to `DP-2` |
| **VR Headset** | Pico Neo 3 (USB Vendor ID `2d40`) | Wireless/USB streaming via WiVRn + passwordless ADB udev rule |
| **NixOS NVMe** | Btrfs UUID `373be454-5ca4-4cbd-ad4f-515f5110d6c5` + EFI `657D-DA45` | Subvolumes: `@` -> `/`, `@home` -> `/home`, `@nix` -> `/nix`; `/boot` vfat |
| **Arch Partition** | ext4 UUID `8b93aa0a-7243-4630-a8c1-29d1c3cff067` | Automounted on demand at `/mnt/arch` (`nofail`, `noatime`, `5s` timeout) |

---

## 3. Repository Architecture

```text
nixos-config/
├── flake.nix                    # Flake inputs, CachyOS overlay, nixpkgs-xr wiring, Home Manager
├── flake.lock                   # Cryptographic pins for all inputs
├── configuration.nix            # Core NixOS config, systemd-boot, PipeWire, firewall, imports
├── hardware-configuration.nix   # Generated Btrfs subvolume mounts, initrd modules, AMD microcode
├── lazyflakes.nix               # Flake helper module imported by configuration.nix
├── home.nix                     # Home Manager entry point for user `zeptic`
├── README.md                    # System architecture & operations manual (this file)
├── .gitignore                   # Ignores `result`, `result-*`, `*.backup`
├── backups/
│   └── lact-config.yaml         # Reference LACT undervolt, fan curve & Mining profile snapshot
├── fonts/                       # Drop-in folder for local .ttf/.otf/.ttc fonts bundled by Nix
├── pkgs/
│   ├── bzminer.nix              # Declarative buildFHSEnv package for bzminer v100.90
│   └── proton-cachyos.nix       # Declarative Proton-CachyOS compatibility tool package
├── scripts/
│   ├── hypr-launch.sh           # Resident Hyprland loop + D-Bus/systemd/tmux GPU env sync
│   ├── mine-mode.sh             # Switches Hyprland to iGPU, kills Sunshine, enters Mining Mode
│   ├── game-mode.sh             # Stops pearl-miner, sets LACT Default, switches to RX 9070 XT
   └── vr.sh                    # Sets LACT vr & opens WiVRn + Steam (switches from mining if needed)
├── modules/
│   ├── arch-mount.nix           # Systemd automount for legacy Arch partition at /mnt/arch
│   ├── cachyos-gaming.nix       # CachyOS Zen4 kernel, Proton-CachyOS, game-performance wrapper
│   ├── cursor-home.nix          # Fuchsia-Pop v2.0.0 compiled to both XCursor & Hyprcursor (48 px)
│   ├── discord-home.nix         # Declarative Discord package + NIXOS_OZONE_WL=1
│   ├── dual-gpu.nix             # udev DRM symlinks, greetd zero-greeter autologin, Zsh, scripts
│   ├── dual-gpu-home.nix        # pearl-miner.service, Zsh/p10k/fzf/zoxide/hyprctl hooks
│   ├── fonts.nix                # FiraCode Nerd Font, Symbols, Noto/CJK/Emoji + local fonts/
│   ├── git-home.nix             # Git (with untracked local.inc), gh CLI, SSH client config
│   ├── kdeconnect.nix           # KDE Connect daemon & firewall integration
│   ├── mining-lact.nix          # AMD overdrive ppfeaturemask, LACT daemon, packaged bzminer
│   ├── nvim-home.nix            # Neovim + Nix LSPs/formatters + generated lua/nix_paths.lua
│   ├── productivity-home.nix    # Obsidian, Super Productivity, Syncthing user service
│   ├── rocm.nix                 # Mesa 32/64-bit, ROCm OpenCL/CLR, /opt/rocm/hip, kernel flags
│   ├── rofi-home.nix            # Rofi 2.0+ (native Wayland) + migrated Arch dotfiles/rofi
│   ├── steam.nix                # Steam & gaming compatibility layer setup
│   ├── tmux-home.nix            # Declarative tmux config (sesh, popups, Everblush theme)
│   ├── vr.nix                   # WiVRn, WayVR + lovr-playspace wrapper, uinput, Pico ADB rule
│   └── zen-home.nix             # Zen Browser (zen-beta) + MOZ_LEGACY_PROFILES=1
└── dotfiles/
    ├── MangoHud/                # MangoHud.conf (9070 XT + 7800X3D) & legacy MangoHud2.conf
    ├── fastfetch/               # config.jsonc (custom icons, live root birth-time OS age)
    ├── foot/                    # foot.ini (FiraCode Nerd Font 18, dark translucent Everblush)
    ├── hypr/                    # hyprland.lua + monitors/{dp1.lua,hdmi.lua} (Hyprland 0.55+ native Lua & modular displays)
    ├── nvim/                    # Complete NvChad v2.5 Lua config & custom Everforest themes
    ├── rofi/                    # blush.rasi launcher, games.rasi grid, adi1090x themes/applets
    └── zsh/                     # p10k.zsh Powerlevel10k prompt configuration
```

---

## 4. Flake Inputs & Pinning Strategy

`flake.nix` tracks five inputs with deliberate binary-cache pinning:

* **`nixpkgs` (`github:nixos/nixpkgs/nixos-unstable`):** Rolling packages, latest RDNA 4 Mesa/ROCm drivers, Hyprland 0.55+ Lua API, Rofi 2.0+, and Neovim 0.11+.
* **`home-manager` (`github:nix-community/home-manager`):** Follows `nixpkgs` so Home Manager modules stay aligned with `nixos-unstable`.
* **`zen-browser` (`github:0xc000022070/zen-browser-flake`):** Follows both `nixpkgs` and `home-manager` to provide `zen-beta`.
* **`nix-cachyos-kernel` (`github:xddxdd/nix-cachyos-kernel/release`):** Intentionally **does not** follow `nixpkgs`, applied via `nix-cachyos-kernel.overlays.pinned` so prebuilt CachyOS kernels hit binary caches instead of compiling locally.
* **`nixpkgs-xr` (`github:nix-community/nixpkgs-xr`):** Intentionally **does not** follow `nixpkgs` so `lovr-playspace` hits `nix-community.cachix.org`; passed cleanly via `_module.args.nixpkgs-xr` without polluting global overlays.

`nixpkgs.config.allowUnfree = true` is enabled in `configuration.nix` for proprietary firmware, Steam, Discord, `bzminer`, and future DaVinci Resolve Studio support.

---

## 5. Boot Sequence & Zero-Greeter Autologin

Booting ZeteonMK3 goes straight from firmware to Hyprland with zero prompts:

1. **UEFI -> `systemd-boot` (`configuration.nix`):**
   `boot.loader.systemd-boot.enable = true`, `canTouchEfiVariables = true`, `efiSysMountPoint = "/boot"`, and `boot.loader.timeout = 0`. Hold `Space` or `Esc` during POST if you ever want the generation rollback menu.
2. **`greetd` Direct Session (`modules/dual-gpu.nix`):**
   SDDM was replaced with `services.greetd` to eliminate graphical greeter overhead and SDDM Wayland custom-session autologin failures.
   * **`initial_session`** runs once on cold boot as `zeptic` with no password prompt, executing `greetd-hypr-session`:
     1. Exports `XDG_SESSION_TYPE=wayland` and `XDG_CURRENT_DESKTOP=Hyprland`.
     2. Polls up to 5 seconds (100 ms intervals) for `/dev/dri/dgpu` and `/dev/dri/igpu` so cold boots never race `amdgpu` udev initialization.
     3. Runs `exec zsh -l -c 'exec hypr-launch'` — a non-interactive login shell that loads `/etc/profile`, Home Manager session variables, and `SSH_AUTH_SOCK` (`programs.ssh.startAgent = true`) cleanly without running interactive `.zshrc` hooks.
   * **`default_session`** falls back to `agreety --cmd <greetd-hypr-session>` only if you intentionally exit Hyprland without triggering a GPU switch, preventing crash loops.

---

## 6. Dual-GPU Isolation & Live Mode Switching

This subsystem lets the **RX 9070 XT** mine at full hashrate while the **7800X3D iGPU** runs Hyprland, then instantaneously returns the RX 9070 XT to desktop/gaming/VR duty—without rebooting, unbinding PCI drivers, or logging out.

### Hardware & Kernel Foundations
* **Stable udev Symlinks (`modules/dual-gpu.nix`):**
  ```udev
  SUBSYSTEM=="drm", KERNEL=="card[0-9]*", KERNELS=="0000:13:00.0", SYMLINK+="dri/igpu"
  SUBSYSTEM=="drm", KERNEL=="card[0-9]*", KERNELS=="0000:03:00.0", SYMLINK+="dri/dgpu"
  ```
  Prevents kernel `card0`/`card1` index drift across boots.
* **Kernel Parameters (`modules/rocm.nix`):**
  * `amd_iommu=on iommu=pt` — IOMMU passthrough mode for multi-GPU ROCm stability and minimal DMA overhead.
  * `amdgpu.sg_display=0 amdgpu.dcdebugmask=0x412` — Disables scatter/gather display and tunes Display Core debug flags to prevent 4K 240 Hz scanout glitches on the 7800X3D iGPU.

### Single-GPU Environment Contract (`~/.config/hypr/gpu-mode.env`)
Every cold boot resets to **Mining Mode** regardless of the pre-shutdown mode (`hypr-launch` checks `$XDG_RUNTIME_DIR/hypr-boot-initialized`, which lives on RAM `tmpfs` and clears automatically on shutdown/reboot). Live switches rewrite all four GPU variables:

| Variable | Gaming / VR Mode (RX 9070 XT) | Mining Mode (7800X3D iGPU) | Purpose |
| :--- | :--- | :--- | :--- |
| `AQ_DRM_DEVICES` | `/dev/dri/dgpu:/dev/dri/igpu` | `/dev/dri/igpu` | Selects the DRM device Hyprland/Aquamarine renders on |
| `MESA_VK_DEVICE_SELECT` | `1002:7550` | `1002:164e` | Sets the active GPU as Mesa's default Vulkan device |
| `MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE` | `1` | `1` | Hides the non-active GPU from Vulkan clients without shell `!` quoting issues |
| `DRI_PRIME` | `pci-0000_03_00_0` | `pci-0000_13_00_0` | Forces OpenGL clients onto the active GPU |

### End-to-End Switch State Machine
1. **Triggers:** `SUPER + CTRL + SHIFT + M` (`mine-mode`), `SUPER + CTRL + SHIFT + G` (`game-mode`), or `SUPER + CTRL + SHIFT + V` (`vr`).
2. **State Transition:**
   * **`mine-mode`:** Writes iGPU exports to `gpu-mode.env`, kills `sunshine` and `wivrn-dashboard`, stops `wivrn`, removes `~/.cache/vr-mode-pending`, sets LACT profile to `mining` (case-insensitive lookup), and touches `~/.cache/mining-mode-active` + `~/.cache/hypr-switch-pending`.
   * **`game-mode`:**
     * *Already on RX 9070 XT (VR → Gaming):* Skips Hyprland restart, stops `wivrn.service` and closes `wivrn-dashboard`/`wivrn-server`/`wayvr`/`lovr-playspace`, and switches LACT profile back to `Default`.
     * *Currently in Mining Mode:* Stops `pearl-miner.service` (capped at `TimeoutStopSec = "5s"`), clears `~/.cache/mining-mode-active` and `~/.cache/vr-mode-pending`, sets & verifies LACT profile `Default`, writes RX 9070 XT exports to `gpu-mode.env`, and touches `~/.cache/hypr-switch-pending`.
   * **`vr`:**
     * *Already in Gaming Mode:* Skips Hyprland restart, sets LACT profile to `vr`, ensures `wivrn` is started, and launches `wivrn-dashboard` + `steam`.
     * *Currently in Mining Mode:* Runs the full `game-mode` transition, sets LACT profile to `vr`, touches `~/.cache/vr-mode-pending` + `~/.cache/hypr-switch-pending`, and restarts Hyprland on the RX 9070 XT.
3. **Graceful Hyprland Exit:** Pulls the live `HYPRLAND_INSTANCE_SIGNATURE` from `systemctl --user show-environment` (safe inside `tmux`) and executes `hyprctl dispatch 'hl.dsp.exit()'`.
4. **Resident Loop & Self-Upgrade (`hypr-launch`):**
   * On cold boot (`$XDG_RUNTIME_DIR/hypr-boot-initialized` absent), forces Mining Mode (`gpu-mode.env`, `mining-mode-active`, stops `wivrn`) and runs a guarded background wait-and-verify loop for `lactd` GPU init so LACT `Mining` applies cleanly even if `lactd` finishes starting after Hyprland.
   * Seeing `~/.cache/hypr-switch-pending`, removes the marker, sleeps 1 s, and `exec`s `/run/current-system/sw/bin/hypr-launch` with `HYPR_SWITCH_REEXEC=1` so rebuilt scripts activate without logging out or triggering the cold-boot reset.
   * Each iteration clears stale systemd GPU vars, sources `gpu-mode.env`, propagates them to **D-Bus**, **`systemd --user`**, and **`tmux`**, stops or restarts `wivrn` based on mode, and starts Hyprland.
5. **Post-Start Hooks (`hyprland.lua`):**
   * Loads `dotfiles/hypr/monitors/dp1.lua` and `hdmi.lua`: disables `DP-1` in Mining Mode and disables `HDMI-A-2` in Gaming/VR Mode, routing primary workspaces (`1`–`5`, `13`) to the active output.
   * `hl.on("hyprland.start", ...)` stops `wivrn` and starts `pearl-miner` in Mining Mode, or starts `sunshine` in Gaming Mode (and consumes `~/.cache/vr-mode-pending` to open `wivrn-dashboard` + `steam` after a Mining -> VR transition).
---

## 7. ROCm Compute, Mining & LACT GPU Tuning

* **ROCm Runtime (`modules/rocm.nix`):** Enables 64-bit + 32-bit `hardware.graphics` with `rocmPackages.clr`, native `hardware.amdgpu.opencl.enable = true`, and a `systemd.tmpfiles.rules` symlink at `/opt/rocm/hip` for tools that hardcode upstream ROCm paths. Bundles `rocm-smi`, `rocminfo`, `clinfo`, `radeontop`, and `amdgpu_top`.
* **Declarative `bzminer` (`pkgs/bzminer.nix` & `modules/mining-lact.nix`):** Packages `bzminer` v100.90 inside `buildFHSEnv` with required ROCm/system libraries so it runs cleanly from global `PATH`.
* **`pearl-miner.service` (`modules/dual-gpu-home.nix`):** User unit running `bzminer` locked to the RX 9070 XT (`ROCR_VISIBLE_DEVICES=0`, `GPU_DEVICE_ORDINAL=0`, `Nice = 10`), loading Kryptex credentials from untracked `~/.config/pearl-miner/env`, with no `Install.WantedBy` so Hyprland's `is_mining_mode()` has sole control.
* **LACT & AMD Overdrive (`modules/mining-lact.nix` & `backups/lact-config.yaml`):**
  * Unlocks overdrive with `hardware.amdgpu.overdrive.ppfeaturemask = "0xfff7ffff"` (enables voltage/clock/power control while preserving **GFXOFF** for clean idling).
  * Enables `services.lact` without `services.lact.settings` so `/etc/lact/config.yaml` stays writable for live profile changes.
  * **Automated LACT Profile Switching:** `hypr-launch`, `mine-mode`, `game-mode`, and `vr` invoke `lact cli profile set` (matched case-insensitively against `lact cli profile list`) to apply `Mining`, `Default` (gaming), or `vr` profiles automatically.
  * **RX 9070 XT (`1002:7550`, `0000:03:00.0`) Tunings in `backups/lact-config.yaml`:**
    * **Default / Gaming:** 374 W cap, `auto` performance level, 1360 MHz max memory clock, `-60 mV` voltage offset, Zero RPM on (40 C threshold).
    * **Mining Profile:** 300 W cap, `manual` performance level, `-350 MHz` core offset, `-80 mV` voltage offset, 1254 MHz max memory clock, `power_profile_mode_index: 5`, Zero RPM off, 60% static fan (acoustic limit 3650).

---

## 8. Hyprland (Lua) Desktop & Visual Stack

### Hyprland Configuration (`dotfiles/hypr/hyprland.lua`)
Written in Hyprland 0.55+'s native Lua API (`hl.*`):

* **Display & Color Management:**
  * `DP-1`: `3840x2160@240`, scale `1.5`, 10-bit, VRR on, `cm = "srgb"`, `sdr_eotf = "gamma24"`, `sdr_max_luminance = 400`.
  * `DP-4`: `3840x2160@240`, scale `1.5`, 10-bit, VRR off, `cm = "hdr"`, `sdr_eotf = "gamma24"`, `sdr_max_luminance = 400`.
  * `HDMI-A-2`: `3840x2160@60`, scale `1.5`, 10-bit, VRR off, `cm = "srgb"`.
  * Global rendering: `cm_enabled = true`, `cm_auto_hdr = 1`, `send_content_type = true`, `direct_scanout = 0`, `xwayland.force_zero_scaling = true`, `GDK_SCALE = 2`.
* **Look, Feel & Cursor (`modules/cursor-home.nix`):**
  * Dwindle layout, `gaps_in = 0`, `gaps_out = 0`, `rounding = 0`, `border_size = 1` (`rgba(FFFFFF22)` active / `rgba(FFFFFF10)` inactive), inactive opacity `0.94`, lightweight blur (`size = 3`, `passes = 1`, `vibrancy = 0.1696`), animations disabled globally (custom bezier/spring curves retained for instant re-enabling).
  * Cursor: `Fuchsia-Pop` v2.0.0 fetched from `ful1e5/fuchsia-cursor` and compiled declaratively into both XCursor and native Hyprcursor formats at size `48` across Hyprland, GTK, and XWayland.
  * Input: `follow_mouse = 1`, `focus_on_close = 1`, `sensitivity = -1`, touchpad natural scroll enabled.

### Keybindings (`mainMod = SUPER`)

| Binding | Action |
| :--- | :--- |
| `SUPER + Q` | Open `foot` terminal |
| `SUPER + A` | Open `rofi -show drun -theme blush` |
| `SUPER + C` / `SUPER + SHIFT + C` | Close / force-kill focused window |
| `SUPER + V` / `SUPER + SHIFT + A` / `SUPER + X` | Toggle float / pin / fullscreen |
| `SUPER + S / D / F / G` | Workspaces `1 / 2 / 3 / 4` (`DP-1`) — add `SHIFT` to move window |
| `SUPER + W / E` | Workspaces `11 / 12` (`DP-2`) — add `SHIFT` to move window |
| `SUPER + R` | Workspace `13` (`DP-1`) — add `SHIFT` to move window |
| `SUPER + Mouse Wheel / LMB / RMB` | Cycle workspace / drag window / resize window |
| `SUPER + CTRL + SHIFT + M` / `G` | Switch to **Mining Mode (iGPU)** / **Gaming Mode (RX 9070 XT)** |
| `SUPER + CTRL + SHIFT + P` | Restart `lovr-playspace` in edit mode (`lovr-redraw`) |
| `SUPER + Y` | Toggle `mangoapp` overlay |
| `SUPER + T` / `SUPER + CTRL + T` | Area screenshot to clipboard (live / frozen via `hyprpicker`) |
| `SUPER + SHIFT + T` / `SUPER + CTRL + SHIFT + T` | Area OCR (`grim` -> `slurp` -> 300% ImageMagick upscale -> `tesseract` -> `wl-copy`, live / frozen) |
| `CTRL + ALT + S` / `CTRL + ALT + V` | `vimAnywhere-hyprland` clipboard hook / editor trigger |

### Window Rules & Autostart
* **Game Tagging (`+game`):** Matches `xdg_tag = "proton-game"`, `steam_app_.*`, `cs2`, `momentum`, `Moonlight`, `gamescope`, `Minecraft.*`, and `discovery`/`thefinals`. Tagged games route to workspace `4`, center, set `content = "game"`, and set `idle_inhibit = "always"`. Fullscreen tagged games strip borders, rounding, decorations, animations, blur, dimming, and shadows while enabling `immediate = true` and `sync_fullscreen = true`.
* **Silent Workspace Assignments:** `Steam` / `looking-glass-client` -> workspace `11 silent`; `Discord` / `vesktop` -> workspace `12 silent`.
* **Floating & Media Rules:** `mangoapp` pinned top-right (`100%-w-20 20`, no focus/anim/border), `mpv` opaque without blur/dim, Picture-in-Picture floated & pinned, `zathura` at `0.9` opacity, plus floating rules for `Carla`, `clipse`, `org.gnome.Calculator`, `rquickshare`, `Save File` dialogs, `pavucontrol`, `blueman-manager`, `qt5ct`, and portals.
* **Autostart (`hyprland.start`):** Launches `hypridle`, `hyprsunset`, `pearl-miner` *(mining mode)* or `sunshine` *(gaming mode)*, `hyprpaper`, `plasma-polkit-agent`, `kdeconnect`, plus silent workspaces: WS 1 (`foot -e tmux new-session -A -s main zsh -c "fastfetch; exec zsh"`), WS 2 (`foot -e nvim`), and WS 3 (`zen-beta`).

### Terminal, Launcher, Fastfetch & Fonts
* **Foot (`dotfiles/foot/foot.ini`):** `FiraCode Nerd Font` size 18, `20x20` padding, `alpha = 0.8`, Everblush dark palette (`#141b1e` bg / `#dadada` fg), `csd.preferred = none`.
* **Rofi (`modules/rofi-home.nix` & `dotfiles/rofi/`):** Rofi 2.0+ (native Wayland merged upstream), installed via `home.packages` to preserve migrated Arch configs without Home Manager collisions. Uses `blush.rasi` (`#0A1114` bg, JetBrains Mono 14, 6 lines, 20% width), fullscreen 7-column `games.rasi`, and adi1090x themes/applets.
* **Fastfetch (`dotfiles/fastfetch/config.jsonc`):** Custom blue Nerd Font icons, color bars, and live root birth-time install age calculation.
* **Fonts (`modules/fonts.nix`):** `nerd-fonts.fira-code`, `nerd-fonts.symbols-only`, `noto-fonts`, `noto-fonts-color-emoji`, `noto-fonts-cjk-sans`, Fontconfig defaults (`FiraCode Nerd Font` monospace, `Noto Color Emoji` emoji), plus automatic bundling of any `.ttf`/`.otf`/`.ttc` placed in `~/nixos-config/fonts/`.

---

## 9. Gaming, Pro-Audio & VR Stack

* **CachyOS Kernel & Gaming (`modules/cachyos-gaming.nix`, `modules/steam.nix`):**
  * Runs the prebuilt CachyOS kernel via `nix-cachyos-kernel.overlays.pinned`.
  * Packages `pkgs/proton-cachyos.nix` and a `game-performance` wrapper (`powerprofilesctl launch -p performance` + `systemd-inhibit` for AMD P-State EPP performance mode).
* **MangoHud (`dotfiles/MangoHud/MangoHud.conf`):** Configured for `9070 XT` + `7800x3D`, top-right translucent layout (`background_alpha = 0.2`), early FPS limiter cycling `0 / 60 / 120` (`Shift_R + BackSpace`), HUD toggle (`Shift_R + Return`), preset cycle (`Shift_R + \`), 30 s logging (`Shift_L + F2`), showing GPU clocks/temps/junction/fan/power/VRAM, CPU clocks/temp/power, RAM, frametime graph, Wine, HDR, and FSR.
* **Pro-Audio PipeWire (`configuration.nix`):** `security.rtkit.enable = true` with PipeWire ALSA (64-bit & 32-bit) and PulseAudio emulation. Global `services.pipewire.jack.enable` is intentionally omitted to avoid global `LD_LIBRARY_PATH` impurity; run JACK apps (e.g., Carla) via `pw-jack`.
* **WiVRn + Pico Neo 3 VR (`modules/vr.nix`):**
  * `services.wivrn` with `openFirewall = true` (TCP/UDP `9757` + Avahi mDNS), `autoStart = false` (started on demand by `vr`), `highPriority = true` (`CAP_SYS_NICE` for smooth reprojection on the RX 9070 XT), and `steam.importOXRRuntimes = true`.
  * Loads `uinput` and adds `zeptic` to `input` for WayVR virtual input.
  * Co-launches `wayvr --replace` and `lovr-playspace` (from `nixpkgs-xr`) via the `wivrn-overlays` wrapper with clean `trap` teardown on headset disconnect.
  * `android-tools` (`adb`) + passwordless udev rule for Pico headsets (`ATTR{idVendor}=="2d40"`, `MODE="0666"`, `TAG+="uaccess"`).
  * `lovr-redraw` hotkey (`SUPER + CTRL + SHIFT + P`) restarts `lovr-playspace` in edit mode.
  * *Note:* Run `vr` (`SUPER + CTRL + SHIFT + V`) to enter VR Mode — it applies the LACT `vr` profile and launches WiVRn + Steam immediately if already in Gaming Mode, or transitions out of Mining Mode automatically first.

---

## 10. Development, Editor & Shell Environment

### Neovim / NvChad v2.5 (`modules/nvim-home.nix` & `dotfiles/nvim/`)
Mason's FHS binaries are replaced by reproducible Nix packages in `programs.neovim.extraPackages`:
* **LSPs, Toolchains & Formatters:** `lua-language-server`, `stylua` (via `conform.nvim` with LSP fallback), `vscode-langservers-extracted` (`html`, `cssls`), `clang-tools` (`clangd`), `bash-language-server`, `python-lsp-server`, `rust-analyzer` + `rustc`/`cargo`/`clippy` (`allFeatures = true`, `clippy` on save), `nil` (`nil_ls`), `jdk21`, `jdt-language-server`, `lombok`, plus `gcc`, `gnumake`, `tree-sitter`, `ripgrep`, `fd`, `nodejs`, `python3`.
* **Java (`ftplugin/java.lua`):** Loads Nix-generated `lua/nix_paths.lua` for `JavaSE-21` and `lombok.jar`, enabling decompiled references, CodeLens refresh on save, parameter inlay hints, and DAP bundles.
* **NixOS & Neovim 0.11+ Compatibility:** Uses `vim.lsp.config` / `vim.lsp.enable` (with legacy fallback), relocates `lazy-lock.json` to writable `stdpath("data")`, and auto-compiles `base46` caches on first boot.
* **Theme & Plugins:** `everblush` with `transparency = true` (plus custom colorblind-friendly `everforest_deutan` themes). Key plugins: `harpoon` v2, `yazi.nvim` (`<leader>yy`, `<leader>cw`, `<C-Up>`), `undotree` (`<leader>u`), `vim-tmux-navigator`, `nvim-treesitter-context` (2 lines), `nvim-dap`, `nvim-jdtls`, `zoxide.vim`, `telescope.nvim`, `gitsigns.nvim`.
* **Ergonomics:** Relative + absolute line numbers, 4-space soft tabs, 80-column guide, `;` -> `:`, `jk` -> `<ESC>`, centered jumps (`<C-d>zz`, `<C-u>zz`, `nzzzv`, `Nzzzv`), and `Alt+1..9` buffer switching.

### Shell, Tmux, Git & SSH
* **Zsh + Powerlevel10k (`modules/dual-gpu.nix`, `modules/dual-gpu-home.nix`):** System-wide Zsh login shell with declarative `p10k.zsh`, `fzf`, `zoxide` (`--cmd cd`), `yazi`, autosuggestions, and syntax highlighting. Auto-sources `gpu-mode.env`, wraps `hyprctl` to refresh `HYPRLAND_INSTANCE_SIGNATURE` from `systemd --user`, and guards `tmux` auto-start behind `[ -n "$DISPLAY$WAYLAND_DISPLAY" ]`.
* **Tmux (`modules/tmux-home.nix`):** Persistent `main` session layer with `sesh`, popups, Everblush theme, `vim-tmux-navigator`, and automatic Hyprland/GPU env syncing across mode switches.
* **Git, `gh`, and SSH (`modules/git-home.nix` + `configuration.nix`):**
  * `programs.git`: `user.name = "zeptic99"`, `init.defaultBranch = "main"`, `pull.rebase = true`, `push.autoSetupRemote = true`, `core.editor = "nvim"`, safe directories for `/etc/nixos` and `/home/zeptic/nixos-config`, and untracked `~/.config/git/local.inc` for private email.
  * `programs.gh`: SSH protocol (`git_protocol = "ssh"`) + credential helper.
  * `programs.ssh`: Pins `github.com` to `~/.ssh/id_ed25519` (`IdentitiesOnly = true`, `AddKeysToAgent = "yes"`), paired with `programs.ssh.startAgent = true`.
* **Core Utilities (`configuration.nix`):** `git`, `wget`, `python3`, `foot`, `grim`, `slurp`, `hyprpicker`, `imagemagick`, `tesseract`, `psmisc`, `wl-clipboard`, `libnotify`, plus a commented `davinci-resolve-studio` slot ready once the Blackmagic zip is prefetched.

---

## 11. Productivity, Browser & Communications

* **Zen Browser (`modules/zen-home.nix`):** `zen-beta` from `zen-browser-flake`, autostarted silently on workspace `3`, with `MOZ_LEGACY_PROFILES=1` so the migrated Arch profile in `~/.config/zen` binds cleanly across `/nix/store` path changes.
* **Obsidian & Super Productivity (`modules/productivity-home.nix`):** Native Wayland (`NIXOS_OZONE_WL = "1"`) with mutable local state in `~/.config/obsidian`, `~/Documents/HowISleepKnowing/howisleepknowing`, and `~/.config/superProductivity`.
* **Syncthing (`modules/productivity-home.nix` & `configuration.nix`):** Home Manager user service with firewall ports TCP `22000` and UDP `22000`, `21027` open; device ID and certificates persist in `~/.local/state/syncthing`.
* **Discord (`modules/discord-home.nix`):** Declarative `pkgs.discord` on native Wayland (`NIXOS_OZONE_WL = "1"`), routed silently to workspace `12` in Hyprland, with `"SKIP_HOST_UPDATE": true` in `~/.config/discord/settings.json`.
* **KDE Connect (`modules/kdeconnect.nix`):** System service + firewall rules, autostarted inside Hyprland via `systemctl --user start kdeconnect`.

---

## 12. Daily Workflow, Maintenance & Disaster Recovery

### Applying Changes
Flakes only see Git-tracked files—always stage new files before rebuilding:

```bash
cd ~/nixos-config
git add -A
git commit -m "Describe change"
sudo nixos-rebuild switch --flake ~/nixos-config#ZeteonMK3
git push
```

*(Use `sudo nixos-rebuild boot --flake ~/nixos-config#ZeteonMK3` instead of `switch` whenever changing display managers like `greetd`/SDDM so your active Wayland session isn't terminated mid-command.)*

### Updating & Garbage Collection

```bash
nix flake update --flake ~/nixos-config
sudo nixos-rebuild switch --flake ~/nixos-config#ZeteonMK3
sudo nix-collect-garbage -d
```

### Fresh-Machine Bootstrap Checklist
After cloning this repo and running `nixos-install --flake ~/nixos-config#ZeteonMK3`, restore these untracked local files for 100% parity:
1. `~/.ssh/id_ed25519` (`chmod 600`) & `~/.config/gh/hosts.yml` (`chmod 600`) — GitHub auth
2. `~/.config/git/local.inc` — Private `[user] email = ...` override
3. `~/.config/pearl-miner/env` — Kryptex mining wallet environment
4. `/etc/lact/config.yaml` — Copy from `backups/lact-config.yaml` and restart `lactd`
5. `~/.local/state/syncthing/` — Preserves Syncthing Device ID, paired peers, and Obsidian vault sync
6. `~/.config/zen/`, `~/.config/obsidian/`, `~/.config/superProductivity/`, `~/.config/discord/settings.json` — Local app state
