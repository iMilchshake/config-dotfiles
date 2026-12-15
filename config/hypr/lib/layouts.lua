-- Named monitor layouts: host-defined or built-in, selected via $XDG_RUNTIME_DIR/hypr-layout

local M = {}

local runtime = os.getenv("XDG_RUNTIME_DIR") or "/tmp"
local selection_file = runtime .. "/hypr-layout"
local state_file = runtime .. "/hypr-layouts.json"

local function read_file(path)
    local f = io.open(path)
    if not f then return nil end
    local text = f:read("a"):match("^%s*(.-)%s*$")
    f:close()
    return text ~= "" and text or nil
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
    local layouts, default_name = default_layouts(host, mons)
    if host.layouts then layouts, default_name = host.layouts, host.default end

    local function available(l)
        for _, m in ipairs(l.monitors) do
            if not connected[m.output] then return false end
        end
        return true
    end
    local selected = find(layouts, read_file(selection_file))
    local default = find(layouts, default_name) or layouts[1]
    return {
        layouts = layouts,
        connected = connected,
        key = table.concat(names, ","),
        available = available,
        selected = selected,
        active = (selected and available(selected)) and selected or default,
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
    local tmp = state_file .. ".tmp"
    local f = io.open(tmp, "w")
    if not f then return end
    f:write(json)
    f:close()
    os.rename(tmp, state_file)
    hl.exec_cmd("~/.config/hypr/scripts/swaync-output.sh")
end

-- Closed lid keeps the internal panel off while another screen stays on
local function disable_internal_if_docked(on)
    local internal, others = {}, false
    for name in pairs(on) do
        if is_internal(name) then internal[#internal + 1] = name else others = true end
    end
    if not others then return end
    for _, name in ipairs(internal) do hl.monitor({ output = name, disabled = true }) end
end

local function apply(s, check_lid)
    local active = s.active
    -- catch-all first so unknown screens just work
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
    -- before the monitors are known: later rules don't move workspaces that already exist
    for output, workspaces in pairs(active.workspaces or {}) do
        for _, ws in ipairs(workspaces) do
            hl.workspace_rule({ workspace = tostring(ws), monitor = output })
        end
    end
    -- --verify-config and early startup have no monitors yet
    if next(s.connected) == nil then return end

    local on, used = {}, {}
    for _, m in ipairs(active.monitors) do
        if s.connected[m.output] then
            hl.monitor(m)
            on[m.output], used[m.output] = true, true
        end
    end
    if s.available(active) then
        for _, l in ipairs(s.layouts) do
            for _, m in ipairs(l.monitors) do
                if m.output and not used[m.output] then -- nil: no secondary connected
                    hl.monitor({ output = m.output, disabled = true })
                    used[m.output] = true
                end
            end
        end
    else
        -- earlier disable rules beat the catch-all, so enable the rest explicitly
        for name, mon in pairs(s.connected) do
            if not used[name] then
                hl.monitor({ output = name, mode = "preferred", position = "auto", scale = external_scale(mon) })
                on[name] = true
            end
        end
    end
    if check_lid and lid_closed() then disable_internal_if_docked(on) end
    publish(s)
end

-- Applies the layout now and on monitor changes; returns a function that re-applies it
function M.setup(host)
    local s = resolve(host)
    local last = s
    apply(s, true)

    -- applying can itself fire events, so only react to real changes
    local function check()
        local now = resolve(host)
        if next(now.connected) == nil or now.key == last.key then return end
        local removed = false
        for name in pairs(last.connected) do
            removed = removed or not now.connected[name]
        end
        last = now
        if removed and now.selected and not now.available(now.selected) then os.remove(selection_file) end
        apply(now, true)
    end

    -- a removed monitor may still be listed while the event fires, so check later
    local pending = false
    local function schedule()
        if pending then return end
        pending = true
        hl.timer(function()
            pending = false
            check()
        end, { timeout = 300, type = "oneshot" })
    end
    hl.on("hyprland.start", check)
    hl.on("monitor.added", schedule)
    hl.on("monitor.removed", schedule)

    -- lid opening must re-enable the panel even if the lid state lags
    return function() apply(resolve(host), false) end
end

-- Lid closed: turn off the internal panel unless it is the only screen
function M.disable_internal()
    local on = {}
    for _, m in ipairs(list_monitors()) do
        if m.enabled then on[m.name] = true end
    end
    disable_internal_if_docked(on)
end

return M
