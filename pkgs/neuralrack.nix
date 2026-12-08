{ lib
, stdenv
, fetchurl
, autoPatchelfHook
, cairo
, libx11
, libxext
, libxrender
, libsndfile
, freetype
, fontconfig
, zlib
}:

stdenv.mkDerivation {
  pname = "neuralrack";
  version = "0.4.1";

  srcs = [
    (fetchurl { url = "https://github.com/brummer10/NeuralRack/releases/download/v0.4.1/NeuralRack-v0.4.1-clap-linux-x86_64.tar.xz"; hash = "sha256-amlr/Yin41kry79HycFzsmgJHzhHsBpTDjSUEB/xZic="; })
    (fetchurl { url = "https://github.com/brummer10/NeuralRack/releases/download/v0.4.1/NeuralRack-v3-lv2-v0.4.1-linux-x86_64.tar.xz"; hash = "sha256-PbLvKeaXwMLmD5MYFw5iqPPbMK68ezso4Ga1T9zhqhU="; })
    (fetchurl { url = "https://github.com/brummer10/NeuralRack/releases/download/v0.4.1/NeuralRack-v0.4.1-vst3-linux-x86_64.tar.xz"; hash = "sha256-mgwgxWELpULsGJX7nvr8TUvN5lswMk9SLs/OijViB8w="; })
  ];

  nativeBuildInputs = [ autoPatchelfHook ];

  buildInputs = [
    stdenv.cc.cc.lib
    cairo
    libx11
    libxext
    libxrender
    libsndfile
    freetype
    fontconfig
    zlib
  ];

  unpackPhase = ''
    runHook preUnpack
    mkdir -p src
    for s in $srcs; do
      tar -xf "$s" -C src
    done
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/lib/clap" "$out/lib/lv2" "$out/lib/vst3"
    find src -maxdepth 4 -iname '*.clap' -exec cp -r {} "$out/lib/clap/" \;
    find src -maxdepth 4 -type d -iname '*.lv2' -exec cp -r {} "$out/lib/lv2/" \;
    find src -maxdepth 4 -type d -iname '*.vst3' -exec cp -r {} "$out/lib/vst3/" \;
    runHook postInstall
  '';

  meta = with lib; {
    description = "NeuralRack (x86-64-v3 CLAP/LV2/VST3) NAM A1/A2 and Stereo IR loader";
    homepage = "https://github.com/brummer10/NeuralRack";
    license = licenses.bsd3;
    platforms = [ "x86_64-linux" ];
  };
}
