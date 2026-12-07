{ config, lib, pkgs, ... }:

{
  services.hardware.openrgb = {
    enable = true;
    motherboard = "amd";
    package = pkgs.openrgb-with-all-plugins or pkgs.openrgb;
  };

  environment.systemPackages = with pkgs; [
    i2c-tools
  ];
}
