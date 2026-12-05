{ config, lib, pkgs, ... }:

let
  bzminer = pkgs.callPackage ../pkgs/bzminer.nix { };
  hasP10k = builtins.pathExists ../dotfiles/zsh/p10k.zsh;
in
{
  # Ensure writable working directory exists for bzminer logs/config
  home.file."miners/bzminer/.keep".text = "";

  # Link Powerlevel10k config if copied into dotfiles/zsh/p10k.zsh
  home.file.".p10k.zsh" = lib.mkIf hasP10k {
    source = ../dotfiles/zsh/p10k.zsh;
  };

  # Pearl GPU Miner user service (intentionally no Install.WantedBy so Hyprland starts it only in mining mode)
  systemd.user.services.pearl-miner = {
    Unit = {
      Description = "Pearl GPU Miner (BzMiner - RX 9070 XT)";
      After = [ "network-online.target" ];
    };
    Service = {
      Type = "simple";
      WorkingDirectory = "%h/miners/bzminer";
      EnvironmentFile = "%h/.config/pearl-miner/env";
      Environment = [
        "ROCR_VISIBLE_DEVICES=0"
        "GPU_DEVICE_ORDINAL=0"
      ];
      ExecStart = "${bzminer}/bin/bzminer -a pearl -p stratum+ssl://prl-sg.kryptex.network:8048 -w $KRYPTEX_WALLET --worker worker --cpu 0";
      Restart = "on-failure";
      RestartSec = 10;
      Nice = 10;
      TimeoutStopSec = "5s";
      KillMode = "control-group";
    };
  };

  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.zoxide = {
    enable = true;
    enableZshIntegration = true;
    options = [ "--cmd cd" ];
  };

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    plugins = [
      {
        name = "powerlevel10k";
        src = pkgs.zsh-powerlevel10k;
        file = "share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
      }
      {
        name = "fzf-tab";
        src = pkgs.zsh-fzf-tab;
        file = "share/fzf-tab/fzf-tab.plugin.zsh";
      }
    ];

    history = {
      size = 5000;
      save = 5000;
      share = true;
      ignoreSpace = true;
      ignoreAllDups = true;
      ignoreDups = true;
    };

    shellAliases = {
      ls = "ls -a --color";
      vi = "nvim";
      c = "clear";
      ff = "fastfetch";
      fuck = "echo Its okay child";
    };

    sessionVariables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
    };

    initContent = lib.mkMerge [
      (lib.mkBefore ''
        # Powerlevel10k instant prompt
        if [[ -r "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh" ]]; then
          source "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh"
        fi
      '')
      ''
        # Vi mode
        bindkey -v
        export KEYTIMEOUT=1

        # Include hidden files in completion
        _comp_options+=(globdots)

        # Change cursor shape for different vi modes
        function zle-keymap-select {
          if [[ ''${KEYMAP} == vicmd ]] || [[ $1 = 'block' ]]; then
            echo -ne '\e[1 q'
          elif [[ ''${KEYMAP} == main ]] || [[ ''${KEYMAP} == viins ]] || [[ -z "$KEYMAP" ]] || [[ $1 = 'beam' ]]; then
            echo -ne '\e[5 q'
          fi
        }
        zle -N zle-keymap-select
        zle-line-init() {
          zle -K viins
          echo -ne "\e[5 q"
        }
        zle -N zle-line-init
        echo -ne '\e[5 q'
        preexec() { echo -ne '\e[5 q'; }

        # Edit line in vim with Ctrl-V
        autoload -Uz edit-command-line
        zle -N edit-command-line
        bindkey '\C-v' edit-command-line

        # History keybinds & extra options
        bindkey '^n' history-search-backward
        bindkey '^e' history-search-forward
        setopt appendhistory hist_save_no_dups hist_find_no_dups

        # Completion styling
        zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
        zstyle ':completion:*' list-colors "''${(s.:.)LS_COLORS}"
        zstyle ':completion:*' menu no
        zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls --color $realpath'
        zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'ls --color $realpath'

        # Yazi wrapper
        function yy() {
          local tmp
          tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
          yazi "$@" --cwd-file="$tmp"
          if cwd="$(cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
            builtin cd -- "$cwd"
          fi
          rm -f -- "$tmp"
        }

        # Repeat last command if nothing typed
        last_if_empty() {
          [ -z "$BUFFER" ] && zle up-history
          zle accept-line
        }
        zle -N last_if_empty
        bindkey -M viins '^M' last_if_empty

        # Dual-GPU & persistent tmux environment hooks
        [ -f "$HOME/.config/hypr/gpu-mode.env" ] && source "$HOME/.config/hypr/gpu-mode.env"

        hyprctl() {
          local live_sig
          live_sig="$(systemctl --user show-environment | sed -n 's/^HYPRLAND_INSTANCE_SIGNATURE=//p')"
          if [ -n "$live_sig" ]; then
            HYPRLAND_INSTANCE_SIGNATURE="$live_sig" command hyprctl "$@"
          else
            command hyprctl "$@"
          fi
        }

        sync-env() {
          unset AQ_DRM_DEVICES MESA_VK_DEVICE_SELECT MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE DRI_PRIME
          [ -f "$HOME/.config/hypr/gpu-mode.env" ] && source "$HOME/.config/hypr/gpu-mode.env"
          eval "$(systemctl --user show-environment | grep -E '^(HYPRLAND_INSTANCE_SIGNATURE|WAYLAND_DISPLAY)=' || true)"
          export HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY
        }

        export PATH="$HOME/.local/bin:$PATH"

        # Load Powerlevel10k config
        [[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

        # Auto-start tmux if not already inside a session (only inside graphical/PTY terminals, skip bare TTY1 login)
        if [[ $- == *i* ]] && [ -z "$TMUX" ] && [ -n "$DISPLAY$WAYLAND_DISPLAY" ]; then
          if ! tmux has-session -t main 2>/dev/null; then
            exec tmux new-session -s main
          else
            n=1
            while tmux has-session -t "term$n" 2>/dev/null; do
              n=$((n+1))
            done
            exec tmux new-session -s "term$n"
          fi
        fi
      ''
    ];
  };
}
