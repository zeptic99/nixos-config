{ config, lib, pkgs, nixpkgs-xr, ... }:

let
  # Patch upstream lovr-playspace so LÖVR enables alpha passthrough instead of
  # submitting an opaque black void over WayVR's passthrough stream.
  lovr-playspace = nixpkgs-xr.packages.${pkgs.stdenv.hostPlatform.system}.lovr-playspace.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      substituteInPlace "$out/share/lovr-playspace/main.lua" \
        --replace-fail 'function lovr.load()' 'function lovr.load()
    lovr.headset.setPassthrough(true)
    lovr.graphics.setBackgroundColor(0.0, 0.0, 0.0, 0.0)'
    '';
  });

  # WiVRn's config.json "application" launches one command; wrap both overlays
  # and tear both down cleanly when WiVRn disconnects.
  wivrn-overlays = pkgs.writeShellApplication {
    name = "wivrn-overlays";
    runtimeInputs = [
      pkgs.wayvr
      lovr-playspace
    ];
    text = ''
      pids=()
      cleanup() {
        for pid in "''${pids[@]}"; do
          kill "$pid" 2>/dev/null || true
        done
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
    autoStart = true;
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
    wivrn-overlays
  ];
}
