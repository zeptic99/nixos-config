---@module 'hl'
---@diagnostic disable: undefined-global, unused-local

-- =============================================================================
-- MONITORS & RENDERING
-- =============================================================================
local function file_exists(path)
    local f = io.open(path, "r")
    if f then
        f:close()
        return true
    end
    return false
end

hl.on("hyprland.start", function()
    hl.exec_cmd("hypridle")
    hl.exec_cmd("hyprsunset")
    if is_mining_mode() then
        hl.exec_cmd("systemctl --user stop wivrn")
        hl.exec_cmd("systemctl --user start pearl-miner")
    else
        hl.exec_cmd("sunshine")
        local vr_flag = os.getenv("HOME") .. "/.cache/vr-mode-pending"
        if file_exists(vr_flag) then
            os.remove(vr_flag)
            hl.exec_cmd("systemctl --user start wivrn && wivrn-dashboard")
            hl.exec_cmd("steam")
        end
    end
    hl.exec_cmd("hyprpaper")
    hl.exec_cmd("[workspace 2 silent] foot -e nvim")
    hl.exec_cmd("[workspace 3 silent] zen-beta")
    hl.exec_cmd("systemctl --user start plasma-polkit-agent")
    hl.exec_cmd("systemctl --user start kdeconnect")
    hl.exec_cmd('[workspace 1 silent] foot -e tmux new-session -A -s main zsh -c "fastfetch; exec zsh"')
end)

hl.exec_cmd("systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP MESA_VK_DEVICE_SELECT MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE DRI_PRIME")
hl.exec_cmd("tmux info >/dev/null 2>&1 && tmux set-environment -g HYPRLAND_INSTANCE_SIGNATURE \"$HYPRLAND_INSTANCE_SIGNATURE\" && tmux set-environment -g WAYLAND_DISPLAY \"$WAYLAND_DISPLAY\" || true")
