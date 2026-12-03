{ config, lib, pkgs, ... }:

let
  hasLocalThemes = builtins.pathExists ../dotfiles/rofi-themes;
in
{
  # Rofi 2.0+ in nixpkgs includes native Wayland support (rofi-wayland was merged into rofi).
  # Installed via home.packages instead of programs.rofi so Home Manager does not generate
  # a conflicting config.rasi over your migrated Arch dotfiles.
  home.packages = with pkgs; [
    rofi
  ];

  xdg.configFile."rofi" = {
    source = ../dotfiles/rofi;
    recursive = true;
  };

  xdg.dataFile."rofi/themes" = lib.mkIf hasLocalThemes {
    source = ../dotfiles/rofi-themes;
    recursive = true;
  };
}
