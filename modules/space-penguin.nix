{ pkgs, space-penguin, ... }:

let
  spacePenguinPkg = space-penguin.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  environment.systemPackages = [
    spacePenguinPkg
  ];

  # Loads $out/lib/udev/rules.d/99-space-penguin.rules for wired USB/HID & 2.4 GHz dongle access
  services.udev.packages = [
    spacePenguinPkg
  ];
}
