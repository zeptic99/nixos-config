{ config, lib, pkgs, ... }:

let
  fuchsia-pop-cursor = pkgs.stdenvNoCC.mkDerivation {
    pname = "fuchsia-pop-cursor";
    version = "2.0.0";

    src = pkgs.fetchurl {
      url = "https://github.com/ful1e5/fuchsia-cursor/releases/download/v2.0.0/Fuchsia-Pop.tar.gz";
      hash = "sha256-tNrElSkBRrDZ7YzHgt4ZFcEbGIdkU1jxLBlrA4cPYmU=";
    };

    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall
      mkdir -p work "$out/share/icons/Fuchsia-Pop"
      tar -xf "$src" -C work
      THEME_DIR="$(dirname "$(find work -maxdepth 3 -name index.theme | head -n1)")"
      cp -a "$THEME_DIR/." "$out/share/icons/Fuchsia-Pop/"
      runHook postInstall
    '';
  };
in
{
  home.pointerCursor = {
    enable = true;
    package = fuchsia-pop-cursor;
    name = "Fuchsia-Pop";
    size = 32;
    gtk.enable = true;
    x11.enable = true;
  };
}
