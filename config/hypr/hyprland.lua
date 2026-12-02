-- ╭────────────────────────────────────────────────────────────────╮
-- │  Sakura v2 - Hyprland 0.57+ (Lua only; hyprland.conf is no      │
-- │  longer read). Colours come from the wallpaper (matugen).       │
-- │  Wiki (0.57.0): https://wiki.hypr.land/0.57.0/                  │
-- ╰────────────────────────────────────────────────────────────────╯

local home        = os.getenv("HOME") or ""
local hyprDir     = home .. "/.config/hypr"
local scripts     = hyprDir .. "/scripts"
local terminal    = "kitty"
local fileManager = "thunar"
local browser     = "firefox"
local menu        = hyprDir .. "/scripts/launcher.sh"
local monitorApp  = scripts .. "/monitor.sh"
local mainMod     = "SUPER"

-- Palette: ~/.config/hypr/colors.lua is written by matugen (sakura-theme)
-- every time the wallpaper changes, then `hyprctl reload` re-reads it.
-- The table below is only the fallback for the very first start.
local c = {
    primary   = "rgba(f7b1deff)",
    primary_d = "rgba(e0a0c8ff)",
    outline   = "rgba(504349cc)",
    surface   = "rgba(181215ff)",
    container = "rgba(2f2829e6)",
    text      = "rgba(eddfe4ff)",
    subtle    = "rgba(d4c2caff)",
    shadow    = "rgba(00000040)",
    error     = "rgba(ffb4abff)",
    bg        = "rgb(181215)",
}
do
    local ok, chunk = pcall(loadfile, hyprDir .. "/colors.lua")
    if ok and chunk then
        local ok2, pal = pcall(chunk)
        if ok2 and type(pal) == "table" then
            for k, v in pairs(pal) do c[k] = v end
        end
    end
end

-----------------
---- MONITOR ----
-----------------
-- Any monitor: preferred mode, auto position, auto scale.
-- Pin the laptop panel to a mode if you like, e.g.:
-- hl.monitor({ output = "eDP-1", mode = "1920x1080@144", position = "0x0", scale = 1 })
-- Laptop panel (MSI, 1920x1080): native mode, scale 1 = sharp text and no
-- fractional-scaling blur in XWayland apps.
hl.monitor({
    output   = "eDP-1",
    mode     = "preferred",
    position = "0x0",
    scale    = 1,
})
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
-- greetd/ReGreet sessions do not read ~/.zprofile: put ~/.local/bin (sakura-theme,
-- sakura-clock, ...) on PATH for everything Hyprland starts (autostart, binds).
-- Guarded so `hyprctl reload` does not prepend it again.
do
    local path   = os.getenv("PATH") or "/usr/local/bin:/usr/bin"
    local locbin = home .. "/.local/bin"
    if not string.find(":" .. path .. ":", ":" .. locbin .. ":", 1, true) then
        hl.env("PATH", locbin .. ":" .. path)
    end
