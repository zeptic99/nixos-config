{ config, lib, pkgs, ... }:

{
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

    # Hard-pin WiVRn (Vulkan compositor, Vulkan Video encoder, and WayVR) to the RX 9070 XT
    monadoEnvironment = {
      MESA_VK_DEVICE_SELECT = "1002:7550";
      MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE = "1";
      DRI_PRIME = "pci-0000_03_00_0";
    };

    # Auto-launch WayVR whenever the Pico Neo 3 connects to WiVRn
    config = {
      enable = true;
      json = {
        application = [ pkgs.wayvr ];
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
  ];
}
