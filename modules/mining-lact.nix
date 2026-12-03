{ config, lib, pkgs, ... }:

let
  bzminer = pkgs.callPackage ../pkgs/bzminer.nix { };
in
{
  # Unlock AMD overdrive for LACT while keeping GFXOFF active for proper GPU idling
  hardware.amdgpu.overdrive = {
    enable = true;
    ppfeaturemask = "0xfff7ffff";
  };

  # Native LACT daemon + GUI/CLI (leave services.lact.settings unset so /etc/lact/config.yaml stays writable for profile switching)
  services.lact.enable = true;

  # Declaratively packaged bzminer available on PATH
  environment.systemPackages = [
    bzminer
  ];
}
