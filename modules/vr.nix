{ config, lib, pkgs, nixpkgs-xr, ... }:

let
  # Patch upstream lovr-playspace to:
  # 1) enable alpha passthrough instead of submitting a solid black void
  # 2) enter redraw/edit mode immediately when LOVR_PLAYSPACE_REDRAW=1 (without deleting points.json first)
  lovr-playspace = nixpkgs-xr.packages.${pkgs.stdenv.hostPlatform.system}.lovr-playspace.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      substituteInPlace "$out/share/lovr-playspace/main.lua" \
        --replace-fail 'function lovr.load()' 'function lovr.load()
    lovr.headset.setPassthrough(true)
    lovr.graphics.setBackgroundColor(0.0, 0.0, 0.0, 0.0)'

      substituteInPlace "$out/share/lovr-playspace/main.lua" \
        --replace-fail 'if not lovr.filesystem.isFile(pointsPath) then' \
        'if os.getenv("LOVR_PLAYSPACE_REDRAW") == "1" or not lovr.filesystem.isFile(pointsPath) then'
    '';
  });

  # One-shot redraw launcher bound in Hyprland (SUPER + CTRL + SHIFT + P)
  lovr-redraw = pkgs.writeShellApplication {
    name = "lovr-redraw";
    runtimeInputs = [
      lovr-playspace
      pkgs.procps
      pkgs.libnotify
    ];
    text = ''
      # Stop any running lovr-playspace instance without touching WayVR or WiVRn
      pkill -f '/share/lovr-playspace' 2>/dev/null || true
      for _ in {1..20}; do
        pgrep -f '/share/lovr-playspace' >/dev/null 2>&1 || break
        sleep 0.1
      done

      notify-send "lovr-playspace" "Redraw mode: tap A to place corners, hold A (3s) to save." || true

      export MESA_VK_DEVICE_SELECT="1002:7550"
      export MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE="1"
      export DRI_PRIME="pci-0000_03_00_0"
      export XR_ENABLE_API_LAYERS=""
      export LOVR_PLAYSPACE_REDRAW="1"

      exec lovr-playspace
    '';
  };

  # WiVRn's config.json "application" launches one command; wrap both overlays
  # and tear both down cleanly when WiVRn disconnects (including any respawned lovr-playspace).
  wivrn-overlays = pkgs.writeShellApplication {
    name = "wivrn-overlays";
    runtimeInputs = [
      pkgs.wayvr
      lovr-playspace
      pkgs.procps
    ];
    text = ''
      pids=()
      cleanup() {
        for pid in "''${pids[@]}"; do
          kill "$pid" 2>/dev/null || true
        done
        pkill -f '/share/lovr-playspace' 2>/dev/null || true
        wait 2>/dev/null || true
      }
      trap cleanup EXIT INT TERM

      wayvr --replace &
      pids+=("$!")

      XR_ENABLE_API_LAYERS="" lovr-playspace &
      pids+=("$!")

      wait
    '';
  };
in
{
  # Prebuilt binary cache for nixpkgs-xr (avoids compiling LÖVR from source)
  nix.settings = {
    extra-substituters = [ "https://nix-community.cachix.org" ];
    extra-trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    ];
  };

  # Virtual input support so WayVR initializes cleanly without input warnings
  boot.kernelModules = [ "uinput" ];
  users.users.zeptic.extraGroups = [ "input" ];

  services.wivrn = {
    enable = true;
    # Opens TCP/UDP 9757 and enables Avahi mDNS discovery for the Pico Neo 3
    openFirewall = true;
    # Starts the wivrn systemd user service on graphical login
    autoStart = false;
    # Grants CAP_SYS_NICE for asynchronous reprojection on the RX 9070 XT
    highPriority = true;

    # Exports PRESSURE_VESSEL_IMPORT_OPENXR_1_RUNTIMES=1 so Steam Proton games
    # discover WiVRn automatically without per-game launch flags
    steam.importOXRRuntimes = true;

    # Hard-pin WiVRn (Vulkan compositor, Vulkan Video encoder, and overlays) to the RX 9070 XT
    monadoEnvironment = {
      MESA_VK_DEVICE_SELECT = "1002:7550";
      MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE = "1";
      DRI_PRIME = "pci-0000_03_00_0";
    };

    # Auto-launch both WayVR and lovr-playspace whenever the Pico Neo 3 connects
    config = {
      enable = true;
      json = {
        application = [ wivrn-overlays ];
      };
    };
  };

  # Passwordless ADB access for Pico headsets (Vendor ID 2d40) for sideloading and USB mode
  services.udev.extraRules = ''
    SUBSYSTEM=="usb", ATTR{idVendor}=="2d40", MODE="0666", TAG+="uaccess"
  '';

  environment.systemPackages = with pkgs; [
    android-tools
    wayvr
    lovr-playspace
    lovr-redraw
    wivrn-overlays
  ];
}
