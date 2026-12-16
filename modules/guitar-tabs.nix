{ config, lib, pkgs, ... }:

let
  optionalPkg = name: lib.optional (pkgs ? ${name}) pkgs.${name};

  # Launch TuxGuitar inside PipeWire's JACK shim for direct MIDI routing to REAPER
  tuxguitar-jack = pkgs.writeShellApplication {
    name = "tuxguitar-jack";
    runtimeInputs = with pkgs; [
      pipewire
      pipewire.jack
      tuxguitar
    ];
    text = ''
      exec pw-jack tuxguitar "$@"
    '';
  };
in
{
  # Expose installed .sf2 SoundFonts under /run/current-system/sw/share/soundfonts
  environment.pathsToLink = [
    "/share/soundfonts"
  ];

  environment.systemPackages = (with pkgs; [
    tuxguitar
    tuxguitar-jack
    fluidsynth
  ]) ++ optionalPkg "soundfont-fluid"
     ++ optionalPkg "soundfont-generaluser"
     ++ optionalPkg "x42-avldrums"
     ++ optionalPkg "sfizz"
     ++ optionalPkg "sfizz-ui"
     ++ optionalPkg "drumgizmo";
}
