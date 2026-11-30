-- ╭────────────────────────────────────────────────────────────────╮
-- │  桜 Sakura — Hyprland 0.57+ (Lua only; hyprland.conf is no      │
-- │  longer read). Rosé Pine + petal pink #f5c2d8.                  │
-- │  Wiki (0.57.0): https://wiki.hypr.land/0.57.0/                  │
-- ╰────────────────────────────────────────────────────────────────╯

local home        = os.getenv("HOME") or ""
local hyprDir     = home .. "/.config/hypr"
local scripts     = hyprDir .. "/scripts"
local terminal    = "kitty"
local fileManager = "thunar"
local browser     = "firefox"
local menu        = "pkill -x wofi || wofi --show drun"
local monitorApp  = scripts .. "/monitor.sh"
local mainMod     = "SUPER"

-- Rosé Pine + sakura palette
local c = {
    base    = "rgba(191724ff)",
    surface = "rgba(1f1d2eff)",
    overlay = "rgba(26233aff)",
    muted   = "rgba(6e6a86ff)",
    subtle  = "rgba(908caaff)",
    text    = "rgba(e0def4ff)",
    love    = "rgba(eb6f92ff)",
    gold    = "rgba(f6c177ff)",
    rose    = "rgba(ebbcbaff)",
    pine    = "rgba(31748fff)",
    foam    = "rgba(9ccfd8ff)",
    iris    = "rgba(c4a7e7ff)",
    hlmed   = "rgba(403d52ff)",
    sakura  = "rgba(f5c2d8ff)",
}

-----------------
---- MONITOR ----
-----------------
-- Any monitor: preferred mode, auto position, auto scale.
-- Pin the laptop panel to a mode if you like, e.g.:
-- hl.monitor({ output = "eDP-1", mode = "1920x1080@144", position = "0x0", scale = 1 })
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

----------------------------
---- HYBRID GRAPHICS (GPU) --
----------------------------
-- Hyprland renders on the Radeon 680M iGPU; the RTX 4060 stays in RTD3
-- (powered off) and is used only via `prime-run`. Stable symlinks
-- /dev/dri/sakura-igpu and /dev/dri/sakura-dgpu come from the udev rule
-- /etc/udev/rules.d/61-sakura-gpu.rules (installed by install.sh).
-- /dev/dri/by-path names contain ':' and cannot be used in AQ_DRM_DEVICES.
-- External monitor wired to the NVIDIA GPU: run `gpu-mode.sh hybrid`, re-login.
local function readable(path)
    local ok, f = pcall(io.open, path, "r")
    if ok and f then
        f:close()
        return true
    end
    return false
end

local igpu = "/dev/dri/sakura-igpu"
local dgpu = "/dev/dri/sakura-dgpu"
if readable(igpu) then
    local devices = igpu
    if readable(hyprDir .. "/.use-dgpu-outputs") and readable(dgpu) then
        devices = devices .. ":" .. dgpu
    end
    hl.env("AQ_DRM_DEVICES", devices)
end

-------------
---- ENV ----
-------------
hl.env("XCURSOR_THEME", "BreezeX-RosePine-Linux")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "rose-pine-hyprcursor")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("GDK_BACKEND", "wayland,x11,*")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "qt5ct:qt6ct")  -- Qt5 apps load qt5ct, Qt6 apps fall back to qt6ct
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("SDL_VIDEODRIVER", "wayland,x11")
hl.env("CLUTTER_BACKEND", "wayland")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
-- Video decoding on the iGPU (radeonsi) so YouTube never wakes the RTX.
hl.env("LIBVA_DRIVER_NAME", "radeonsi")
hl.env("VDPAU_DRIVER", "radeonsi")

-------------------
---- AUTOSTART ----
-------------------
hl.on("hyprland.start", function()
    hl.exec_cmd(scripts .. "/theme-apply.sh")
    hl.exec_cmd("hyprpaper")
    hl.exec_cmd("waybar")
    hl.exec_cmd("mako")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("systemctl --user start hyprpolkitagent.service")
    hl.exec_cmd("nm-applet --indicator")
    hl.exec_cmd("blueman-applet")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
end)