end
hl.env("XCURSOR_THEME", "BreezeX-RosePine-Linux")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "rose-pine-hyprcursor")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("GDK_BACKEND", "wayland,x11,*")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "qt5ct:qt6ct")  -- Qt5 apps load qt5ct, Qt6 apps fall back to qt6ct
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
-- Scaling: Hyprland scales the outputs; toolkits must not scale a second time.
hl.env("GDK_SCALE", "1")
hl.env("GDK_DPI_SCALE", "1")
hl.env("QT_SCALE_FACTOR", "1")
hl.env("QT_ENABLE_HIGHDPI_SCALING", "1")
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
    -- wallpaper + palette, notifications, settings restore, then the bar.
    -- waybar starts last: a fan-profile signal while it is still starting kills it.
    hl.exec_cmd(scripts .. "/autostart.sh")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("systemctl --user start hyprpolkitagent.service")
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
            -- one colour family: solid accent for the focused window, quiet outline otherwise
            active_border         = c.primary,
            inactive_border       = c.outline,
            nogroup_border        = c.outline,
            nogroup_border_active = c.primary_d,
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
        rounding         = 14,
        rounding_power   = 2.4,
        active_opacity   = 1.0,
        inactive_opacity = 0.96,
        dim_special      = 0.25,
        shadow = {
            enabled        = true,
            range          = 10,
            render_power   = 4,
            offset         = { 0, 3 },
            color          = c.shadow,           -- soft neutral shadow, no coloured glow
            color_inactive = "rgba(00000018)",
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
            border_active          = c.primary,
            border_inactive        = c.outline,
            border_locked_active   = c.primary_d,
            border_locked_inactive = c.outline,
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
            text_color                = c.surface,
            text_color_inactive       = c.subtle,
            col = {
                active          = c.primary,
                inactive        = c.container,
                locked_active   = c.primary_d,
                locked_inactive = c.container,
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
        background_color         = c.bg,
        -- tiled windows keep the min/max size the app asks for, so apps never
        -- end up squeezed below the size they need
        size_limits_tiled        = true,
        disable_scale_notification = true,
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

-- Notifications + quick settings (swaync)
hl.bind(mainMod .. " + N",         hl.dsp.exec_cmd("swaync-client -t -sw"), { description = "control centre (quick settings + notifications)" })
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd(scripts .. "/sakura-state.sh dnd-toggle"), { description = "toggle do not disturb" })
hl.bind(mainMod .. " + CTRL + N",  hl.dsp.exec_cmd("swaync-client -C -sw"), { description = "clear all notifications" })

-- Wallpaper + palette (everything recolours from the picture)
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd("sakura-theme pick"), { description = "wallpaper picker" })
hl.bind(mainMod .. " + ALT + W",   hl.dsp.exec_cmd("sakura-theme next"), { description = "next wallpaper" })

-- MSI fans (msi-ec) and keyboard light
hl.bind(mainMod .. " + ALT + F", hl.dsp.exec_cmd(scripts .. "/msi-fan.sh cycle"),        { description = "fan profile: silent / balanced / performance" })
hl.bind(mainMod .. " + ALT + B", hl.dsp.exec_cmd(scripts .. "/msi-fan.sh boost toggle"), { description = "Cooler Boost on/off" })
hl.bind(mainMod .. " + ALT + K", hl.dsp.exec_cmd(scripts .. "/kbd-backlight.sh toggle"), { description = "keyboard backlight on/off" })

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

-- Resize from the keyboard: SUPER + minus / equal (width), SUPER+SHIFT + minus / equal (height).
-- No resize submap on purpose: a forgotten "resize mode" turned plain arrows / hjkl
-- typed in the browser into window resizes. Every bind here needs SUPER held
-- (scripts/check-keybind-conflicts.py enforces that); SUPER + right drag also resizes.
hl.bind(mainMod .. " + minus",         hl.dsp.window.resize({ x = -40, y = 0, relative = true }), { repeating = true, description = "narrower window" })
hl.bind(mainMod .. " + equal",         hl.dsp.window.resize({ x = 40,  y = 0, relative = true }), { repeating = true, description = "wider window" })
hl.bind(mainMod .. " + SHIFT + minus", hl.dsp.window.resize({ x = 0, y = -40, relative = true }), { repeating = true, description = "shorter window" })
hl.bind(mainMod .. " + SHIFT + equal", hl.dsp.window.resize({ x = 0, y = 40,  relative = true }), { repeating = true, description = "taller window" })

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

