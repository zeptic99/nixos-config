{ config, lib, pkgs, ... }:

{
  # Unified plugin discovery across yabridge (~/.clap, ~/.vst3) and NixOS system plugins
  home.sessionVariables = {
    CLAP_PATH = "$HOME/.clap:/run/current-system/sw/lib/clap";
    LV2_PATH  = "$HOME/.lv2:/run/current-system/sw/lib/lv2";
    VST3_PATH = "$HOME/.vst3:/run/current-system/sw/lib/vst3";
    VST_PATH  = "$HOME/.vst:/run/current-system/sw/lib/vst";
  };

  # Automatically link Nix-managed REAPER SWS & ReaPack extensions and pin yabridgectl path
  home.activation.setupGuitarRig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    mkdir -p "$HOME/.config/REAPER/UserPlugins" "$HOME/.clap" "$HOME/.vst3"
    for extDir in "${pkgs.reaper-sws-extension}" "${pkgs.reaper-reapack-extension}"; do
      for so in $(find "$extDir" -name '*.so' 2>/dev/null); do
        ln -sfn "$so" "$HOME/.config/REAPER/UserPlugins/$(basename "$so")"
      done
    done
    "${pkgs.yabridgectl}/bin/yabridgectl" set --path="${pkgs.yabridge}/lib" >/dev/null 2>&1 || true
  '';
}
