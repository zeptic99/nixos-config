{ config, lib, pkgs, ... }:

{
  programs.git = {
    enable = true;
    includes = [
      { path = "~/.config/git/local.inc"; }
    ];

    settings = {
      user = {
        name = "zeptic99";
      };
      init.defaultBranch = "main";
      pull.rebase = true;
      push.autoSetupRemote = true;
      core.editor = "nvim";
      safe.directory = [
        "/etc/nixos"
        "/home/zeptic/nixos-config"
      ];
    };
  };

  # GitHub CLI (settings are declarative; OAuth tokens stay mutable in ~/.config/gh/hosts.yml)
  programs.gh = {
    enable = true;
    gitCredentialHelper.enable = true;
    settings = {
      git_protocol = "ssh";
      editor = "nvim";
      prompt = "enabled";
    };
  };

  # Declarative SSH client config (private keys stay mutable in ~/.ssh with 0600 perms)
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;

    settings = {
      "github.com" = {
        HostName = "github.com";
        User = "git";
        IdentityFile = "~/.ssh/id_ed25519";
        IdentitiesOnly = true;
      };
      "*" = {
        AddKeysToAgent = "yes";
        ServerAliveInterval = 60;
        ServerAliveCountMax = 3;
      };
    };
  };
}