-- Media and Fn keys (also work on the lock screen). swayosd draws the pill.
-- Bravo 15 C7V / MS-158N hotkey row (Fn lock LED on Esc; Fn+Esc toggles it):
--   F1 mute, F2 vol down, F3 vol up, then touchpad, mic, webcam.
--   Keyboard light is Fn+PgUp / Fn+PgDn (XF86KbdBrightness*), not an F-key.
--   Airplane is Fn+F10 on the English Bravo 15 manual (XF86RFKill / XF86WLAN).
-- msi-wmi emits brightness/volume/mute (0xD0-0xD4) and DROPS webcam 0x57,
-- wlan 0x5f, bluetooth 0x56 and touchpad 0x08. The XF86 binds below are what
-- those keys produce when the AT keyboard (or a future keymap) delivers them.
-- UNVERIFIED until `wev` shows the symbol: if wev is silent and dmesg says
-- "Unknown key pressed", the kernel ate the combo. See docs/HARDWARE.md.
-- Do not bind Page_Up/Page_Down; confirm with wev before changing a keysym.
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd(scripts .. "/fn-actions.sh volume-up"),       { locked = true, repeating = true, description = "volume up" })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd(scripts .. "/fn-actions.sh volume-down"),     { locked = true, repeating = true, description = "volume down" })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd(scripts .. "/fn-actions.sh volume-mute"),     { locked = true, description = "mute" })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd(scripts .. "/fn-actions.sh mic-mute"),        { locked = true, description = "mute microphone" })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(scripts .. "/fn-actions.sh brightness-up"),   { locked = true, repeating = true, description = "brightness up" })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(scripts .. "/fn-actions.sh brightness-down"), { locked = true, repeating = true, description = "brightness down" })
hl.bind("XF86KbdBrightnessUp",   hl.dsp.exec_cmd(scripts .. "/fn-actions.sh kbd-up"),          { locked = true, repeating = true, description = "keyboard backlight up" })
hl.bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd(scripts .. "/fn-actions.sh kbd-down"),        { locked = true, repeating = true, description = "keyboard backlight down" })
hl.bind("XF86KbdLightOnOff",     hl.dsp.exec_cmd(scripts .. "/fn-actions.sh kbd-toggle"),      { locked = true, description = "keyboard backlight on/off" })
hl.bind("XF86TouchpadToggle",    hl.dsp.exec_cmd(scripts .. "/fn-actions.sh touchpad"),        { locked = true, description = "touchpad on/off" })
hl.bind("XF86TouchpadOn",        hl.dsp.exec_cmd(scripts .. "/fn-actions.sh touchpad-on"),     { locked = true, description = "touchpad on" })
hl.bind("XF86TouchpadOff",       hl.dsp.exec_cmd(scripts .. "/fn-actions.sh touchpad-off"),    { locked = true, description = "touchpad off" })
hl.bind("XF86WebCam",            hl.dsp.exec_cmd(scripts .. "/fn-actions.sh webcam"),          { locked = true, description = "webcam on/off" })
hl.bind("XF86RFKill",            hl.dsp.exec_cmd(scripts .. "/fn-actions.sh airplane"),        { locked = true, description = "airplane mode" })
hl.bind("XF86WLAN",              hl.dsp.exec_cmd(scripts .. "/fn-actions.sh wifi"),            { locked = true, description = "wifi radio" })
hl.bind("XF86Bluetooth",         hl.dsp.exec_cmd(scripts .. "/fn-actions.sh bluetooth"),       { locked = true, description = "bluetooth radio" })
hl.bind("XF86Tools",             hl.dsp.exec_cmd(scripts .. "/fn-actions.sh tools"),           { locked = true, description = "MSI Center" })
hl.bind("XF86Display",           hl.dsp.exec_cmd(scripts .. "/fn-actions.sh display"),         { locked = true, description = "display key (logged)" })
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

-- WINDOW SIZING
-- Rule of thumb: never force a size on normal apps (that is what made apps
-- complain about a "required width/height"). Only small utilities, dialogs and
-- pickers float, and they get a comfortable size plus a minimum they cannot
-- shrink below. misc.size_limits_tiled keeps app minimums in tiling too.

-- Settings-style utilities: float, centered, roomy, never smaller than 640x420
hl.window_rule({
    name  = "float-utilities",
    match = { class = "^(nmtui|pavucontrol|org.pulseaudio.pavucontrol|blueman-manager|nm-connection-editor|sakura-wifi|nwg-look|qt5ct|qt6ct|mcontrolcenter|MControlCenter|org.gnome.FileRoller|file-roller|com.saivert.pwvucontrol|io.missioncenter.MissionCenter)$" },
    float    = true,
    center   = true,
    size     = { "monitor_w * 0.46", "monitor_h * 0.58" },
    min_size = { 640, 420 },
})