---------------------
---- LOOK & FEEL ----
---------------------
hl.config({
    general = {
        gaps_in          = 8,
        gaps_out         = 14,
        border_size      = 2,
        col = {
            active_border         = { colors = { c.sakura, c.love, c.iris }, angle = 45 },
            inactive_border       = "rgba(26233acc)",
            nogroup_border        = "rgba(403d52cc)",
            nogroup_border_active = { colors = { c.gold, c.rose }, angle = 45 },
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
        snap = {
            enabled      = true,
            respect_gaps = true,
        },
    },

    decoration = {
        rounding         = 16,
        rounding_power   = 2.4,
        active_opacity   = 1.0,
        inactive_opacity = 0.94,
        dim_special      = 0.25,
        shadow = {
            enabled        = true,
            range          = 18,
            render_power   = 3,
            offset         = { 0, 4 },
            color          = "rgba(eb6f9233)",   -- warm petal glow, not pure black
            color_inactive = "rgba(11101866)",
        },
        blur = {
            enabled    = true,
            size       = 4,
            passes     = 2,
            noise      = 0.02,
            contrast   = 0.95,
            brightness = 1.05,
            vibrancy   = 0.2,
            popups     = true,
            special    = false,
        },
    },

    -- Groups = tabs: soft pill-shaped tab bar on top of grouped windows
    group = {
        col = {
            border_active          = { colors = { c.sakura, c.love }, angle = 45 },
            border_inactive        = "rgba(403d52cc)",
            border_locked_active   = { colors = { c.gold, c.love }, angle = 45 },
            border_locked_inactive = "rgba(6e6a86cc)",
        },
        groupbar = {
            enabled                   = true,
            font_family               = "Inter",
            font_size                 = 11,
            font_weight_active        = "semibold",
            height                    = 20,
            indicator_height          = 0,
            gradients                 = true,
            gradient_rounding         = 10,
            gradient_round_only_edges = false,
            rounding                  = 10,
            round_only_edges          = false,
            gaps_in                   = 4,
            gaps_out                  = 4,
            keep_upper_gap            = false,
            text_color                = c.base,
            text_color_inactive       = c.subtle,
            col = {
                active          = c.sakura,
                inactive        = "rgba(26233ae6)",
                locked_active   = c.gold,
                locked_inactive = "rgba(403d52e6)",
            },
        },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
        smart_split    = false,
    },

    master = {
        new_status = "master",
    },

    misc = {
        force_default_wallpaper  = 0,
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        background_color         = "rgb(191724)",
        focus_on_activate        = true,
        animate_manual_resizes   = true,
        enable_swallow           = true,
        swallow_regex            = "^(kitty)$",
        vrr                      = 2,
        middle_click_paste       = false,
    },

    cursor = {
        inactive_timeout     = 5,
        sync_gsettings_theme = true,
    },

    xwayland = {
        force_zero_scaling = true,
    },

    ecosystem = {
        no_update_news  = false,
        no_donation_nag = true,
    },
})

---------------------------------------
---- ANIMATIONS: soft fade-pop 🌸 ----
---------------------------------------
-- Windows bloom from 87% on a soft spring while fading in; workspaces
-- cross-fade; layers (wofi, mako) use a short fade.
hl.curve("petal",        { type = "bezier", points = { { 0.22, 1 },  { 0.36, 1 } } })
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 },  { 0.32, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("linear",       { type = "bezier", points = { { 0, 0 },     { 1, 1 }    } })
hl.curve("bloom",        { type = "spring", mass = 1, stiffness = 210, damping = 22 })

hl.animation({ leaf = "global",           enabled = true, speed = 10,  bezier = "default" })
hl.animation({ leaf = "windows",          enabled = true, speed = 4.2, spring = "bloom" })
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 4.0, spring = "bloom",        style = "popin 87%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 1.6, bezier = "almostLinear", style = "popin 90%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 3.6, spring = "bloom" })
hl.animation({ leaf = "fadeIn",           enabled = true, speed = 2.0, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",          enabled = true, speed = 1.5, bezier = "almostLinear" })
hl.animation({ leaf = "fade",             enabled = true, speed = 3.0, bezier = "petal" })
hl.animation({ leaf = "border",           enabled = true, speed = 5.4, bezier = "easeOutQuint" })
hl.animation({ leaf = "layers",           enabled = true, speed = 3.0, bezier = "petal" })
hl.animation({ leaf = "layersIn",         enabled = true, speed = 2.0, bezier = "petal",        style = "fade" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 1.5, bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",     enabled = true, speed = 1.8, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut",    enabled = true, speed = 1.4, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 2.2, bezier = "petal",        style = "fade" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 2.6, spring = "bloom",        style = "slidevert" })

---------------
---- INPUT ----
---------------
-- US/RU layouts, toggled with Alt+Shift (xkb option, not a Hyprland bind).
-- resolve_binds_by_sym = false keeps SUPER+<letter> working on the RU layout.
hl.config({
    input = {
        kb_layout            = "us,ru",
        kb_options           = "grp:alt_shift_toggle",
        follow_mouse         = 1,
        sensitivity          = 0,
        resolve_binds_by_sym = false,
        numlock_by_default   = true,
        repeat_rate          = 35,
        repeat_delay         = 300,
        touchpad = {
            natural_scroll       = true,
            tap_to_click         = true,
            disable_while_typing = true,
            clickfinger_behavior = true,
            scroll_factor        = 0.8,
        },
    },
})

-- Touchpad: 3-finger horizontal swipe = workspaces, 3-finger down = scratchpad
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = 3, direction = "down", action = "special", workspace_name = "scratch" })

