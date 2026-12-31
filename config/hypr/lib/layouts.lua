-- Named monitor layouts: host-defined or built-in, selected via $XDG_RUNTIME_DIR/hypr-layout
-- Automatic hosts (no host.layouts, laptop with at most one external screen):
--   lid closed, other screens connected    -> those screens only (without any, logind suspends)
--   one screen left                        -> that screen only
--   lid opened or screen (dis)connected    -> last used multi-screen layout, if possible
-- Static hosts (host.layouts): selection or default; a selection that became unavailable is dropped
-- on screen changes, the lid is ignored.
-- Events run sync(), repeated after a few delays; it reloads only if the screens or layout changed

local M = {}

local runtime = os.getenv("XDG_RUNTIME_DIR") or "/tmp"
local selection_file = runtime .. "/hypr-layout"
local multi_file = runtime .. "/hypr-layout-multi" -- last used layout with several screens
local state_file = runtime .. "/hypr-layouts.json"

local function read_file(path)
    local f = io.open(path)
    if not f then return nil end
    local text = f:read("a"):match("^%s*(.-)%s*$")
    f:close()
    return text ~= "" and text or nil
end

local function write_file(path, text)
    local tmp = path .. ".tmp"
    local f = io.open(tmp, "w")
    if not f then return end
    f:write(text)
    f:close()
    os.rename(tmp, path)
end

local function find(layouts, name)
    for _, l in ipairs(layouts) do
        if l.name == name then return l end
    end
end

local function is_internal(name)
    return name:match("^eDP") or name:match("^LVDS") or name:match("^DSI")
end

