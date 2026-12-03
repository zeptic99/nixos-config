{ lib
, stdenvNoCC
, fetchurl
, buildFHSEnv
}:

let
  version = "100.90";

  bzminer-unwrapped = stdenvNoCC.mkDerivation {
    pname = "bzminer-unwrapped";
    inherit version;

    src = fetchurl {
      url = "https://github.com/bzminer/bzminer/releases/download/v${version}/bzminer_v${version}_linux.tar.gz";
      hash = "sha256-qWHeOzZoHZ+x4Bs0NvsNBKOHldtGmN+hOTqozfOSPFk=";
    };

    dontConfigure = true;
    dontBuild = true;
    dontPatchELF = true;
    dontStrip = true;
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      BIN_PATH="$(find . -maxdepth 2 -type f -name bzminer | head -n1)"
      install -Dm755 "$BIN_PATH" "$out/bin/bzminer"
      runHook postInstall
    '';
  };
in
buildFHSEnv {
  name = "bzminer";
  dieWithParent = true;

  targetPkgs = pkgs: with pkgs; [
    glibc
    stdenv.cc.cc.lib
    ocl-icd
    rocmPackages.clr
    rocmPackages.clr.icd
    rocmPackages.rocm-runtime
    rocmPackages.rocm-smi
    libdrm
    numactl
    zlib
    curl
    openssl
    pciutils
    systemdLibs
  ];

  extraBwrapArgs = [
    "--ro-bind-try /run/opengl-driver/etc/OpenCL/vendors /etc/OpenCL/vendors"
  ];

  profile = ''
    export OCL_ICD_VENDORS="/run/opengl-driver/etc/OpenCL/vendors"
    export LD_LIBRARY_PATH="/run/opengl-driver/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
  '';

  runScript = "${bzminer-unwrapped}/bin/bzminer";

  meta = with lib; {
    description = "High performance AMD, NVIDIA, Intel, and CPU cryptocurrency miner";
    homepage = "https://github.com/bzminer/bzminer";
    license = licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "bzminer";
  };
}
