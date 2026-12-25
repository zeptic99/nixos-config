{ lib, pkgs, ... }:

let
  # Wrap Carla so launching it from rofi or a terminal automatically connects
  # through PipeWire's JACK shim (without global LD_LIBRARY_PATH impurity)
  # and discovers system LV2/LADSPA/VST/CLAP plugins.
  carla-pw = pkgs.symlinkJoin {
    name = "carla-pipewire";
    paths = [ pkgs.carla ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      if [ -L "$out/bin" ]; then
        rm "$out/bin"
        mkdir -p "$out/bin"
        for b in "${pkgs.carla}/bin/"*; do
          ln -s "$b" "$out/bin/$(basename "$b")"
        done
      fi

      for bin in "$out/bin/"*; do
        if [ -f "$bin" ] && [ -x "$bin" ]; then
          wrapProgram "$bin" \
            --prefix LD_LIBRARY_PATH : "${pkgs.pipewire.jack}/lib" \
            --suffix LV2_PATH : "/run/current-system/sw/lib/lv2" \
            --suffix LADSPA_PATH : "/run/current-system/sw/lib/ladspa" \
            --suffix VST_PATH : "/run/current-system/sw/lib/vst" \
            --suffix VST3_PATH : "/run/current-system/sw/lib/vst3" \
            --suffix CLAP_PATH : "/run/current-system/sw/lib/clap"
        fi
      done

      if [ -L "$out/share" ]; then
        rm "$out/share"
        mkdir -p "$out/share"
        for entry in "${pkgs.carla}/share/"*; do
          ln -s "$entry" "$out/share/$(basename "$entry")"
        done
      fi

      if [ -e "$out/share/applications" ]; then
        rm -rf "$out/share/applications"
        mkdir -p "$out/share/applications"
        for f in "${pkgs.carla}/share/applications/"*.desktop; do
          [ -e "$f" ] || continue
          base="$(basename "$f")"
          cp "$f" "$out/share/applications/$base"
          chmod 644 "$out/share/applications/$base"
          substituteInPlace "$out/share/applications/$base" \
            --replace-quiet "${pkgs.carla}/bin/" "$out/bin/"
        done
      fi
    '';
  };
in
{
  environment.systemPackages = [
    (lib.hiPrio carla-pw)
    pkgs.pipewire.jack
  ];
}
