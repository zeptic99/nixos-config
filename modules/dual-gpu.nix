{ config, lib, pkgs, ... }:

let
  mkScript = name: extraPath: file:
    pkgs.writeShellScriptBin name ''
      export PATH="${lib.makeBinPath extraPath}:$PATH"
      ${lib.removePrefix "#!/usr/bin/env bash\n" (builtins.readFile file)}
    '';

  hypr-launch = mkScript "hypr-launch" (with pkgs; [
    coreutils
    dbus
    systemd
    tmux
    hyprland
  ]) ../scripts/hypr-launch.sh;

  mine-mode = mkScript "mine-mode" (with pkgs; [
    coreutils
    gnused
    libnotify
    procps
    systemd
    hyprland
  ]) ../scripts/mine-mode.sh;

  game-mode = mkScript "game-mode" (with pkgs; [
    coreutils
    gnused
    libnotify
    systemd
    hyprland
  ]) ../scripts/game-mode.sh;

  # Wayland session entry for SDDM / display managers
  hypr-dual-gpu-session = (pkgs.writeTextDir "share/wayland-sessions/hyprland-dual-gpu.desktop" ''
    [Desktop Entry]
    Name=Hyprland (Dual-GPU)
    Comment=Hyprland with iGPU/dGPU switching loop
    Exec=${hypr-launch}/bin/hypr-launch
    Type=Application
    DesktopNames=Hyprland
  '').overrideAttrs (_: {
    passthru.providedSessions = [ "hyprland-dual-gpu" ];
  });
in
{
  # Stable DRM symlinks: /dev/dri/igpu (7800X3D) and /dev/dri/dgpu (RX 9070 XT)
  services.udev.extraRules = ''
    SUBSYSTEM=="drm", KERNEL=="card[0-9]*", KERNELS=="0000:13:00.0", SYMLINK+="dri/igpu"
    SUBSYSTEM=="drm", KERNEL=="card[0-9]*", KERNELS=="0000:03:00.0", SYMLINK+="dri/dgpu"
  '';

  # Register custom Hyprland session for SDDM/display managers
  services.displayManager = {
    sddm = {
      enable = true;
      wayland.enable = true;
      autoLogin.relogin = false;
    };
    autoLogin = {
      enable = true;
      user = "zeptic";
    };
    defaultSession = "hyprland-dual-gpu";
    sessionPackages = [ hypr-dual-gpu-session ];
  };

  # Enable Zsh system-wide and set as zeptic's login shell
  programs.zsh.enable = true;
  users.users.zeptic.shell = pkgs.zsh;

  environment.systemPackages = with pkgs; [
    hypr-launch
    mine-mode
    game-mode
    tmux
    libnotify
    wl-clipboard
    fzf
    zoxide
    yazi
  ];
}
