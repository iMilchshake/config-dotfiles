-- Hyprland config, ported from i3

local mod              = "SUPER"
local terminal         = "alacritty"
local launcher         = "rofi -show"
local wallpaper_script = "~/.config/hypr/scripts/random-wallpaper.sh"
local wallpaper_picker = "~/.config/hypr/scripts/wallpaper-picker.sh"

--------------------------
---- HOST AND LAYOUTS ----
--------------------------

-- dofile with an absolute path: package.path does not cover the config dir
local hypr_dir = os.getenv("HOME") .. "/.config/hypr/"
local layouts = dofile(hypr_dir .. "lib/layouts.lua")
local host = layouts.load_host(hypr_dir .. "hosts/")
local lid = layouts.setup(host)

-----------------
---- STARTUP ----
-----------------

hl.on("hyprland.start", function()
    -- GTK on Wayland reads gsettings, not xsettingsd (i3)
    hl.exec_cmd("gsettings set org.gnome.desktop.interface gtk-theme Nordic")
    hl.exec_cmd("awww-daemon --no-cache") -- skip restoring last wallpaper; the script sets a new one
    hl.exec_cmd(wallpaper_script)
    hl.exec_cmd("waybar")
    hl.exec_cmd("~/.config/hypr/scripts/swaync-output.sh start") -- i3 keeps dunst
    hl.exec_cmd("nm-applet --indicator")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    hl.exec_cmd("hypridle")
    hl.dispatch(hl.dsp.focus({ workspace = "1" })) -- start on main monitor
    -- hl.exec_cmd("wl-paste --watch cliphist store")
end)

