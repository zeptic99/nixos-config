{ config, lib, pkgs, ... }:

{
  # Mount existing @games Btrfs subvolume on the NixOS NVMe
  fileSystems."/games" = {
    device = "/dev/disk/by-uuid/373be454-5ca4-4cbd-ad4f-515f5110d6c5";
    fsType = "btrfs";
    options = [ "subvol=@games" "compress=zstd" "noatime" "nofail" ];
  };

  systemd.tmpfiles.rules = [
    "d /games 0755 zeptic users -"
  ];

  # Controller & VR udev rules (DualSense, Xbox, Switch Pro, Steam Input, OpenVR/OpenXR)
  hardware.steam-hardware.enable = true;

  # Extend programs.steam declared in modules/cachyos-gaming.nix
  programs.steam = {
    extest.enable = true;
    protontricks.enable = true;

    # Merges with proton-cachyos from cachyos-gaming.nix
    extraCompatPackages = with pkgs; [
      proton-ge-bin
    ];

    # Extra libraries/tools inside Steam's FHS sandbox (gamescope, MangoHud, controller firmware)
    extraPackages = with pkgs; [
      gamescope
      mangohud
      hidapi
      keyutils
      libkrb5
      libpng
      libpulseaudio
      libvorbis
      stdenv.cc.cc.lib
    ];
  };

  # Match Hyprland 4K 1.5x monitor scaling under xwayland.force_zero_scaling & prefer RADV
  environment.sessionVariables = {
    STEAM_FORCE_DESKTOPUI_SCALING = "1.5";
    AMD_VULKAN_ICD = "RADV";
  };

  environment.systemPackages = with pkgs; [
    steam-run
  ];
}
