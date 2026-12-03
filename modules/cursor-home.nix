{ config, lib, pkgs, ... }:

let
  themeName = "Fuchsia-Pop";
  cursorSize = 32;

  fuchsia-pop-cursor = pkgs.stdenvNoCC.mkDerivation {
    pname = "fuchsia-pop-cursor";
    version = "2.0.0";

    src = pkgs.fetchurl {
      url = "https://github.com/ful1e5/fuchsia-cursor/releases/download/v2.0.0/Fuchsia-Pop.tar.gz";
      hash = "sha256-tNrElSkBRrDZ7YzHgt4ZFcEbGIdkU1jxLBlrA4cPYmU=";
    };

    nativeBuildInputs = [
      pkgs.hyprcursor
      pkgs.xcur2png
    ];

    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall
      mkdir -p work hc-work hc-out "$out/share/icons/${themeName}"
      tar -xf "$src" -C work

      CURSORS_DIR="$(find work -maxdepth 3 -type d -name cursors | head -n1)"
      THEME_DIR="$(dirname "$CURSORS_DIR")"
      cp -a "$THEME_DIR/." "$out/share/icons/${themeName}/"

      if [ ! -f "$out/share/icons/${themeName}/index.theme" ]; then
        printf '[Icon Theme]\nName=%s\n' "${themeName}" > "$out/share/icons/${themeName}/index.theme"
      fi

      # Convert XCursor theme to native Hyprcursor format inside the same icon dir
      hyprcursor-util --extract "$out/share/icons/${themeName}" --output "$PWD/hc-work"
      WORK_DIR="$(dirname "$(find "$PWD/hc-work" -maxdepth 3 -name manifest.hl | head -n1)")"
      sed -i -E 's|^name[[:space:]]*=.*|name = ${themeName}|' "$WORK_DIR/manifest.hl"
      hyprcursor-util --create "$WORK_DIR" --output "$PWD/hc-out"
      COMPILED_DIR="$(dirname "$(find "$PWD/hc-out" -maxdepth 3 -name manifest.hl | head -n1)")"
      cp -a "$COMPILED_DIR/manifest.hl" "$COMPILED_DIR/hyprcursors" "$out/share/icons/${themeName}/"

      runHook postInstall
    '';
  };
in
{
  gtk.enable = lib.mkDefault true;

  home.pointerCursor = {
    enable = true;
    package = fuchsia-pop-cursor;
    name = themeName;
    size = cursorSize;
    dotIcons.enable = true;
    gtk.enable = true;
    x11.enable = true;
    hyprcursor = {
      enable = true;
      size = cursorSize;
    };
  };
}
