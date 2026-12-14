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

local function is_mining_mode()
    return file_exists(os.getenv("HOME") .. "/.cache/mining-mode-active")
end

local function load_monitor(path, fallback)
    local ok, cfg = pcall(dofile, path)
    if ok and type(cfg) == "table" and cfg.output then
        return cfg
    end
    return fallback
end

local home = os.getenv("HOME")
local dp1_monitor = load_monitor(home .. "/.config/hypr/monitors/dp1.lua", {
    output            = "DP-1",
    mode              = "3840x2160@240",
    position          = "auto",
    scale             = 1,
    bitdepth          = 10,
    vrr               = 1,
    cm                = "srgb",
    sdr_eotf          = "gamma24",
    sdr_min_luminance = 0,
    sdrbrightness     = 0.01,
    sdr_max_luminance = 400,
})
local hdmi_monitor = load_monitor(home .. "/.config/hypr/monitors/hdmi.lua", {
    output            = "HDMI-A-2",
    mode              = "3840x2160@60",
    position          = "auto",
    scale             = 1,
    bitdepth          = 10,
    vrr               = 0,
    cm                = "srgb",
    sdr_eotf          = "gamma24",
    sdr_min_luminance = 0,
    sdrbrightness     = 0.01,
    sdr_max_luminance = 400,
})

if is_mining_mode() then
    hl.monitor({ output = dp1_monitor.output, disabled = true })
    hl.monitor(hdmi_monitor)
else
    hl.monitor(dp1_monitor)
    hl.monitor({ output = hdmi_monitor.output, disabled = true })
end

hl.monitor({
    output            = "DP-4",
    mode              = "3840x2160@240",
    position          = "auto",
    scale             = 1,
    bitdepth          = 10,
    vrr               = 0,
    cm                = "hdr",
    sdr_eotf          = "gamma24",
    sdr_min_luminance = 0,
    sdrbrightness     = 0.01,
    sdr_max_luminance = 400,
})

hl.config({
    render = {
        cm_auto_hdr       = 1,
        cm_enabled        = true,
        direct_scanout     = 0,
        send_content_type  = true,
    },
    cursor = {
        no_hardware_cursors = 0,
        no_break_fs_vrr     = 0,
        hotspot_padding     = 0,
    },
    misc = {
        mouse_move_enables_dpms      = false,
        animate_manual_resizes       = false,
        animate_mouse_windowdragging = false,
        force_default_wallpaper      = 0,
        disable_hyprland_logo        = true,
    },
    xwayland = {
        force_zero_scaling = true,
    },
})

-- =============================================================================
-- ENVIRONMENT VARIABLES
-- =============================================================================
hl.env("GDK_SCALE", 1)
hl.env("XCURSOR_THEME", "Fuchsia-Pop")
hl.env("XCURSOR_SIZE", 48)
hl.env("HYPRCURSOR_THEME", "Fuchsia-Pop")
hl.env("HYPRCURSOR_SIZE", 48)

-- =============================================================================
-- WORKSPACES
-- =============================================================================
-- Primary Workspaces (bound to active display for current GPU mode)
local primary_monitor = is_mining_mode() and hdmi_monitor.output or dp1_monitor.output
for _, ws in ipairs({ 1, 2, 3, 4, 5, 13 }) do
    hl.workspace_rule({ workspace = ws, monitor = primary_monitor })
end

-- DP-2: Secondary Workspaces
for _, ws in ipairs({ 11, 12 }) do
    hl.workspace_rule({ workspace = ws, monitor = "DP-2" })
end

-- =============================================================================
-- SYSTEM & LOOK AND FEEL
-- =============================================================================
hl.config({
    general = {
        layout           = "dwindle",
        gaps_in          = 0,
        gaps_out         = 0,
        border_size      = 1,
        resize_on_border = false,
        allow_tearing    = false,
        col = {
            active_border   = "rgba(FFFFFF22)",
            inactive_border = "rgba(FFFFFF10)",
        },
    },
    decoration = {
        rounding         = 0,
        active_opacity   = 1.0,
        inactive_opacity = 0.94,
        blur = {
            enabled  = true,
            size     = 3,
            passes   = 1,
            vibrancy = 0.1696,
        },
    },
    animations = {
        enabled = false,
    },
    input = {
        follow_mouse   = 1,
        focus_on_close = 1,
        mouse_refocus  = true,
        natural_scroll = false,
        sensitivity    = -1,
        force_no_accel = false,
        touchpad = {
            natural_scroll = true,
        },
    },
})

-- Animation Curves & Springs
hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1} } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1} } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}    } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1} } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}  } })
hl.curve("easy",           { type = "spring", mass = 1, stiffness = 71.2633, dampening = 15.8273644 })

hl.animation({ leaf = "global",        enabled = true,  speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true,  speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true,  speed = 4.79, spring = "easy" })
hl.animation({ leaf = "windowsIn",     enabled = true,  speed = 4.1,  spring = "easy",         style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true,  speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true,  speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true,  speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true,  speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true,  speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true,  speed = 4,    bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true,  speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true,  speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true,  speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = false, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = false, speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = false, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true,  speed = 7,    bezier = "quick" })

