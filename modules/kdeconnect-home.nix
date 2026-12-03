{ config, lib, pkgs, ... }:

{
  # Declarative systemd user service for kdeconnectd
  services.kdeconnect = {
    enable = true;
  };
}
