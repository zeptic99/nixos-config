{ config, lib, pkgs, ... }:

{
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
  };

  # Passwordless ADB access for Pico headsets (Vendor ID 2d40) for sideloading and USB mode
  services.udev.extraRules = ''
    SUBSYSTEM=="usb", ATTR{idVendor}=="2d40", MODE="0666", TAG+="uaccess"
  '';

  environment.systemPackages = with pkgs; [
    android-tools
  ];
}
