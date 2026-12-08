{ config, lib, pkgs, ... }:

let
  wineYabridge = pkgs.wineWow64Packages.yabridge or pkgs.wineWowPackages.yabridge;
  optionalPkg = name: lib.optional (pkgs ? ${name}) pkgs.${name};

  neuralrack = pkgs.callPackage ../pkgs/neuralrack.nix { };
  rigroom = pkgs.callPackage ../pkgs/rigroom.nix { };

  mkScript = name: extraPath: file:
    pkgs.writeShellScriptBin name ''
      export PATH="${lib.makeBinPath extraPath}:$PATH"
      ${lib.removePrefix "#!/usr/bin/env bash\n" (builtins.readFile file)}
    '';

  guitar-rig = mkScript "guitar-rig" (with pkgs; [
    coreutils
    procps
    libnotify
    pipewire
    pipewire.jack
    reaper
    rigroom
      python3
  ]) ../scripts/guitar-rig.sh;

  hypertune-install = mkScript "hypertune-install" (with pkgs; [
    coreutils
    wineYabridge
    winetricks
    yabridge
    yabridgectl
  ]) ../scripts/hypertune-install.sh;
in
{
  # Allow PipeWire to drop down to 32/64 samples on demand without forcing it globally
  services.pipewire.extraConfig.pipewire."92-guitar-lowlatency" = {
    "context.properties" = {
      "default.clock.min-quantum" = 32;
      "default.clock.allowed-rates" = [ 44100 48000 96000 ];
    };
  };

  # Ensure realtime scheduling & memlock permissions for @audio
  security.pam.loginLimits = [
    { domain = "@audio"; item = "rtprio"; type = "-"; value = "95"; }
    { domain = "@audio"; item = "memlock"; type = "-"; value = "unlimited"; }
  ];

  # Link system-installed CLAP/LV2/VST3 plugins into /run/current-system/sw/lib/*
  environment.pathsToLink = [
    "/lib/clap"
    "/lib/lv2"
    "/lib/vst"
    "/lib/vst3"
  ];

  environment.systemPackages = (with pkgs; [
    # Hosts & Extensions
    reaper
    reaper-sws-extension
    reaper-reapack-extension
    rigroom

    # Windows Plugin Bridge (HyperTune METAL V2 / 1.3 CLAP)
    yabridge
    yabridgectl
    wineYabridge
    winetricks

    # Amp/IR Engine & Native CLAP/LV2 Post-FX
    neuralrack
    lsp-plugins
    calf
    x42-plugins

    # PipeWire-JACK & Visual Patchbay
    pipewire.jack
    qpwgraph

    # Toggle & Installer Helpers
    guitar-rig
    hypertune-install
  ]) ++ optionalPkg "dragonfly-reverb"
     ++ optionalPkg "chow-tape-model";
}