-- =============================================================================
-- KEYBINDINGS
-- =============================================================================
local mainMod = "SUPER"

-- Window Controls
hl.bind(mainMod .. " + C",         hl.dsp.window.close())
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.window.kill())
hl.bind(mainMod .. " + V",         hl.dsp.window.float())
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.window.pin())
hl.bind(mainMod .. " + X",         hl.dsp.window.fullscreen({ "fullscreen", "toggle", "focused" }))

-- Window Focus Navigation (Vim-style)
hl.bind(mainMod .. " + H", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + J", hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + K", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + L", hl.dsp.focus({ direction = "right" }))

-- Window Resizing (Vim-style, repeating while held)
local resize_step = 60
hl.bind(mainMod .. " + SHIFT + H", hl.dsp.window.resize({ x = -resize_step, y = 0, relative = true }), { repeating = true })
hl.bind(mainMod .. " + SHIFT + J", hl.dsp.window.resize({ x = 0, y = resize_step, relative = true }), { repeating = true })
hl.bind(mainMod .. " + SHIFT + K", hl.dsp.window.resize({ x = 0, y = -resize_step, relative = true }), { repeating = true })
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.window.resize({ x = resize_step, y = 0, relative = true }), { repeating = true })

-- Applications & Menus
hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd("foot"))
hl.bind(mainMod .. " + A", hl.dsp.exec_cmd("rofi -show drun -theme blush"))
hl.bind(mainMod .. " + Y", hl.dsp.exec_cmd("pkill mangoapp || mangoapp"))

-- Tools & Scripts

-- GPU Mode Switcher (Mining on iGPU <-> Gaming on RX 9070 XT)
-- Uses CTRL+SHIFT so it doesn't collide with SUPER+SHIFT+G (move window to workspace 4)
hl.bind(mainMod .. " + CTRL + SHIFT + M", hl.dsp.exec_cmd("mine-mode"))
hl.bind(mainMod .. " + CTRL + SHIFT + G", hl.dsp.exec_cmd("game-mode"))

-- Low-Latency Guitar Amp Sim Rig Toggle (64/48k PipeWire-JACK + REAPER/RigRoom)
hl.bind(mainMod .. " + CTRL + SHIFT + A", hl.dsp.exec_cmd("guitar-rig"))
hl.bind(mainMod .. " + CTRL + SHIFT + V", hl.dsp.exec_cmd("vr"))

-- VR Playspace Redraw (restarts lovr-playspace immediately in edit mode)
hl.bind(mainMod .. " + CTRL + SHIFT + P", hl.dsp.exec_cmd("lovr-redraw"))

-- Original unfrozen keybinds

hl.bind(mainMod .. " + T",               hl.dsp.exec_cmd([[grim -g "$(slurp -d)" - | wl-copy -t image/png]]))
hl.bind(mainMod .. " + SHIFT + T",       hl.dsp.exec_cmd([[grim -g "$(slurp)" - | convert - -resize 300% - | tesseract - - | wl-copy]]))

-- Frozen screen keybinds using hyprpicker
hl.bind(mainMod .. " + CTRL + T",        hl.dsp.exec_cmd([[hyprpicker -r -z & sleep 0.1; grim -g "$(slurp -d)" - | wl-copy -t image/png; killall hyprpicker]]))
hl.bind(mainMod .. " + CTRL + SHIFT + T", hl.dsp.exec_cmd([[hyprpicker -r -z & sleep 0.1; grim -g "$(slurp)" - | convert - -resize 300% - | tesseract - - | wl-copy; killall hyprpicker]]))hl.bind("CTRL + ALT + S",          hl.dsp.exec_cmd("sh /home/zeptic/zeptittyconf/vimAnywhere-hyprland/copyToClipboardHook.sh"))

hl.bind("CTRL + ALT + V",          hl.dsp.exec_cmd("sh /home/zeptic/zeptittyconf/vimAnywhere-hyprland/run.sh"))

-- Workspace Navigation (Home Row)
local ws_map = {
    S = 1,
    D = 2,
    F = 3,
    G = 4,
    W = 11,
    E = 12,
    R = 13,
}

for key, ws in pairs(ws_map) do
    -- Switch workspace
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = ws }))
    -- Move container to workspace
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = ws, follow = false }))
end

-- Audio / Volume (PipeWire)
-- Controls @DEFAULT_AUDIO_SINK@ (Desktop Apps virtual sink) without affecting REAPER's direct ALC4080 feed
hl.bind("XF86AudioRaiseVolume",        hl.dsp.exec_cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"), { repeating = true, locked = true })
hl.bind("XF86AudioLowerVolume",        hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),        { repeating = true, locked = true })
hl.bind("XF86AudioMute",               hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),       { locked = true })
hl.bind("XF86AudioMicMute",            hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),     { locked = true })