-- Screens turned on by a layout switch come up black
hl.on("monitor.added", function() hl.exec_cmd(wallpaper_script .. " --missing") end)

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_STYLE_OVERRIDE", "kvantum") -- Nord for Qt apps (i3 gets this from ~/.xprofile)
hl.env("EDITOR", "nvim") -- also from ~/.xprofile in i3; /etc/environment says nano
hl.env("VISUAL", "nvim")
hl.env("WALLPAPER_DIR", host.wallpaper_dir or os.getenv("HOME") .. "/data/images/other/Wallpaper/wallhaven_nord") -- for scripts/*wallpaper*.sh

local max_volume = host.max_volume or "1.5" -- 1.0 = 100%
hl.env("MAX_VOLUME", max_volume) -- for scrolling in waybar

-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
    general    = {
        gaps_in     = 4, -- per window side: 2*4 = 8 between windows, matches gaps_out
        gaps_out    = 8,
        border_size = 2,
        col         = {
            -- Nord frost gradient; the old flat look: active_border = "rgb(D8DEE9)"
            active_border   = { colors = { "rgb(88C0D0)", "rgb(B48EAD)" }, angle = 45 },
            inactive_border = "rgb(4C566A)",
        },
        layout      = "dwindle",
        allow_tearing = true, -- master switch; only windows with the "immediate" rule tear
    },
    decoration = {
        rounding = 5,
        shadow = {
            enabled      = true,
            range        = 12,
            render_power = 3,
            color        = "rgba(0F111799)",
        },
        blur = {
            enabled = true,
            size    = 2,
            passes  = 1,
            popups  = true,
        },
    },
    animations = { enabled = true },
    dwindle    = { preserve_split = true, force_split = 2 }, -- new windows always right/below (0 = follow mouse)
    misc       = {
        force_default_wallpaper = 0,
        vrr                     = 0, -- off: VRR caused heavy ghosting on DP-2
        disable_hyprland_logo   = true,
        focus_on_activate       = false,
    },
    cursor     = { no_warps = true },
    xwayland   = { force_zero_scaling = true }, -- no blurry X11 apps on scaled monitors
})

-- Animations: short and snappy (speed is in 100ms units)
hl.curve("snappy", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.0 } } })
hl.animation({ leaf = "windows", enabled = true, speed = 2.5, bezier = "snappy", style = "popin 90%" })
hl.animation({ leaf = "fade", enabled = true, speed = 2, bezier = "snappy" })
hl.animation({ leaf = "border", enabled = true, speed = 3, bezier = "snappy" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 2.5, bezier = "snappy", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 2.5, bezier = "snappy", style = "slidevert" })
hl.animation({ leaf = "layers", enabled = true, speed = 2, bezier = "snappy", style = "fade" })

hl.layer_rule({ match = { namespace = "waybar" }, blur = true })
hl.layer_rule({ match = { namespace = "rofi" }, blur = true, ignore_alpha = 0.5 })

-- Smart gaps, borders and rounding: none with a single tiled window
hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
hl.workspace_rule({ workspace = "f[1]", gaps_out = 0, gaps_in = 0 })
hl.window_rule({ name = "no-border-wtv1", match = { float = false, workspace = "w[tv1]" }, border_size = 0, rounding = 0 })
hl.window_rule({ name = "no-border-f1", match = { float = false, workspace = "f[1]" }, border_size = 0, rounding = 0 })

---------------
---- INPUT ----
---------------

hl.config({
    input = {
        kb_layout     = "eu",
        follow_mouse  = 0, -- click to focus
        accel_profile = "flat",
        sensitivity   = 0,
        touchpad      = {
            natural_scroll       = true,
            tap_to_click         = true,
            disable_while_typing = true,
        },
    },
})

-- Touchpads get adaptive accel; the global flat profile stays for mice
local devices = io.open("/proc/bus/input/devices")
if devices then
    for name in devices:read("a"):gmatch('N: Name="([^"]*)"') do
        if name:lower():find("touchpad", 1, true) then
            hl.device({ name = (name:lower():gsub(" ", "-")), accel_profile = "adaptive" })
        end
    end
    devices:close()
end

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

---------------------
---- KEYBINDINGS ----
---------------------

local function exec(keys, cmd) hl.bind(keys, hl.dsp.exec_cmd(cmd)) end

local function floating_tui(keys, class, cmd)
    exec(keys, "alacritty --class " .. class .. " -e bash -norc -c '" .. cmd .. "'")
end

-- Media keys
local locked_repeat = { locked = true, repeating = true }
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l " .. max_volume .. " @DEFAULT_AUDIO_SINK@ 5%+"), locked_repeat)
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("pactl set-sink-volume @DEFAULT_SINK@ -5%"), locked_repeat)
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("pactl set-sink-mute @DEFAULT_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("pactl set-source-mute @DEFAULT_SOURCE@ toggle"), { locked = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set +5%"), locked_repeat)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), locked_repeat)
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

-- Lid: closing keeps the selected layout; the panel only goes off when another screen is enabled
hl.bind("switch:on:Lid Switch", lid.closed, { locked = true })
hl.bind("switch:off:Lid Switch", lid.opened, { locked = true })

-- Programs
exec(mod .. " + Return", terminal)
exec(mod .. " + SHIFT + Return", terminal)
exec(mod .. " + d", launcher)
exec(mod .. " + e", "thunar")
exec(mod .. " + SHIFT + d", "~/.config/rofi/scripts/custom_menu.sh")
exec(mod .. " + SHIFT + e", "rofi -show powermenu -modi powermenu:~/.config/rofi/scripts/rofi-power-menu.sh")
exec(mod .. " + CTRL + l", "hyprlock")
exec(mod .. " + SHIFT + a", "pwmenu -l rofi -m output-devices")
exec(mod .. " + SHIFT + w", wallpaper_script)
exec(mod .. " + w", wallpaper_picker) -- carousel (Quickshell)
exec(mod .. " + p", "~/.config/hypr/scripts/display-menu.sh") -- project menu (Quickshell)
exec(mod .. " + SHIFT + n", "swaync-client -t -sw")

-- Screenshots: freeze screen (hyprpicker), select area (slurp), capture (grim); annotate in satty or copy straight away
exec(mod .. " + CTRL + SHIFT + s",
    [[hyprpicker -r -z & sleep 0.1; f=$(mktemp --suffix=.png); grim -g "$(slurp -d)" "$f"; kill $!; [ -s "$f" ] && satty --filename "$f" --output-filename ~/screenshot-%Y%m%d-%H%M%S.png --copy-command wl-copy --early-exit; rm -f "$f"]])
exec(mod .. " + SHIFT + s", [[hyprpicker -r -z & sleep 0.1; grim -g "$(slurp -d)" - | wl-copy; kill $!]])

-- exec(mod .. " + c", "cliphist list | rofi -dmenu | cliphist decode | wl-copy")

floating_tui(mod .. " + a", "floating_term", "ncpamixer -t o")
floating_tui(mod .. " + t", "floating_term_l", "btop")
floating_tui(mod .. " + b", "floating_term", "bluetuith")
floating_tui(mod .. " + g", "floating_term_l", "glances")
floating_tui(mod .. " + n", "floating_term", "nmtui")

-- Windows
hl.bind(mod .. " + SHIFT + q", hl.dsp.window.close())
hl.bind(mod .. " + f", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind(mod .. " + SHIFT + space", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + space", function()
    local window = hl.get_active_window()
    if not window then return end
    hl.dispatch(hl.dsp.window.cycle_next({ floating = not window.floating, tiled = window.floating }))
end)
-- Approximation of i3 `split v`: next window opens below
hl.bind(mod .. " + v", hl.dsp.layout("preselect d"))
-- Approximation of i3 `layout toggle split`
hl.bind(mod .. " + SHIFT + v", hl.dsp.layout("togglesplit"))
-- i3 tabbed, stacking and focus parent layouts have no equivalent

-- Scratchpad
-- One special workspace per window, to show them one at a time
local scratchpad_prefix = "special:scratchpad-"
hl.bind(mod .. " + SHIFT + x", function()
    local w = hl.get_active_window()
    if not w then return end
    if w.workspace.name:sub(1, 8) == "special:" then
        hl.dispatch(hl.dsp.window.float({ action = "unset" }))
        hl.dispatch(hl.dsp.window.move({ workspace = hl.get_active_workspace(), follow = true }))
    else
        local m = w.monitor -- logical size, to match the 75% x 80% float rule
        hl.dispatch(hl.dsp.window.float({ action = "set" }))
        hl.dispatch(hl.dsp.window.resize({
            x = math.floor(m.width / m.scale * 0.75 + 0.5),
            y = math.floor(m.height / m.scale * 0.8 + 0.5),
        }))
        hl.dispatch(hl.dsp.window.center({}))
        hl.dispatch(hl.dsp.window.move({ workspace = scratchpad_prefix .. w.address, follow = false }))
    end
end)

local function is_scratchpad(ws)
    return ws ~= nil and ws.name:find(scratchpad_prefix, 1, true) == 1
end

local function shown_scratchpad()
    for _, m in ipairs(hl.get_monitors()) do
        if is_scratchpad(m.active_special_workspace) then return m.active_special_workspace end
    end
end

-- Global, waybar calls it
function toggle_scratchpad()
    local target = shown_scratchpad()
    if not target then
        local oldest = -1
        for _, ws in ipairs(hl.get_workspaces()) do
            if is_scratchpad(ws) then
                local last_used = math.huge -- 0 = most recent
                for _, w in ipairs(hl.get_workspace_windows(ws)) do
                    last_used = math.min(last_used, w.focus_history_id)
                end
                if last_used ~= math.huge and last_used > oldest then
                    target, oldest = ws, last_used
                end
            end
        end
    end
    if not target then return end
    hl.dispatch(hl.dsp.workspace.toggle_special((target.name:gsub("^special:", ""))))
end
hl.bind(mod .. " + x", toggle_scratchpad)

-- Focus and move
local directions = {
    h = "left",
    j = "down",
    k = "up",
    l = "right",
    Left = "left",
    Down = "down",
    Up = "up",
    Right = "right",
}
for key, dir in pairs(directions) do
    hl.bind(mod .. " + " .. key, hl.dsp.focus({ direction = dir }))
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ direction = dir }))
end

-- Workspaces (move without following, like i3)
for _, ws in ipairs({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }) do
    local key = ws % 10
    hl.bind(mod .. " + " .. key, hl.dsp.focus({ workspace = ws }))
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = ws, follow = false }))
end

-- Swap the visible workspaces of two monitors
hl.bind(mod .. " + s", function()
    local mons = hl.get_monitors()
    if #mons < 2 then return end
    hl.dispatch(hl.dsp.workspace.swap_monitors({ monitor1 = mons[1].name, monitor2 = mons[2].name }))
end)

hl.bind(mod .. " + SHIFT + c", hl.dsp.reload_config())

-- Resize mode
local step = 40
hl.bind(mod .. " + r", hl.dsp.submap("resize"))
hl.define_submap("resize", function()
    local opts = { repeating = true }
    local function resize(keys, x, y)
        for _, key in ipairs(keys) do
            hl.bind(key, hl.dsp.window.resize({ x = x, y = y, relative = true }), opts)
        end
    end
    resize({ "h", "Left" }, -step, 0)
    resize({ "l", "Right" }, step, 0)
    resize({ "k", "Up" }, 0, -step)
    resize({ "j", "Down" }, 0, step)
    for _, key in ipairs({ "Return", "Escape", mod .. " + r" }) do
        hl.bind(key, hl.dsp.submap("reset"))
    end
end)

-- Mouse
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

--------------------
---- WINDOW RULES --
--------------------

hl.window_rule({ name = "floating-term", match = { class = "^floating_term$" }, float = true })
hl.window_rule({
    name   = "floating-term-l",
    match  = { class = "^floating_term_l$" },
    float  = true,
    size   = "monitor_w*0.75 monitor_h*0.8",
    center = true,
})
hl.window_rule({ name = "volume-control", match = { title = "^Volume Control$" }, float = true })

hl.window_rule({ name = "steam", match = { class = "^[Ss]team$" }, float = true })
hl.window_rule({ name = "steam-main", match = { class = "^steam$", title = "^Steam$" }, tile = true })

hl.window_rule({ name = "godot-game", match = { class = "^Godot_Engine$" }, float = true })
hl.window_rule({ name = "godot-editor", match = { class = "^Godot_Editor$" }, tile = true })

-- Tearing (no vsync) only for explicitly listed apps; everything else stays vsynced.
-- Only applies while the app is fullscreen and alone on its monitor; turn vsync off in-game too.
hl.window_rule({ name = "allow-tearing", match = { class = "^([Dd][Dd][Nn]et|T_Client)$" }, immediate = true })
hl.window_rule({ name = "satty", match = { class = "^com.gabm.satty$" }, float = true })
hl.window_rule({ name = "eddie-popup", match = { class = "^Eddie$", initial_title = "negative:^AirVPN$" }, float = true }) -- Eddie dialogs float; the main window (opens as "AirVPN") tiles
