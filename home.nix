{ config, pkgs, ... }:

{
  imports = [
    ./modules/dual-gpu-home.nix
    ./modules/tmux-home.nix
    ./modules/zen-home.nix
    ./modules/nvim-home.nix
    ./modules/git-home.nix
    ./modules/cursor-home.nix
    ./modules/kdeconnect-home.nix
    ./modules/rofi-home.nix
    ./modules/productivity-home.nix
    ./modules/steam-home.nix
    ./modules/discord-home.nix
    ./modules/guitar-home.nix
    ./modules/re-home.nix
    ./modules/monitoring-home.nix
    ./modules/theme-home.nix
  ];

  home.username = "zeptic";
  home.homeDirectory = "/home/zeptic";
  home.stateVersion = "26.11";

  home.packages = with pkgs; [
    fastfetch
    pipewire.jack
  ];

  xdg.configFile = {
    "hypr/hyprland.lua".source = ./dotfiles/hypr/hyprland.lua;
    "hypr/monitors" = {
      source = ./dotfiles/hypr/monitors;
      recursive = true;
    };
    "foot" = {
      source = ./dotfiles/foot;
      recursive = true;
    };
    "fastfetch" = {
      source = ./dotfiles/fastfetch;
      recursive = true;
    };
  };

  programs.home-manager.enable = true;
}
