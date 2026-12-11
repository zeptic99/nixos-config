{ config, lib, pkgs, ... }:

let
  mako-renderer = pkgs.callPackage ../pkgs/mako-renderer.nix { };
in
{
  # Register 64-bit & 32-bit implicit Vulkan layer manifests for native apps and Steam Pressure Vessel
  hardware.graphics.extraPackages = [
    mako-renderer
  ];

  environment.systemPackages = [
    mako-renderer
  ];
}
