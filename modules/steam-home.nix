{ config, lib, pkgs, ... }:

let
  hasMangoHud = builtins.pathExists ../dotfiles/MangoHud;
in
{
  xdg.configFile."MangoHud" = lib.mkIf hasMangoHud {
    source = ../dotfiles/MangoHud;
    recursive = true;
  };
}
