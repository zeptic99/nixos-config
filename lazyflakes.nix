# Managed by lazyflakes: this file is rewritten whenever packages or options
# are changed there, so changes made here by hand are lost.
# Import it once from your configuration:  imports = [ ./lazyflakes.nix ];
{ config, lib, pkgs, ... }:
{
  nixpkgs.config.allowUnfree = lib.mkDefault (true); # lazyflakes:option unfree

  environment.systemPackages = [
    pkgs.spotify # lazyflakes:pkg stable spotify
    pkgs.pavucontrol # lazyflakes:pkg stable pavucontrol
  ];

  # What lazyflakes installed, kept in each generation for rollbacks.
  environment.etc."lazyflakes/system.json".text = "{\"packages\":[{\"channel\":\"stable\",\"attr\":\"spotify\"},{\"channel\":\"stable\",\"attr\":\"pavucontrol\"}],\"options\":[\"unfree\"]}";
}
