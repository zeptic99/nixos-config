{ config, lib, pkgs, ... }:

{
  # Enable native Wayland rendering for Electron apps (Obsidian, Super Productivity) under Hyprland
  home.sessionVariables = {
    NIXOS_OZONE_WL = "1";
  };

  home.packages = with pkgs; [
    obsidian
    super-productivity
    syncthing
  ];

  # Declarative Syncthing user service; Syncthing natively uses ~/.local/state/syncthing
  # on Linux, preserving your migrated Arch Device ID, paired peers, and folder configs.
  services.syncthing = {
    enable = true;
    overrideDevices = false;
    overrideFolders = false;
  };
}
