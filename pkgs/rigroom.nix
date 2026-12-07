{ lib
, appimageTools
, fetchurl
, pipewire
, libjack2
, libsecret
}:

let
  pname = "rigroom";
  version = "0.13.0";
  src = fetchurl {
    url = "https://github.com/toiminimi/RigRoom/releases/download/v0.13.0/RigRoom-0.13.0-x86_64.AppImage";
    hash = "sha256-hNece5ZtOEXKilAKsC40AJzPghTZGy1Uvi0KGJ4XhUs=";
  };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraPkgs = pkgs: [
    pipewire.jack
    libjack2
    libsecret
  ];

  meta = with lib; {
    description = "Visual Linux guitar/bass rig host (LV2/VST3/CLAP) with scenes and TONE3000";
    homepage = "https://github.com/toiminimi/RigRoom";
    license = licenses.gpl3Only;
    platforms = [ "x86_64-linux" ];
    mainProgram = "rigroom";
  };
}
