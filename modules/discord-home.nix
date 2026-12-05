{ config, lib, pkgs, ... }:

{
  home.packages = with pkgs; [
    discord
  ];

  # Ensure Electron apps (including Discord) run natively on Wayland
  home.sessionVariables.NIXOS_OZONE_WL = lib.mkDefault "1";
}
