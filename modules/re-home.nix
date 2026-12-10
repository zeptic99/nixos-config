{ config, lib, pkgs, ... }:

let
  nodePkg = pkgs.nodejs_24 or pkgs.nodejs_22 or pkgs.nodejs;
  jdkHome = pkgs.jdk21.home or pkgs.jdk21;
  optionalPkg = name: lib.optional (pkgs ? ${name}) pkgs.${name};
  ghidraLink = "${config.home.homeDirectory}/.local/share/ghidra-current";
  jdkLink = "${config.home.homeDirectory}/.local/share/jdk21-current";
  npmGlobal = "${config.home.homeDirectory}/.local/npm-global";
in
{
  home.packages = (with pkgs; [
    ghidra
    jdk21
    nodePkg
    procps
    innoextract
    binutils
    unixtools.xxd
    file
  ]) ++ optionalPkg "detect-it-easy";

  # Stable symlinks so MCP client configs never break when nix flake update bumps /nix/store paths
  home.file.".local/share/ghidra-current".source = "${pkgs.ghidra}/lib/ghidra";
  home.file.".local/share/jdk21-current".source = "${jdkHome}";

  home.sessionVariables = {
    GHIDRA_INSTALL_DIR = ghidraLink;
    JAVA_HOME = jdkLink;
    NPM_CONFIG_PREFIX = npmGlobal;
    REA_MCP_INPUT_SCHEMA_PROFILE = "compact";
    REA_GHIDRA_STARTUP_TIMEOUT_MS = "300000";
  };

  home.sessionPath = [
    "${npmGlobal}/bin"
  ];
}
