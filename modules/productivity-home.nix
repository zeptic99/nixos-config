{ config, lib, pkgs, ... }:

{
  # Enable native Wayland rendering for Electron apps (Obsidian, Super Productivity) under Hyprland
  home.sessionVariables = {
    NIXOS_OZONE_WL = "1";
  };

  home.packages = with pkgs; [
    obsidian
    super-productivity
  ];

  # Declarative Syncthing user service; keep overrideDevices/overrideFolders false
  # so your migrated Arch Device ID, paired peers, and folder configs in config.xml stay active.
  services.syncthing = {
    enable = true;
    configDir = "${config.home.homeDirectory}/.local/state/syncthing";
    overrideDevices = false;
    overrideFolders = false;
  };
}
