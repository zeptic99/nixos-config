{ config, lib, pkgs, ... }:

let
  mako-renderer = pkgs.callPackage ../pkgs/mako-renderer.nix { };

  xPkg = new: old:
    if pkgs ? ${new} then pkgs.${new}
    else if pkgs ? xorg && pkgs.xorg ? ${old} then pkgs.xorg.${old}
    else null;

  optionalPkg = name: if pkgs ? ${name} then pkgs.${name} else null;

  # Include bin, lib, and dev outputs so headers, .pc files, and helper binaries land in /usr
  withAllOutputs = list:
    lib.concatMap (p: lib.unique [ p (lib.getBin p) (lib.getLib p) (lib.getDev p) ])
      (lib.filter (p: p != null) list);

  mesaPython = pkgs.python3.withPackages (ps: with ps; [
    mako
    pyyaml
    packaging
    setuptools
    numpy
  ]);

  # Isolated MinGW-w64 C compiler for PengVIn's FSR Multi-Frame Generation shim
  mingw-gcc = pkgs.writeShellScriptBin "x86_64-w64-mingw32-gcc" ''
    export NIX_HARDENING_ENABLE=""
    exec ${pkgs.pkgsCross.mingwW64.stdenv.cc}/bin/x86_64-w64-mingw32-gcc "$@"
  '';

  pengvin-env = pkgs.buildFHSEnv {
    name = "pengvin-env";

    targetPkgs = pkgs:
      [ mesaPython mako-renderer mingw-gcc ]
      ++ (with pkgs; [
        rustup
        gcc
        clang
        lld
        binutils
        gnumake
        cmake
        ninja
        meson
        pkg-config
        flex
        bison
        git
        radicle-node
        openssh
        wget
        unzip
        gnutar
        xz
        jq
        which
        file
        patchelf
        patch
        diffutils
        gawk
        gnused
        gnugrep
        findutils
        xdg-utils
        stdenv.cc.cc.lib
      ])
      ++ withAllOutputs [
        # Shaders, SPIR-V & LLVM
        pkgs.glslang
        pkgs.spirv-tools
        pkgs.spirv-headers
        pkgs.llvm

        # DRM, Vulkan, Wayland & core system dev libs
        pkgs.libdrm
        pkgs.vulkan-loader
        pkgs.vulkan-headers
        pkgs.vulkan-tools
        pkgs.wayland
        pkgs.wayland-protocols
        pkgs.wayland-scanner
        pkgs.libGL
        pkgs.libglvnd
        pkgs.expat
        pkgs.elfutils
        pkgs.openssl
        pkgs.curl
        pkgs.zlib
        pkgs.zstd
        pkgs.libunwind
        (optionalPkg "libdisplay-info")

        # X11 / XCB stack & transitive pkg-config protocols
        (xPkg "xorgproto" "xorgproto")
        (xPkg "xcb-proto" "xcbproto")
        (xPkg "libxcb" "libxcb")
        (xPkg "libx11" "libX11")
        (xPkg "libxext" "libXext")
        (xPkg "libxfixes" "libXfixes")
        (xPkg "libxrandr" "libXrandr")
        (xPkg "libxrender" "libXrender")
        (xPkg "libxshmfence" "libxshmfence")
        (xPkg "libxdamage" "libXdamage")
        (xPkg "libxxf86vm" "libXxf86vm")
        (xPkg "libxau" "libXau")
        (xPkg "libxdmcp" "libXdmcp")
        (xPkg "libxcursor" "libXcursor")
        (xPkg "libxi" "libXi")

        # GUI, audio & desktop runtime deps
        pkgs.libxkbcommon
        pkgs.fontconfig
        pkgs.freetype
        pkgs.gtk3
        pkgs.glib
        pkgs.dbus
        pkgs.alsa-lib
        pkgs.pipewire
        pkgs.udev
      ];

    multiPkgs = pkgs: lib.filter (p: p != null) [
      pkgs.vulkan-loader
      pkgs.libGL
      pkgs.stdenv.cc.cc.lib
      pkgs.zlib
      pkgs.zstd
      pkgs.openssl
      pkgs.libdrm
      pkgs.expat
      pkgs.elfutils
      pkgs.wayland
      (xPkg "libx11" "libX11")
      (xPkg "libxcb" "libxcb")
      (xPkg "libxshmfence" "libxshmfence")
      (xPkg "libxrandr" "libXrandr")
      pkgs.alsa-lib
      pkgs.pipewire
    ];

    profile = ''
      export RUSTUP_HOME="$HOME/.rustup"
      export CARGO_HOME="$HOME/.cargo"
      export PATH="$CARGO_HOME/bin:$PATH"
      export PKG_CONFIG_PATH="/usr/lib/pkgconfig:/usr/lib64/pkgconfig:/usr/share/pkgconfig"
    '';

    runScript = "bash";
  };

  pengvin-wrapper = pkgs.writeShellScriptBin "pengvin" ''
    exec ${pengvin-env}/bin/pengvin-env -c \
      'exec "''${XDG_DATA_HOME:-$HOME/.local/share}/PengVIn/current/pengvin" "$@"' \
      pengvin "$@"
  '';

  # Launches `pengvin run` inside pengvin-env wrapped with MAKO Renderer (leaves PengVIn config untouched)
  pengvin-mako = pkgs.writeShellScriptBin "pengvin-mako" ''
    exec ${pengvin-env}/bin/pengvin-env -c '
      set -euo pipefail
      PENGVIN_BIN="''${XDG_DATA_HOME:-$HOME/.local/share}/PengVIn/current/pengvin"
      if [ "$#" -eq 0 ]; then
        exec mako-launch "$PENGVIN_BIN" run
      elif [ "$1" = "run" ]; then
        exec mako-launch "$PENGVIN_BIN" "$@"
      else
        exec mako-launch "$PENGVIN_BIN" run "$@"
      fi
    ' pengvin-mako "$@"
  '';
in
{
  nixpkgs.config.permittedInsecurePackages = [
    "radicle-node-1.10.3"
  ];

  environment.systemPackages = [
    pengvin-env
    pengvin-wrapper
    pengvin-mako
    pkgs.radicle-node
  ];
}
