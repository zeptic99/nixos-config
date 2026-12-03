{ config, lib, pkgs, ... }:

{
  programs.neovim = {
    enable = true;
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;

    # Put all LSPs, formatters, compilers, and search tools directly on Neovim's PATH
    extraPackages = with pkgs; [
      # Treesitter, Telescope, and NvChad runtime tools
      gcc
      gnumake
      tree-sitter
      ripgrep
      fd
      unzip
      nodejs
      python3

      # Language servers & formatters used in lspconfig.lua / conform.lua
      lua-language-server
      stylua
      vscode-langservers-extracted
      clang-tools
      bash-language-server
      python3Packages.python-lsp-server
      rust-analyzer
      rustc
      cargo
      clippy
      nil

      # Java (nvim-jdtls)
      jdk21
      jdt-language-server
      lombok
    ];
  };

  # Also expose ripgrep & fd in regular shells
  home.packages = with pkgs; [
    ripgrep
    fd
  ];

  # Symlink NvChad dotfiles recursively
  xdg.configFile."nvim" = {
    source = ../dotfiles/nvim;
    recursive = true;
  };

  # Pass exact Nix store paths to ftplugin/java.lua (works even when launched directly via Hyprland)
  xdg.configFile."nvim/lua/nix_paths.lua".text = ''
    return {
      jdk = "${pkgs.jdk21}",
      lombok = "${pkgs.lombok}/share/java/lombok.jar",
    }
  '';
}
