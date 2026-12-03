{ config, lib, pkgs, ... }:

{
  home.pointerCursor = {
    package = pkgs.fuchsia-cursor;
    name = "Fuchsia";
    size = 32;
    gtk.enable = true;
    x11.enable = true;
  };
}
