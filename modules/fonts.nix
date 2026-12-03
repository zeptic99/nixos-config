{ config, lib, pkgs, ... }:

let
  # Automatically packages any .ttf/.otf/.ttc files committed under ~/nixos-config/fonts/
  localFontsDir = ../fonts;
  hasLocalFonts = builtins.pathExists localFontsDir;

  customLocalFonts = pkgs.runCommand "custom-local-fonts" { } ''
    mkdir -p "$out/share/fonts/truetype" "$out/share/fonts/opentype"
    find ${localFontsDir} -type f \( -iname '*.ttf' -o -iname '*.ttc' \) -exec cp -L {} "$out/share/fonts/truetype/" \;
    find ${localFontsDir} -type f -iname '*.otf' -exec cp -L {} "$out/share/fonts/opentype/" \;
  '';
in
{
  fonts = {
    enableDefaultPackages = true;
    fontDir.enable = true;

    packages = (with pkgs; [
      nerd-fonts.fira-code
      nerd-fonts.symbols-only
      noto-fonts
      noto-fonts-color-emoji
      noto-fonts-cjk-sans
    ]) ++ lib.optional hasLocalFonts customLocalFonts;

    fontconfig = {
      enable = true;
      defaultFonts = {
        monospace = [ "FiraCode Nerd Font" ];
        emoji = [ "Noto Color Emoji" ];
      };
    };
  };
}
