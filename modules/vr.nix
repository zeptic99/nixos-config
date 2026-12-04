{ config, lib, pkgs, nixpkgs-xr, ... }:

let
  lovr-playspace = nixpkgs-xr.packages.${pkgs.stdenv.hostPlatform.system}.lovr-playspace;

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

      lovr-playspace &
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
