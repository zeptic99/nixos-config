{ config, lib, pkgs, ... }:

let
  mkSpScript = name: src:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = [ pkgs.python3 pkgs.wl-clipboard ];
      text = ''
        exec python3 "${src}" "$@"
      '';
    };

  sp-apply = mkSpScript "sp-apply" ../scripts/sp-apply.py;
  sp-dump = mkSpScript "sp-dump" ../scripts/sp-dump.py;
in
{
  # Enable native Wayland rendering for Electron apps (Obsidian, Super Productivity) under Hyprland
  home.sessionVariables = {
    NIXOS_OZONE_WL = "1";
  };

  home.packages = with pkgs; [
    sp-apply
    sp-dump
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
