{ config, lib, pkgs, ... }:

{
  # Install KDE Connect system-wide and open firewall ports (TCP/UDP 1714-1764)
  programs.kdeconnect.enable = true;
}