------------------
---- KEYBINDS ----
------------------
-- Full table: docs/KEYBINDS.md; SUPER+F1 shows a cheat sheet.
-- Conflict check: scripts/verify.sh (extracts binds straight from this file).

-- Apps
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal),                    { description = "terminal" })
hl.bind(mainMod .. " + Space",  hl.dsp.exec_cmd(menu),                        { description = "app launcher" })
hl.bind(mainMod .. " + E",      hl.dsp.exec_cmd(fileManager),                 { description = "file manager" })
hl.bind(mainMod .. " + B",      hl.dsp.exec_cmd(browser),                     { description = "browser" })
hl.bind(mainMod .. " + C",      hl.dsp.exec_cmd("hyprpicker -a -f hex"),      { description = "color picker" })
hl.bind(mainMod .. " + V",      hl.dsp.exec_cmd(scripts .. "/clipboard.sh"),  { description = "clipboard history" })
hl.bind(mainMod .. " + M",      hl.dsp.exec_cmd(monitorApp),                  { description = "system monitor (Resources/GPUs/Hardware)" })
hl.bind(mainMod .. " + F1",     hl.dsp.exec_cmd(scripts .. "/cheatsheet.sh"), { description = "keybind cheat sheet" })

-- Notifications (mako)
hl.bind(mainMod .. " + N",         hl.dsp.exec_cmd("makoctl dismiss"),       { description = "dismiss notification" })
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd("makoctl restore"),       { description = "restore notification" })
hl.bind(mainMod .. " + CTRL + N",  hl.dsp.exec_cmd("makoctl dismiss --all"), { description = "dismiss all notifications" })

-- Windows
hl.bind(mainMod .. " + Q",         hl.dsp.window.close(),                                                { description = "close window" })
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.window.kill(),                                                 { description = "kill window process" })
hl.bind(mainMod .. " + F",         hl.dsp.window.fullscreen({ action = "toggle", mode = "fullscreen" }), { description = "fullscreen" })
hl.bind(mainMod .. " + W",         hl.dsp.window.float({ action = "toggle" }),                           { description = "toggle floating" })
hl.bind(mainMod .. " + P",         hl.dsp.window.pin({ action = "toggle" }),                             { description = "pin window" })
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.window.pseudo({ action = "toggle" }),                          { description = "pseudotile" })

-- Focus / move: arrows and vim keys (SUPER+CTRL+HJKL; SUPER+L is lock)
local dirs = {
    { key = "Left",  vim = "H", dir = "left"  },
    { key = "Right", vim = "L", dir = "right" },
    { key = "Up",    vim = "K", dir = "up"    },
    { key = "Down",  vim = "J", dir = "down"  },
}
for _, d in ipairs(dirs) do
    hl.bind(mainMod .. " + " .. d.key,                hl.dsp.focus({ direction = d.dir }),        { description = "focus " .. d.dir })
    hl.bind(mainMod .. " + SHIFT + " .. d.key,        hl.dsp.window.move({ direction = d.dir }),  { description = "move window " .. d.dir })
    hl.bind(mainMod .. " + CTRL + " .. d.vim,         hl.dsp.focus({ direction = d.dir }),        { description = "focus (vim) " .. d.dir })
    hl.bind(mainMod .. " + CTRL + SHIFT + " .. d.vim, hl.dsp.window.move({ direction = d.dir }),  { description = "move window (vim) " .. d.dir })
    -- Tabs: pull the window into the neighbouring group
    hl.bind(mainMod .. " + ALT + " .. d.key,          hl.dsp.window.move({ into_group = d.dir }), { description = "move into group " .. d.dir })
