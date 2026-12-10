{ config, lib, pkgs, ... }:

{
  programs.btop = {
    enable = true;
    package = pkgs.btop-rocm;
    settings = {
      vim_keys = true;
      show_gpu_info = "Auto";
    };
  };

  home.packages = with pkgs; [
    mission-center
  ];
}
