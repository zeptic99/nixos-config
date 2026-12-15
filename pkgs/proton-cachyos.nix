{ lib
, stdenvNoCC
, fetchurl
}:

stdenvNoCC.mkDerivation {
  pname = "proton-cachyos";
  version = "11.0-20261203-slr";

  src = fetchurl {
    url = "https://github.com/CachyOS/proton-cachyos/releases/download/cachyos-11.0-20261203-slr/proton-cachyos-11.0-20261203-slr-x86_64_v3.tar.xz";
    hash = "sha256-81GiyylbgexgKtoL9WND2oI8Sb2FYsloA2L3BY7okuI=";
  };

  outputs = [ "out" "steamcompattool" ];

  dontConfigure = true;
  dontBuild = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out" "$steamcompattool"
    VDF_PATH="$(find . -maxdepth 3 -type f -name compatibilitytool.vdf | head -n1)"
    TOOL_DIR="$(dirname "$VDF_PATH")"
    cp -a "$TOOL_DIR/." "$steamcompattool/"
    runHook postInstall
  '';

  meta = with lib; {
    description = "Proton-CachyOS Steam Play compatibility tool (SLR x86_64_v3)";
    homepage = "https://github.com/CachyOS/proton-cachyos";
    license = licenses.bsd3;
    platforms = [ "x86_64-linux" ];
  };
}
