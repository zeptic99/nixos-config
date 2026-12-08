{ config, lib, pkgs, ... }:

let
  # Unified sesh + fzf + zoxide + fd fuzzy sessionizer popup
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
      # TERMINAL, TRUECOLOR, EXTKEYS & IMAGE PASSTHROUGH (foot + Yazi + Neovim)
      # =========================================================================
      # Separate entries (no leading comma) so tmux matches foot's xterm-256color
      set -as terminal-features 'xterm-256color:RGB:extkeys'
      set -as terminal-features 'foot*:RGB:extkeys'
      set -s extended-keys on
      set -s extended-keys-format csi-u
      set -g allow-passthrough on
      set -g set-clipboard on
      set -g renumber-windows on
      set -g detach-on-destroy off
      set -g display-time 2000
      set -g status-interval 5

      # Propagate Hyprland, Wayland, SSH agent & Dual-GPU vars across mode switches
      set -ga update-environment " AQ_DRM_DEVICES MESA_VK_DEVICE_SELECT MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE DRI_PRIME HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY"

      # =========================================================================
      # PREFIXLESS KEYBINDINGS (Thumb Ctrl / Ctrl+Shift via modifyOtherKeys=2)
      # =========================================================================
      set -g prefix None
      unbind C-b
      unbind C-a

      # Show all terminals (sessions/windows/panes) with live previews & fuzzy sesh popup
      # Bind both uppercase (foot modifyOtherKeys=2) and lowercase (CSI-u) forms
      bind -n C-S-W choose-tree -Zw
      bind -n C-S-w choose-tree -Zw
      bind -n C-S-F display-popup -E -w 75% -h 70% -T " sesh " "tmux-sessionizer"
      bind -n C-S-f display-popup -E -w 75% -h 70% -T " sesh " "tmux-sessionizer"
      bind -n C-Tab if-shell -F '#{client_last_session}' 'switch-client -l' 'switch-client -n'
      bind -n C-S-M switch-client -t main
      bind -n C-S-m switch-client -t main

      # Reload config & raw tmux command prompt
      bind -n C-S-R source-file ~/.config/tmux/tmux.conf \; display-message "tmux reloaded"
      bind -n C-S-r source-file ~/.config/tmux/tmux.conf \; display-message "tmux reloaded"
      bind -n C-S-: command-prompt
      bind -n C-:   command-prompt

      # Splits & Windows (inherit current directory; keeps Ctrl+Shift+C/V free for foot)
      bind -n C-S-D split-window -h -c "#{pane_current_path}"
      bind -n C-S-d split-window -h -c "#{pane_current_path}"
      bind -n C-S-S split-window -v -c "#{pane_current_path}"
      bind -n C-S-s split-window -v -c "#{pane_current_path}"
      bind -n C-S-T new-window -c "#{pane_current_path}"
      bind -n C-S-t new-window -c "#{pane_current_path}"
      bind -n C-S-X kill-pane
      bind -n C-S-x kill-pane
      bind -n C-S-Z resize-pane -Z
      bind -n C-S-z resize-pane -Z

      # Window traversal & direct 1..9 jump (keeps Alt+1..9 free for NvChad buffers)
      bind -n C-S-H previous-window
      bind -n C-S-h previous-window
      bind -n C-S-L next-window
      bind -n C-S-l next-window
      bind -n C-1 select-window -t 1
      bind -n C-2 select-window -t 2
      bind -n C-3 select-window -t 3
      bind -n C-4 select-window -t 4
      bind -n C-5 select-window -t 5
      bind -n C-6 select-window -t 6
      bind -n C-7 select-window -t 7
      bind -n C-8 select-window -t 8
      bind -n C-9 select-window -t 9

      # Pane resizing (keeps Ctrl+Up free for yazi.nvim)
      bind -n C-S-Left  resize-pane -L 4
      bind -n C-S-Down  resize-pane -D 4
      bind -n C-S-Up    resize-pane -U 4
      bind -n C-S-Right resize-pane -R 4

      # Floating TUI Popups
      bind -n C-S-G display-popup -E -w 88% -h 88% -d "#{pane_current_path}" -T " lazygit " "lazygit"
      bind -n C-S-g display-popup -E -w 88% -h 88% -d "#{pane_current_path}" -T " lazygit " "lazygit"
      bind -n C-S-Y display-popup -E -w 88% -h 88% -d "#{pane_current_path}" -T " yazi " "yazi"
      bind -n C-S-y display-popup -E -w 88% -h 88% -d "#{pane_current_path}" -T " yazi " "yazi"
      bind -n C-S-P display-popup -E -w 80% -h 75% -d "#{pane_current_path}" -T " scratch " "zsh"
      bind -n C-S-p display-popup -E -w 80% -h 75% -d "#{pane_current_path}" -T " scratch " "zsh"

      # Vi Copy Mode -> Wayland Clipboard (keeps Ctrl+Space free for NvChad completion)
      bind -n C-S-Space copy-mode
      bind -T copy-mode-vi v send-keys -X begin-selection
      bind -T copy-mode-vi C-v send-keys -X rectangle-toggle
      bind -T copy-mode-vi y send-keys -X copy-pipe-and-cancel "wl-copy"
      bind -T copy-mode-vi MouseDragEnd1Pane send-keys -X copy-pipe-and-cancel "wl-copy"

      # =========================================================================
      # EVERBLUSH TRANSPARENT STATUS BAR
      # =========================================================================
      set -g status-position top
      set -g status-justify left
      set -g status-style "bg=default,fg=#dadada"
      set -g status-left-length 40
      set -g status-right-length 60

      # Session pill turns red in copy-mode
      set -g status-left "#{?pane_in_mode,#[bg=#e57474#,fg=#141b1e#,bold] 󰆏 COPY ,#[bg=#67b0e8#,fg=#141b1e#,bold]  #S }#[bg=default] "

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