hl.bind(mainMod .. " + equal",         hl.dsp.exec_cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"), { repeating = true, locked = true })
hl.bind(mainMod .. " + minus",         hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),        { repeating = true, locked = true })
hl.bind(mainMod .. " + SHIFT + equal", hl.dsp.exec_cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 1%+"), { repeating = true, locked = true })
hl.bind(mainMod .. " + SHIFT + minus", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 1%-"),        { repeating = true, locked = true })
hl.bind(mainMod .. " + M",             hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),       { locked = true })
hl.bind(mainMod .. " + SHIFT + M",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),     { locked = true })
-- END Audio / Volume (PipeWire)

-- Mouse Actions
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + mouse:272",  hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273",  hl.dsp.window.resize(), { mouse = true })

-- =============================================================================
-- WINDOW RULES: GAMING & ENGINE HOOKS
-- =============================================================================
hl.window_rule({ match = { class = "Discovery.exe" }, immediate = true })

hl.window_rule({
    name     = "steam-tweaks",
    match    = { class = "steam", float = true },
    min_size = "1 1",
    rounding = 0,
})

-- Game Tagging
local game_matchers = {
    { xdg_tag       = "proton-game" },
    { initial_class = "steam_app_.*" },
    { class         = "cs2" },
    { class         = "momentum" },
    { class         = "com.moonlight_stream.Moonlight" },
    { class         = "gamescope" },
    { class         = "Minecraft.*" },
    { class         = "^(?i)(discovery|thefinals).*" },
}

for _, match_cond in ipairs(game_matchers) do
    hl.window_rule({ match = match_cond, tag = "+game" })
end

-- Applied Rules for Tagged Games
hl.window_rule({
    name              = "games-fullscreen",
    match             = { tag = "game", fullscreen = true },
    border_size       = 0,
    rounding          = 0,
    decorate          = false,
    sync_fullscreen   = true,
    no_anim           = true,
    no_blur           = true,
    no_dim            = true,
    no_max_size       = true,
    no_shadow         = true,
    persistent_size   = true,
    focus_on_activate = true,
    immediate         = true,
})

hl.window_rule({
    name         = "game-popups",
    match        = { tag = "game" },
    content      = "game",
    workspace    = 4,
    center       = true,
    idle_inhibit = "always",
})

-- =============================================================================
-- WINDOW RULES: APPLICATIONS & UTILITIES
-- =============================================================================
-- Mangoapp Quick Overlay
hl.window_rule({
    name             = "mangoapp-overlay",
    match            = { class = "^(mangoapp)$" },
    float            = true,
    pin              = true,
    no_anim          = true,
    no_shadow        = true,
    no_initial_focus = true,
    move             = "100%-w-20 20",
    rounding         = 0,
    border_size      = 0,
})

-- Dialogs & Media
hl.window_rule({
    name   = "file-picker-dialog",
    match  = { title = "^(Save File)$" },
    float  = true,
    opaque = true,
    size   = { 800, 480 },
})

hl.window_rule({
    name   = "picture-in-picture",
    match  = { title = "^([Pp]icture[-\\s]in[-\\s][Pp]icture)$" },
    float  = true,
    pin    = true,
})

hl.window_rule({
    name    = "mpv-video",
    match   = { class = "^(mpv)$" },
    opacity = "1.0 1.0 override",
    opaque  = true,
    no_blur = true,
    no_dim  = true,
})

hl.window_rule({
    name             = "carla-patchbay",
    match            = { class = "^(Carla)$" },
    float            = true,
    no_max_size      = true,
    no_initial_focus = true,
    focus_on_activate = true,
})

-- Floating Windows & Sizes
hl.window_rule({ name = "clipboard-mgr", match = { class = "(clipse)" }, float = true, size = { 622, 652 } })
hl.window_rule({ name = "calculator",    match = { class = "^(org.gnome.Calculator)$" }, float = true, size = { 500, 650 } })
hl.window_rule({ name = "rquickshare",   match = { class = "^(rquickshare)$" }, float = true, size = { 1280, 720 } })
hl.window_rule({ name = "zathura-pdf",   match = { class = "^(org.pwmt.zathura)$" }, opacity = 0.9 })

-- System Applets (Floating)
local floating_utilities = {
    "xfce-polkit",
    "xdg-desktop-portal-gtk",
    "qt5ct",
    "org.pulseaudio.pavucontrol",
    "blueman-manager",
}

for _, app in ipairs(floating_utilities) do
    hl.window_rule({ match = { class = "^(" .. app .. ")$" }, float = true })
end

-- Workspace Assignments
hl.window_rule({ match = { title = "^(Steam)$" },                workspace = "11 silent" })
hl.window_rule({ match = { class = "^(steam)$" },                workspace = "11 silent" })
hl.window_rule({ match = { title = "^(Sign in to Steam)$" },      workspace = "11 silent" })
hl.window_rule({ match = { class = "^(looking-glass-client)$" }, workspace = "11 silent" })
hl.window_rule({ match = { title = "^(vesktop)$" },              workspace = "12 silent" })
hl.window_rule({ match = { title = "^(Discord)$" },              workspace = "12 silent" })

-- =============================================================================
-- AUTOSTART
-- =============================================================================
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
