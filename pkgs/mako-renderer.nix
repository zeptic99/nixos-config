{ lib
, stdenv
, fetchurl
, autoPatchelfHook
, makeWrapper
, qt6
, zstd
, gnutar
, python3
, bash
, pkgs
, pkgsi686Linux
}:

let
  xPkg = set: new: old:
    if set ? ${new} then set.${new}
    else if set ? xorg && set.xorg ? ${old} then set.xorg.${old}
    else null;

  optionalPkg = set: name: if set ? ${name} then set.${name} else null;

  runtimeTools = with pkgs; [
    python3
    coreutils
    gnused
    gnugrep
    findutils
    util-linux
    procps
    vulkan-tools
    which
  ];
in
stdenv.mkDerivation rec {
  pname = "mako-renderer";
  version = "5.5.0";

  src = fetchurl {
    url = "https://github.com/eugeniosegala/MAKO/releases/download/render-v${version}/mako-renderer-bin-${version}-1-x86_64.pkg.tar.zst";
    hash = "sha256-DVRXLG3nqoj32c0Uomw8Pvkyet+79HQwgXv64nDE0Q0=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    qt6.wrapQtAppsHook
    zstd
    gnutar
    python3
  ];

  # Wrap ONLY mako-ui with Qt6 vars so QT_PLUGIN_PATH/QML paths never leak into games via mako-launch
  dontWrapQtApps = true;

  buildInputs = lib.filter (p: p != null) [
    bash
    python3

    # 64-bit runtime & Qt6 QML/Wayland dependencies
    pkgs.stdenv.cc.cc.lib
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtwayland
    qt6.qtsvg
    pkgs.libGL
    pkgs.libglvnd
    pkgs.vulkan-loader
    pkgs.libdrm
    pkgs.wayland
    pkgs.libxkbcommon
    pkgs.zlib
    pkgs.zstd
    pkgs.dbus
    pkgs.openssl
    pkgs.udev
    (optionalPkg pkgs "vkd3d")
    (xPkg pkgs "libx11" "libX11")
    (xPkg pkgs "libxcb" "libxcb")
    (xPkg pkgs "libxext" "libXext")
    (xPkg pkgs "libxrandr" "libXrandr")

    # 32-bit runtime dependencies for lib32/libmako-render*.so
    pkgsi686Linux.stdenv.cc.cc.lib
    pkgsi686Linux.vulkan-loader
    pkgsi686Linux.libGL
    pkgsi686Linux.libglvnd
    pkgsi686Linux.libdrm
    pkgsi686Linux.wayland
    pkgsi686Linux.zlib
    pkgsi686Linux.zstd
    (optionalPkg pkgsi686Linux "vkd3d")
    (xPkg pkgsi686Linux "libx11" "libX11")
    (xPkg pkgsi686Linux "libxcb" "libxcb")
    (xPkg pkgsi686Linux "libxext" "libXext")
    (xPkg pkgsi686Linux "libxrandr" "libXrandr")
  ];

  unpackPhase = ''
    runHook preUnpack
    mkdir -p source
    tar --zstd -xf "$src" -C source
    runHook postUnpack
  '';

  sourceRoot = "source";

  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    for dir in bin lib lib32 share; do
      if [ -d "usr/$dir" ]; then
        cp -a "usr/$dir" "$out/$dir"
      fi
    done

    # Rewrite relative /usr paths in Vulkan layer JSONs, shell/python scripts, and .desktop entries
    python3 - "$out" <<'PY'
import json, pathlib, sys

out = pathlib.Path(sys.argv[1])

# 1. Patch every Vulkan layer JSON to absolute /nix/store library paths
for json_path in list(out.glob("share/vulkan/**/*.json")) + list(out.glob("share/mako-render/vulkan/**/*.json")):
    data = json.loads(json_path.read_text(encoding="utf-8"))
    layers = data.get("layers") if isinstance(data.get("layers"), list) else ([data["layer"]] if isinstance(data.get("layer"), dict) else [])
    changed = False
    for layer in layers:
        lp = layer.get("library_path")
        if not isinstance(lp, str):
            continue
        if lp.startswith("/usr/"):
            candidate = out / lp.removeprefix("/usr/")
        elif "/" in lp:
            # Resolve relative to the original usr/ layout
            rel = json_path.relative_to(out)
            candidate = (out / rel.parent / lp).resolve()
            if not candidate.exists():
                name = pathlib.Path(lp).name
                sub = "lib32" if "lib32" in lp or layer.get("library_arch") == "32" else "lib"
                candidate = out / sub / name
        else:
            continue
        if candidate.exists():
            layer["library_path"] = str(candidate)
            changed = True
    if changed:
        json_path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")

# 2. Rewrite hardcoded /usr references inside text scripts and .desktop files
replacements = [
    ("/usr/share/mako-render", f"{out}/share/mako-render"),
    ("/usr/share/vulkan", f"{out}/share/vulkan"),
    ("/usr/lib/mako-fg", f"{out}/lib/mako-fg"),
    ("/usr/lib32/libmako-", f"{out}/lib32/libmako-"),
    ("/usr/lib/libmako-", f"{out}/lib/libmako-"),
    ("/usr/bin/mako-", f"{out}/bin/mako-"),
]

for folder in [out / "bin", out / "share" / "applications"]:
    if not folder.is_dir():
        continue
    for p in folder.iterdir():
        if not p.is_file() or p.is_symlink():
            continue
        raw = p.read_bytes()
        if b"\x00" in raw:
            continue
        text = raw.decode("utf-8")
        updated = text
        for old, new in replacements:
            updated = updated.replace(old, new)
        if updated != text:
            p.write_text(updated, encoding="utf-8")
PY

    runHook postInstall
  '';

  postFixup = ''
    if [ -x "$out/bin/mako-ui" ]; then
      wrapQtApp "$out/bin/mako-ui" \
        --prefix PATH : "$out/bin:${lib.makeBinPath runtimeTools}"
    fi

    for script in mako-launch mako-diagnostics mako-remote-play mako-vrr-lease; do
      if [ -f "$out/bin/$script" ] && head -c 2 "$out/bin/$script" | grep -q '^#!'; then
        wrapProgram "$out/bin/$script" \
          --prefix PATH : "$out/bin" \
          --suffix PATH : "${lib.makeBinPath runtimeTools}"
      fi
    done
  '';

  meta = with lib; {
    description = "MAKO Renderer: Vulkan frame generation, spatial scaling, and shader layer for Linux";
    homepage = "https://github.com/eugeniosegala/MAKO";
    license = licenses.unfreeRedistributable;
    platforms = [ "x86_64-linux" ];
  };
}
