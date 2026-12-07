{ lib
, stdenv
, fetchurl
, autoPatchelfHook
, cairo
, xorg
, libsndfile
, freetype
, fontconfig
, zlib
}:

stdenv.mkDerivation {
  pname = "neuralrack-clap";
  version = "0.4.1";

  src = fetchurl {
    url = "https://github.com/brummer10/NeuralRack/releases/download/v0.4.1/NeuralRack-v0.4.1-clap-linux-x86_64.tar.xz";
    hash = "sha256-amlr/Yin41kry79HycFzsmgJHzhHsBpTDjSUEB/xZic=";
  };

  nativeBuildInputs = [ autoPatchelfHook ];

  buildInputs = [
    stdenv.cc.cc.lib
    cairo
    xorg.libX11
    xorg.libXext
    xorg.libXrender
    libsndfile
    freetype
    fontconfig
    zlib
  ];

  unpackPhase = ''
    runHook preUnpack
    mkdir -p src
    tar -xf "$src" -C src
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/lib/clap"
    find src -maxdepth 4 -iname '*.clap' -exec cp -r {} "$out/lib/clap/" \;
    runHook postInstall
  '';

  meta = with lib; {
    description = "NeuralRack (x86-64-v3 CLAP) NAM A1/A2 and Stereo IR loader";
    homepage = "https://github.com/brummer10/NeuralRack";
    license = licenses.bsd3;
    platforms = [ "x86_64-linux" ];
  };
}