-- Includes disabled outputs, without Hyprland's placeholder output
local function list_monitors()
    local mons = {}
    for _, m in ipairs(hl.get_monitors({ all = true })) do
        if m.name ~= "FALLBACK" then mons[#mons + 1] = m end
    end
    return mons
end

local function lid_closed()
    for _, name in ipairs({ "LID", "LID0" }) do
        local state = read_file("/proc/acpi/button/lid/" .. name .. "/state")
        if state then return state:find("closed") ~= nil end
    end
    return false
end

local function esc(s)
    return (s:gsub('[%c"\\]', function(c) return ("\\u%04x"):format(c:byte()) end))
end

function M.load_host(dir)
    local name = os.getenv("DOTFILES_HOST")
    if not name or name == "" then name = read_file("/etc/hostname") end
    local path = dir .. (name or "") .. ".lua"
    local f = io.open(path)
    if not f then return {} end
    f:close()
    return dofile(path)
end

-- some TVs report a placeholder 160x90 mm size, which breaks "auto" scale
local function external_scale(m)
    return (m and m.physical_width == 160 and m.physical_height == 90) and 1 or "auto"
end

local function default_layouts(host, mons)
    local main, secondary
    for _, m in ipairs(mons) do
        if is_internal(m.name) then main = main or m end
    end
    main = main or mons[1]
    for _, m in ipairs(mons) do
        if m ~= main then secondary = secondary or m end
    end
    local main_name, secondary_name = main and main.name, secondary and secondary.name
    -- a nil output makes the layout unavailable
    local function main_mon()
        local scale = (main_name and is_internal(main_name)) and (host.scale or "auto") or external_scale(main)
        return { output = main_name, mode = "preferred", position = "0x0", scale = scale }
    end
    local function second(position, mirror)
        return { output = secondary_name, mode = "preferred", position = position, scale = external_scale(secondary), mirror = mirror }
    end
    return {
        { name = "Main only", icon = "main", main = main_name or "", monitors = { main_mon() } },
        { name = "Mirror", icon = "mirror", main = main_name or "", monitors = { main_mon(), second("auto", main_name) } },
        { name = "Secondary only", icon = "secondary", main = secondary_name or "", monitors = { second("0x0") } },
        { name = "Extend left", icon = "extend-left", main = main_name or "", monitors = { main_mon(), second("auto-left") } },
        { name = "Extend up", icon = "extend-up", main = main_name or "", monitors = { main_mon(), second("auto-center-up") } },
        { name = "Extend right", icon = "extend-right", main = main_name or "", monitors = { main_mon(), second("auto-right") } },
    }, "Extend right"
end

local function resolve(host)
    local mons = list_monitors()
    local connected, names = {}, {}
    for _, m in ipairs(mons) do
        connected[m.name] = m
        names[#names + 1] = m.name
    end
    table.sort(names)
    local automatic = not host.layouts
    local layouts, default_name = default_layouts(host, mons)
    if not automatic then layouts, default_name = host.layouts, host.default end

    local function available(l)
        for _, m in ipairs(l.monitors) do
            if not connected[m.output] then return false end
        end
        return true
    end
    -- the available layout that uses exactly these screens
    local function exactly(wanted)
        for _, l in ipairs(layouts) do
            local match = available(l) and #l.monitors == #wanted
            for _, name in ipairs(wanted) do
                local used = false
                for _, m in ipairs(l.monitors) do used = used or m.output == name end
                match = match and used
            end
            if match then return l end
        end
    end

    local externals = {}
    for _, name in ipairs(names) do
        if not is_internal(name) then externals[#externals + 1] = name end
    end
    local docked = automatic and #externals > 0 and #externals < #names and lid_closed()

    local selected = find(layouts, read_file(selection_file))
    if selected and not available(selected) then selected = nil end
    local default = find(layouts, default_name) or layouts[1]
    local forced = automatic and ((docked and exactly(externals)) or (#names == 1 and exactly(names)))
    return {
        automatic = automatic,
        layouts = layouts,
        connected = connected,
        key = table.concat(names, ","),
        available = available,
        selected = selected,
        active = forced or selected or default,
    }
end

local function publish(s)
    local items = {}
    for _, l in ipairs(s.layouts) do
        items[#items + 1] = ('{"name":"%s","icon":"%s","available":%s}')
            :format(esc(l.name), esc(l.icon or ""), tostring(s.available(l)))
    end
    local json = ('{"active":"%s","main":"%s","layouts":[%s]}')
        :format(esc(s.active.name), esc(s.active.main or ""), table.concat(items, ","))
    write_file(state_file, json)
    hl.exec_cmd("~/.config/hypr/scripts/swaync-output.sh")
end

local function mirrors(layout, output)
    for _, m in ipairs(layout.monitors) do
        if m.output == output and m.mirror then return true end
    end
    return false
end

-- Programs never see a screen that went from mirror to normal (Hyprland 0.57), so waybar and the
-- wallpaper stay away from it. Returns the old mirror layout and output, if a screen is leaving one
local function leaving_mirror(s)
    for name, mon in pairs(s.connected) do
        if mon.is_mirror and not mirrors(s.active, name) then
            for _, l in ipairs(s.layouts) do
                if s.available(l) and mirrors(l, name) then return l, name end
            end
        end
    end
end

-- Sets the monitor rules of a layout; the output `off` is disabled
local function set_rules(s, layout, off)
    local used = {}
    for _, m in ipairs(layout.monitors) do
        if s.connected[m.output] then
            local rule = { output = m.output, disabled = true }
            if m.output ~= off then
                rule = { disabled = false } -- an earlier disable (closed lid) sticks unless cleared
                for k, v in pairs(m) do rule[k] = v end
            end
            hl.monitor(rule)
            used[m.output] = true
        end
    end
    if s.available(layout) then
        for _, l in ipairs(s.layouts) do
            for _, m in ipairs(l.monitors) do
                -- connected only: a screen disabled before it appears never fires monitor.added
                if m.output and s.connected[m.output] and not used[m.output] then
                    hl.monitor({ output = m.output, disabled = true })
                    used[m.output] = true
                end
            end
        end
    else
        -- earlier disable rules beat the catch-all, so enable the rest explicitly
        for name, mon in pairs(s.connected) do
            if not used[name] then
                hl.monitor({ output = name, mode = "preferred", position = "auto", scale = external_scale(mon), disabled = false })
            end
        end
    end
end

-- `released`: the mirrored screen was already turned off, so don't do that again
local function apply(host, s, released)
    -- catch-all first so unknown screens just work
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
    -- before the monitors are known: later rules don't move workspaces that already exist
    for output, workspaces in pairs(s.active.workspaces or {}) do
        for _, ws in ipairs(workspaces) do
            hl.workspace_rule({ workspace = tostring(ws), monitor = output })
        end
    end
    -- --verify-config and early startup have no monitors yet
    if next(s.connected) == nil then return end
    local old, output
    if not released then old, output = leaving_mirror(s) end
    if old then
        set_rules(s, old, output)
        hl.timer(function() apply(host, resolve(host), true) end, { timeout = 150, type = "oneshot" })
        return
    end
    set_rules(s, s.active)
    publish(s)
end

-- Delays after an event for rechecking: a removed monitor may still be listed, the lid state may lag
local RECHECK_DELAYS = { 300, 1000, 3000, 7000 }

local function snapshot(s)
    return { key = s.key, active = s.active.name }
end

local function select_multi()
    local name = read_file(multi_file)
    if name then write_file(selection_file, name) else os.remove(selection_file) end
end

-- Applies the layout now and on lid and monitor changes; returns the lid switch handlers
function M.setup(host)
    local now = resolve(host)
    if now.automatic and now.selected and #now.selected.monitors > 1 then write_file(multi_file, now.selected.name) end
    apply(host, now)
    local applied = snapshot(now) -- what this Lua state applied; a reload starts a new one

    local function reselect(s)
        if s.automatic then
            select_multi()
        elseif not s.selected then
            os.remove(selection_file)
        end
    end

    local function sync()
        local s = resolve(host)
        if next(s.connected) == nil then return end
        if applied.key == "" then
            applied = snapshot(s)
            return apply(host, s)
        end
        if s.key ~= applied.key then
            reselect(s)
            s = resolve(host)
        end
        if s.key ~= applied.key or s.active.name ~= applied.active then
            hl.dispatch(hl.dsp.reload_config())
        end
    end

    -- a newer series makes the timers of older ones do nothing
    local generation = 0
    local function start_series()
        generation = generation + 1
        local mine = generation
        for _, delay in ipairs(RECHECK_DELAYS) do
            hl.timer(function()
                if mine == generation then sync() end
            end, { timeout = delay, type = "oneshot" })
        end
    end

    local function on_event(prepare)
        return function()
            if prepare then prepare() end
            sync()
            start_series()
        end
    end

    -- a reload drops running timers
    if next(now.connected) ~= nil then start_series() end
    hl.on("hyprland.start", on_event())
    hl.on("monitor.added", start_series)
    hl.on("monitor.removed", start_series)

    if not now.automatic then
        return { closed = function() end, opened = function() end }
    end
    return {
        closed = on_event(),
        opened = on_event(select_multi),
    }
end

return M
