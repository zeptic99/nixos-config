{ config, lib, pkgs, ... }:

let
  # 2026 Meta: Unified sesh + fzf + zoxide + fd fuzzy sessionizer popup
  tmux-sessionizer = pkgs.writeShellApplication {
    name = "tmux-sessionizer";
    runtimeInputs = with pkgs; [ sesh fzf zoxide fd tmux coreutils ];
    text = ''
      selection="$(
        sesh list --icons | fzf \
          --no-sort --ansi \
          --border-label ' sesh ' --prompt '⚡  ' \
          --header '  ^a all ^t tmux ^g configs ^x zoxide ^d kill ^f find' \
          --bind 'tab:down,btab:up' \
          --bind 'ctrl-a:change-prompt(⚡  )+reload(sesh list --icons)' \
          --bind 'ctrl-t:change-prompt(🪟  )+reload(sesh list -t --icons)' \
          --bind 'ctrl-g:change-prompt(⚙️  )+reload(sesh list -c --icons)' \
          --bind 'ctrl-x:change-prompt(📁  )+reload(sesh list -z --icons)' \
          --bind 'ctrl-f:change-prompt(🔎  )+reload(fd -H -d 2 -t d -E .Trash . ~)' \
          --bind 'ctrl-d:execute(tmux kill-session -t {2..})+change-prompt(⚡  )+reload(sesh list --icons)'
      )" || exit 0

      [ -n "$selection" ] && exec sesh connect "$selection"
    '';
  };

  # Lightweight dual-GPU status indicator for the status bar
  tmux-gpu-badge = pkgs.writeShellScriptBin "tmux-gpu-badge" ''
    if [ -f "$HOME/.cache/mining-mode-active" ]; then
      printf '#[fg=#e5c76b]󰍛 iGPU'
    else
      printf '#[fg=#8ccf7e]󰢮 9070XT'
    fi
  '';
in
{
  home.packages = with pkgs; [
    tmux-sessionizer
    tmux-gpu-badge
    sesh
    lazygit
    wl-clipboard
  ];

  # Declarative sesh project bookmarks
  xdg.configFile."sesh/sesh.toml".text = ''
    [[session]]
    name = "main"
    path = "~"

    [[session]]
    name = "nixos-config"
    path = "~/nixos-config"
    startup_command = "nvim"
  '';

  programs.tmux = {
    enable = true;
    shell = "${pkgs.zsh}/bin/zsh";
    terminal = "tmux-256color";
    prefix = "C-a";
    baseIndex = 1;
    escapeTime = 0;
    historyLimit = 50000;
    keyMode = "vi";
    mouse = true;
    focusEvents = true;
    sensibleOnTop = false;

    plugins = with pkgs.tmuxPlugins; [
      vim-tmux-navigator
      {
        plugin = resurrect;
        extraConfig = ''
          set -g @resurrect-strategy-nvim 'session'
          set -g @resurrect-capture-pane-contents 'on'
        '';
      }
      {
        plugin = continuum;
        extraConfig = ''
          set -g @continuum-restore 'on'
          set -g @continuum-save-interval '15'
        '';
      }
    ];

    extraConfig = ''
      # =========================================================================
      # TERMINAL, TRUECOLOR, CSI-U & IMAGE PASSTHROUGH (foot + Yazi + Neovim)
      # =========================================================================
      set -as terminal-features ",xterm-256color:RGB,foot:RGB,extkeys"
      set -g extended-keys on
      set -g extended-keys-format csi-u
      set -g allow-passthrough on
      set -g set-clipboard on
      set -g renumber-windows on
      set -g detach-on-destroy off
      set -g display-time 2000
      set -g status-interval 5

      # Propagate Hyprland, Wayland, SSH agent & Dual-GPU vars across mode switches
      set -ga update-environment " AQ_DRM_DEVICES MESA_VK_DEVICE_SELECT MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE DRI_PRIME HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY"

      # =========================================================================
      # KEYBINDINGS (Primeagen + Modal Popups)
      # =========================================================================
      unbind C-b
      bind C-a send-prefix

      # Reload config
      bind r source-file ~/.config/tmux/tmux.conf \; display-message "tmux reloaded"

      # Splits & Windows (inherit current directory)
      unbind '"'
      unbind %
      bind v split-window -h -c "#{pane_current_path}"
      bind s split-window -v -c "#{pane_current_path}"
      bind c new-window -c "#{pane_current_path}"
      bind x kill-pane
      bind z resize-pane -Z

      # Home-row window traversal & pane resizing
      bind -r H previous-window
      bind -r L next-window
      bind -r Left  resize-pane -L 4
      bind -r Down  resize-pane -D 4
      bind -r Up    resize-pane -U 4
      bind -r Right resize-pane -R 4

      # Sessionizer, Harpoon-style Anchor & Last-Session Flip
      bind f display-popup -E -w 75% -h 70% -T " sesh " "tmux-sessionizer"
      bind Tab switch-client -l
      bind 0 switch-client -t main

      # Floating TUI Popups (85% modal overlays)
      bind g display-popup -E -w 88% -h 88% -d "#{pane_current_path}" -T " lazygit " "lazygit"
      bind y display-popup -E -w 88% -h 88% -d "#{pane_current_path}" -T " yazi " "yazi"
      bind p display-popup -E -w 80% -h 75% -d "#{pane_current_path}" -T " scratch " "zsh"

      # Vi Copy Mode -> Wayland Clipboard (wl-copy)
      bind Space copy-mode
      bind -T copy-mode-vi v send-keys -X begin-selection
      bind -T copy-mode-vi C-v send-keys -X rectangle-toggle
      bind -T copy-mode-vi y send-keys -X copy-pipe-and-cancel "wl-copy"
      bind -T copy-mode-vi MouseDragEnd1Pane send-keys -X copy-pipe-and-cancel "wl-copy"

      # =========================================================================
      # LUKE MANDEL / EVERBLUSH TRANSPARENT STATUS BAR
      # =========================================================================
      set -g status-position top
      set -g status-justify left
      set -g status-style "bg=default,fg=#dadada"
      set -g status-left-length 40
      set -g status-right-length 60

      # Session pill turns yellow when Prefix (Ctrl+a) is active, red in copy-mode
      set -g status-left "#{?client_prefix,#[bg=#e5c76b#,fg=#141b1e#,bold]  #S ,#{?pane_in_mode,#[bg=#e57474#,fg=#141b1e#,bold] 󰆏 COPY ,#[bg=#67b0e8#,fg=#141b1e#,bold]  #S }}#[bg=default] "

      # Minimal window tabs
      set -g window-status-separator " "
      set -g window-status-format "#[fg=#6c747a] #I:#W#{?window_zoomed_flag, 󰊓,} "
      set -g window-status-current-format "#[bg=#232a2d,fg=#dadada,bold] #I:#W#{?window_zoomed_flag, 󰊓,} "

      # Right side: Dual-GPU mode badge + host
      set -g status-right "#(tmux-gpu-badge) #[fg=#4e565c]│ #[fg=#b3b9b8]#H "

      # Subtle borders matching Hyprland rgba(FFFFFF22)
      set -g pane-border-style "fg=#232a2d"
      set -g pane-active-border-style "fg=#67b0e8"
      set -g popup-border-style "fg=#67b0e8"
      set -g popup-border-lines rounded
      set -g message-style "bg=#232a2d,fg=#e5c76b,bold"
    '';
  };
}