-- File pickers (GTK portal, KDE dialog, Electron/Chromium) and other dialogs
hl.window_rule({
    name  = "float-file-pickers",
    match = { class = "^(xdg-desktop-portal-gtk|xdg-desktop-portal-kde|org.freedesktop.impl.portal.desktop.kde|kdialog|zenity|org.gnome.Zenity)$" },
    float    = true,
    center   = true,
    size     = { "monitor_w * 0.55", "monitor_h * 0.65" },
    min_size = { 720, 480 },
})
hl.window_rule({
    name  = "float-dialogs",
    match = { title = "^(Open File|Open Files|Save File|Open Folder|Select Folder|Choose Files|Save As|File Upload|Select a File|Choose a file|Export|Import|Preferences|Properties)(.*)$" },
    float    = true,
    center   = true,
    min_size = { 560, 360 },
})
-- Modal dialogs (xdg-dialog / transient): float centered over their parent
hl.window_rule({
    name  = "float-modal",
    match = { modal = true },
    float  = true,
    center = true,
})
-- Polkit / password prompts, Steam's small windows, Firefox/Thunderbird pop-ups
hl.window_rule({
    name  = "float-prompts",
    match = { class = "^(hyprpolkitagent|org.hyprland.hyprpolkitagent|polkit-gnome-authentication-agent-1|gcr-prompter|pinentry-.*)$" },
    float  = true,
    center = true,
    pin    = true,
})
hl.window_rule({
    name  = "steam-small-windows",
    match = { class = "^(steam)$", title = "^(Friends List|Steam Settings|Steam - News.*|Special Offers)$" },
    float  = true,
    center = true,
})
hl.window_rule({
    name  = "browser-popups",
    match = { class = "^(firefox|thunderbird|chromium|google-chrome)$", title = "^(Library|About Mozilla Firefox|Extension:.*|Sign in.*)$" },
    float  = true,
    center = true,
})

-- Sakura system monitor (kitty tabs: Resources / GPUs / Hardware)
hl.window_rule({
    name  = "sakura-monitor",
    match = { class = "^(sakura-monitor)$" },
    float    = true,
    center   = true,
    size     = { "monitor_w * 0.62", "monitor_h * 0.72" },
    min_size = { 900, 560 },          -- btop's smallest layout always fits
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
hl.layer_rule({ name = "blur-waybar",       match = { namespace = "waybar" },                     blur = true, ignore_alpha = 0.3 })
hl.layer_rule({ name = "blur-rofi",         match = { namespace = "rofi" },                       blur = true, ignore_alpha = 0.3, dim_around = true })
hl.layer_rule({ name = "blur-swaync-cc",    match = { namespace = "swaync-control-center" },      blur = true, ignore_alpha = 0.3 })
hl.layer_rule({ name = "blur-swaync-popup", match = { namespace = "swaync-notification-window" }, blur = true, ignore_alpha = 0.3 })
hl.layer_rule({ name = "blur-osd",          match = { namespace = "swayosd" },                    blur = true, ignore_alpha = 0.3 })
hl.layer_rule({ name = "clock-fade",        match = { namespace = "sakura-clock" },               animation = "fade" })
hl.layer_rule({ name = "no-anim-selection", match = { namespace = "selection" },     no_anim = true })

-- Permissions (only enforced if you enable ecosystem.enforce_permissions)
hl.permission("/usr/(bin|local/bin)/grim", "screencopy", "allow")
hl.permission("/usr/(bin|local/bin)/hyprpicker", "screencopy", "allow")
hl.permission("/usr/(bin|local/bin)/hyprlock", "screencopy", "allow")
hl.permission("/usr/(lib|libexec|lib64)/xdg-desktop-portal-hyprland", "screencopy", "allow")