end

hl.bind(mainMod .. " + Tab",         hl.dsp.window.cycle_next(),                 { description = "next window" })
hl.bind(mainMod .. " + SHIFT + Tab", hl.dsp.window.cycle_next({ next = false }), { description = "previous window" })

-- Workspaces 1–10 (0 = 10); SHIFT moves the window and follows it
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }),                      { description = "workspace " .. i })
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i, follow = true }), { description = "move window to workspace " .. i })
end
hl.bind(mainMod .. " + mouse_down",   hl.dsp.focus({ workspace = "e+1" }), { description = "next workspace" })
hl.bind(mainMod .. " + mouse_up",     hl.dsp.focus({ workspace = "e-1" }), { description = "previous workspace" })
hl.bind(mainMod .. " + CTRL + Right", hl.dsp.focus({ workspace = "e+1" }), { description = "next workspace" })
hl.bind(mainMod .. " + CTRL + Left",  hl.dsp.focus({ workspace = "e-1" }), { description = "previous workspace" })

-- Mouse
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true, description = "drag window" })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "resize window" })

-- Tabs = Hyprland groups
hl.bind(mainMod .. " + G",            hl.dsp.group.toggle(),                       { description = "toggle tab group" })
hl.bind(mainMod .. " + SHIFT + G",    hl.dsp.group.lock({ action = "toggle" }),    { description = "lock group" })
hl.bind(mainMod .. " + bracketleft",  hl.dsp.group.prev(),                         { description = "previous tab" })
hl.bind(mainMod .. " + bracketright", hl.dsp.group.next(),                         { description = "next tab" })
hl.bind(mainMod .. " + CTRL + G",     hl.dsp.window.move({ out_of_group = true }), { description = "move window out of group" })

-- Scratchpad (special:scratch)
hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("scratch"),            { description = "toggle scratchpad" })
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:scratch" }), { description = "send window to scratchpad" })

-- Resize mode: SUPER+R, then arrows / hjkl; Enter or Esc leaves
hl.bind(mainMod .. " + R", hl.dsp.submap("resize"), { description = "resize mode" })
hl.define_submap("resize", function()
    local step = 40
    local rs = {
        { keys = { "Left",  "H" }, x = -step, y = 0 },
        { keys = { "Right", "L" }, x = step,  y = 0 },
        { keys = { "Up",    "K" }, x = 0,     y = -step },
        { keys = { "Down",  "J" }, x = 0,     y = step },
    }
    for _, r in ipairs(rs) do
        for _, k in ipairs(r.keys) do
            hl.bind(k, hl.dsp.window.resize({ x = r.x, y = r.y, relative = true }), { repeating = true, description = "resize" })
        end
    end
    hl.bind("Escape", hl.dsp.submap("reset"), { description = "leave resize mode" })
    hl.bind("Return", hl.dsp.submap("reset"), { description = "leave resize mode" })
end)

-- Session
hl.bind(mainMod .. " + L",         hl.dsp.exec_cmd("loginctl lock-session"),   { description = "lock screen" })
hl.bind(mainMod .. " + Escape",    hl.dsp.exec_cmd(scripts .. "/powermenu.sh"), { description = "power menu" })
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.reload_config(),                      { description = "reload config" })

-- Screenshots (grim + slurp, satty editor)
hl.bind("Print",                       hl.dsp.exec_cmd(scripts .. "/screenshot.sh area"),   { description = "screenshot: area" })
hl.bind(mainMod .. " + Print",         hl.dsp.exec_cmd(scripts .. "/screenshot.sh output"), { description = "screenshot: current monitor" })
hl.bind(mainMod .. " + SHIFT + Print", hl.dsp.exec_cmd(scripts .. "/screenshot.sh full"),   { description = "screenshot: all monitors" })
hl.bind(mainMod .. " + ALT + Print",   hl.dsp.exec_cmd(scripts .. "/screenshot.sh edit"),   { description = "screenshot: area + satty editor" })

