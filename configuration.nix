# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, lib, pkgs, ... }:

{
  imports = [
    ./lazyflakes.nix
    ./hardware-configuration.nix
    ./modules/arch-mount.nix
    ./modules/truenas-mounts.nix
    ./modules/rocm.nix
    ./modules/mining-lact.nix
    ./modules/dual-gpu.nix
    ./modules/fonts.nix
    ./modules/cachyos-gaming.nix
    ./modules/fancontrol.nix
    ./modules/kdeconnect.nix
    ./modules/steam.nix
    ./modules/vr.nix
    ./modules/guitar.nix
    ./modules/openrgb.nix
    ./modules/audio-routing.nix
    ./modules/carla.nix
    ./modules/pengvin.nix
    ./modules/mako.nix
    ./modules/space-penguin.nix
    ./modules/nix-update.nix
    ./modules/guitar-tabs.nix
  ];

  # Bootloader setup
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.efi.efiSysMountPoint = "/boot";
  boot.loader.timeout = 0;

  # Networking
  networking.hostName = "ZeteonMK3";
  networking.networkmanager.enable = true;
  networking.firewall = {
    allowedTCPPorts = [ 22000 ];
    allowedUDPPorts = [ 22000 21027 ];
  };

  # Time and Locale
  time.timeZone = "Asia/Dhaka";
  i18n.defaultLocale = "en_US.UTF-8";

  # Allow proprietary software (needed for DaVinci Resolve, bzminer, firmware, etc.)
  nixpkgs.config.allowUnfree = true;

  # Hyprland Window Manager
  programs.dconf.enable = true;

  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
  };

  # Pro-Audio PipeWire Setup (PulseAudio replacement + JACK via pw-jack)
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # Define your user account
  users.users.zeptic = {
    isNormalUser = true;
    description = "zeptic";
    extraGroups = [ "networkmanager" "wheel" "video" "audio" "render" ];
  };

  # Core System Packages
  environment.systemPackages = with pkgs; [
    _7zz-rar
    unrar
    unzip
    zip
    ouch
    zstd
    xz
    mpv
    git
    wget
    python3
    foot

    grim
    slurp
    hyprpicker
    imagemagick
    tesseract
    psmisc
    # davinci-resolve-studio
    # (Left commented out for the initial install! You need to boot into NixOS
    # and pre-fetch the Blackmagic zip file before uncommenting this.)
  ];

  # Export SSH_AUTH_SOCK cleanly across SDDM, Hyprland, and tmux
  programs.ssh.startAgent = true;

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # Do NOT change this value
  system.stateVersion = "26.11";
}
