{ config, lib, pkgs, ... }:

let
  # Workaround for NixOS/nixpkgs#587050 (Discord 1.0.171+ removed legacy module updater):
  # inject disableUpdater and localModulesRoot into build_info.json so bundled modules resolve.
  discord-fixed = pkgs.discord.override {
    unwrappedDiscord = pkgs.discord.unwrappedDiscord.overrideAttrs (old: {
      nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.jq ];
      postInstall = (old.postInstall or "") + ''
        for app in $out/opt/*/; do
          if [ -f "''${app}resources/build_info.json" ]; then
            jq --arg root "''${app}modules" \
              '. + { disableUpdater: true, localModulesRoot: $root }' \
              "''${app}resources/build_info.json" > build_info.json
            install -m444 build_info.json "''${app}resources/build_info.json"
          fi
        done
      '';
    });
  };
in
{
  home.packages = [
    discord-fixed
  ];

  # Ensure Electron apps (including Discord) run natively on Wayland
  home.sessionVariables.NIXOS_OZONE_WL = lib.mkDefault "1";
}
