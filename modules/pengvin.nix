{ config, lib, pkgs, ... }:

let
  xPkg = new: old: if pkgs ? ${new} then pkgs.${new} else pkgs.xorg.${old};

  pengvin-env = pkgs.buildFHSEnv {
    name = "pengvin-env";

    targetPkgs = pkgs: with pkgs; [
      # Toolchain required by install.sh & cargo build
      rustup
      gcc
      clang
      lld
      binutils
      gnumake
      cmake
      ninja
      pkg-config
      python3
      git
      curl
      wget
      unzip
      gnutar
      xz
      zstd
      jq
      which
      file
      patchelf

      # Graphics, Wayland/X11 GUI, Vulkan & system libraries
      vulkan-loader
      vulkan-headers
      vulkan-tools
      libGL
      libdrm
      stdenv.cc.cc.lib
      openssl
      (lib.getDev openssl)
      zlib
      (lib.getDev zlib)
      wayland
      (lib.getDev wayland)
      libxkbcommon
      (lib.getDev libxkbcommon)
      (xPkg "libx11" "libX11")
      (xPkg "libxcursor" "libXcursor")
      (xPkg "libxi" "libXi")
      (xPkg "libxrandr" "libXrandr")
      (xPkg "libxcb" "libxcb")
      fontconfig
      freetype
      gtk3
      glib
      dbus
      (lib.getDev dbus)
      alsa-lib
      (lib.getDev alsa-lib)
      pipewire
      udev
      (lib.getDev udev)
      xdg-utils
    ];

    multiPkgs = pkgs: with pkgs; [
      vulkan-loader
      libGL
      stdenv.cc.cc.lib
      zlib
      openssl
      libdrm
      wayland
      (xPkg "libx11" "libX11")
      alsa-lib
      pipewire
    ];

    profile = ''
      export RUSTUP_HOME="$HOME/.rustup"
      export CARGO_HOME="$HOME/.cargo"
      export PATH="$CARGO_HOME/bin:$PATH"
      export PKG_CONFIG_PATH="/usr/lib/pkgconfig:/usr/share/pkgconfig"
    '';

    runScript = "bash";
  };

  # Wrapper so `pengvin` (and its .desktop entry) runs inside the FHS namespace
  pengvin-wrapper = pkgs.writeShellScriptBin "pengvin" ''
    exec ${pengvin-env}/bin/pengvin-env -c \
      'exec "''${XDG_DATA_HOME:-$HOME/.local/share}/PengVIn/current/pengvin" "$@"' \
      pengvin "$@"
  '';
in
{
  environment.systemPackages = [
    pengvin-env
    pengvin-wrapper
  ];
}
