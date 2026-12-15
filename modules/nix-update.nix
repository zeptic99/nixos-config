{ pkgs, ... }:

let
  nix-update = pkgs.writeShellScriptBin "nix-update" ''
    exec ${pkgs.bash}/bin/bash "$HOME/nixos-config/scripts/nix-update.sh" "$@"
  '';
in
{
  environment.systemPackages = [
    nix-update
  ];
}