-- Layout by hand (the main switch is Alt+Shift via xkb)
hl.bind(mainMod .. " + SHIFT + Space", hl.dsp.exec_cmd("hyprctl switchxkblayout all next"), { description = "switch US/RU layout" })

-- Media, volume, brightness (also work on the lock screen)
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true, description = "volume up" })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true, description = "volume down" })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, description = "mute" })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, description = "mute microphone" })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true, description = "brightness up" })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true, description = "brightness down" })
hl.bind("XF86AudioNext",         hl.dsp.exec_cmd("playerctl next"),       { locked = true, description = "next track" })
hl.bind("XF86AudioPrev",         hl.dsp.exec_cmd("playerctl previous"),   { locked = true, description = "previous track" })
hl.bind("XF86AudioPlay",         hl.dsp.exec_cmd("playerctl play-pause"), { locked = true, description = "play/pause" })
hl.bind("XF86AudioPause",        hl.dsp.exec_cmd("playerctl play-pause"), { locked = true, description = "play/pause" })

---------------
---- RULES ----
---------------
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})

-- Small utilities float, centered
hl.window_rule({
    name  = "float-utilities",
    match = { class = "^(nmtui|pavucontrol|org.pulseaudio.pavucontrol|blueman-manager|nm-connection-editor|nwg-look|qt5ct|qt6ct|mcontrolcenter|MControlCenter|xdg-desktop-portal-gtk|org.gnome.FileRoller|file-roller)$" },
    float  = true,
    center = true,
    size   = { "monitor_w * 0.5", "monitor_h * 0.6" },
})

hl.window_rule({
    name  = "float-dialogs",
    match = { title = "^(Open File|Save File|Open Folder|Choose Files|Save As|File Upload)(.*)$" },
    float  = true,
    center = true,
})

-- Sakura system monitor (kitty tabs: Resources / GPUs / Hardware)
hl.window_rule({
    name  = "sakura-monitor",
    match = { class = "^(sakura-monitor)$" },
    float  = true,
    center = true,
    size   = { "monitor_w * 0.7", "monitor_h * 0.7" },
    persistent_size = true,
})

-- satty screenshot editor
hl.window_rule({
    name  = "satty-editor",
    match = { class = "^(com.gabm.satty|org.satty.satty|satty)$" },
    float  = true,
    center = true,
    size   = { "monitor_w * 0.75", "monitor_h * 0.75" },
})

-- Firefox picture-in-picture
hl.window_rule({
    name  = "pip",
    match = { title = "^(Picture-in-Picture)$" },
    float = true,
    pin   = true,
    size  = { "monitor_w * 0.25", "monitor_h * 0.25" },
    move  = { "monitor_w * 0.74", "monitor_h * 0.72" },
    keep_aspect_ratio = true,
})

-- Keep the screen awake while something is fullscreen (video, games)
hl.window_rule({
    name  = "idle-inhibit-fullscreen",
    match = { class = ".*" },
    idle_inhibit = "fullscreen",
})

-- Steam games: no blur/shadow, opaque
hl.window_rule({
    name  = "steam-games",
    match = { class = "^(steam_app_.*|gamescope)$" },
    content   = "game",
    no_blur   = true,
    no_shadow = true,
    opaque    = true,
})

-- Layers: blur behind the bar, launcher and notifications
hl.layer_rule({ name = "blur-waybar",       match = { namespace = "waybar" },        blur = true, ignore_alpha = 0.3 })
hl.layer_rule({ name = "blur-wofi",         match = { namespace = "wofi" },          blur = true, ignore_alpha = 0.3, dim_around = true })
hl.layer_rule({ name = "blur-mako",         match = { namespace = "notifications" }, blur = true, ignore_alpha = 0.3 })
hl.layer_rule({ name = "no-anim-selection", match = { namespace = "selection" },     no_anim = true })

-- Permissions (only enforced if you enable ecosystem.enforce_permissions)
hl.permission("/usr/(bin|local/bin)/grim", "screencopy", "allow")
hl.permission("/usr/(bin|local/bin)/hyprpicker", "screencopy", "allow")
hl.permission("/usr/(bin|local/bin)/hyprlock", "screencopy", "allow")
hl.permission("/usr/(lib|libexec|lib64)/xdg-desktop-portal-hyprland", "screencopy", "allow")
