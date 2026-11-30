-- Static linter for hyprland.lua without a running Hyprland: replaces the `hl`
-- API with a strict mock and checks every call the config makes against
-- lists extracted from the 0.57.0 wiki (scripts/wiki-0.57/*.txt). Binds are
-- printed as JSON for check-keybind-conflicts.py.
-- Usage: lua5.4 scripts/hypr-lint.lua config/hypr/hyprland.lua scripts/wiki-0.57 > binds.json

local cfg_path, wiki = arg[1], arg[2]
local errors, binds = {}, {}
local function err(msg) errors[#errors + 1] = msg end

local function set_from(file)
    local s = {}
    for line in io.lines(wiki .. "/" .. file) do
        if line ~= "" then s[line] = true end
    end
    return s
end
local OPTIONS   = set_from("config-options.txt")
local DSP       = set_from("dispatchers.txt")
local LEAVES    = set_from("animation-leaves.txt")
local WRULE     = set_from("window-rule-keys.txt")
local LRULE     = set_from("layer-rule-keys.txt")
local FLAGS     = set_from("bind-flags.txt")
local GESTURE   = set_from("gesture-keys.txt")

local curves = { default = true }
local current_submap = "default"
local submaps_defined, submaps_used = {}, {}

-- hl.dsp.* tree: every call returns an action descriptor
local function make_dsp(prefix)
    return setmetatable({}, {
        __index = function(_, k)
            local full = prefix .. "." .. k
            if DSP[full] then
                return function(...)
                    local a = { ... }
                    if full == "hl.dsp.submap" then submaps_used[a[1]] = true end
                    return { __dsp = full, args = a }
                end
            end
            -- sub-namespace (window/workspace/group/cursor)
            for name in pairs(DSP) do
                if name:sub(1, #full + 1) == full .. "." then return make_dsp(full) end
            end
            err("unknown dispatcher: " .. full)
            return function() return { __dsp = full } end
        end,
    })
end

local function check_config(tbl, prefix)
    for k, v in pairs(tbl) do
        local key = prefix and (prefix .. "." .. k) or k
        if type(v) == "table" and not OPTIONS[key] then
            -- nested category (general.col, decoration.blur, ...)
            local is_cat = false
            for opt in pairs(OPTIONS) do
                if opt:sub(1, #key + 1) == key .. "." then is_cat = true break end
            end
            if is_cat then check_config(v, key) else err("unknown option: " .. key) end
        elseif not OPTIONS[key] then
            err("unknown option: " .. key)
        end
    end
end

local function describe(action)
    if type(action) == "function" then return "lua-function" end
    if type(action) ~= "table" or not action.__dsp then err("bind without dispatcher") return "?" end
    local parts = { (action.__dsp:gsub("^hl%.dsp%.", "")) }
    local a = action.args and action.args[1]
    if type(a) == "string" then parts[#parts + 1] = a
    elseif type(a) == "table" then
        local keys = {}
        for k in pairs(a) do keys[#keys + 1] = k end
        table.sort(keys)
        for _, k in ipairs(keys) do parts[#parts + 1] = k .. "=" .. tostring(a[k]) end
    end
    return table.concat(parts, " ")
end

local MODS = { SUPER = true, SHIFT = true, CTRL = true, CONTROL = true, ALT = true, MOD1 = true, MOD4 = true }

local api = {
    monitor = function(t) if type(t) ~= "table" or t.output == nil then err("hl.monitor without output") end end,
    env = function(k, v) if type(k) ~= "string" or type(v) ~= "string" then err("hl.env: strings required") end end,
    on = function(ev, fn)
        if type(fn) ~= "function" then err("hl.on without function") end
        fn() -- run the autostart callback in the mock to catch errors
    end,
    exec_cmd = function(cmd) if type(cmd) ~= "string" then err("hl.exec_cmd: string required") end end,
    config = function(t) check_config(t, nil) end,
    curve = function(name, t)
        if t.type ~= "bezier" and t.type ~= "spring" then err("curve " .. name .. ": type bezier|spring") end
        if t.type == "bezier" and (type(t.points) ~= "table" or #t.points ~= 2) then err("curve " .. name .. ": needs 2 points") end
        if t.type == "spring" and not (t.mass and t.stiffness and t.damping) then err("spring " .. name .. ": mass/stiffness/damping") end
        curves[name] = t.type
    end,
    animation = function(t)
        if not LEAVES[t.leaf] then err("unknown animation leaf: " .. tostring(t.leaf)) end
        local cn = t.bezier or t.spring
        if t.enabled ~= false and cn and not curves[cn] then err("animation " .. t.leaf .. ": undeclared curve: " .. cn) end
        if t.bezier and curves[t.bezier] == "spring" then err(t.leaf .. ": spring passed as bezier") end
        if t.spring and curves[t.spring] ~= "spring" then err(t.leaf .. ": bezier passed as spring") end
        if t.speed and (t.speed <= 0) then err(t.leaf .. ": speed > 0") end
    end,
    gesture = function(t)
        for k in pairs(t) do if not GESTURE[k] then err("gesture: unknown field " .. k) end end
    end,
    bind = function(keys, action, flags)
        if type(keys) ~= "string" then err("hl.bind: keys must be a string") return end
        flags = flags or {}
        for k in pairs(flags) do if not FLAGS[k] then err("bind " .. keys .. ": unknown flag " .. k) end end
        local mods, key = {}, nil
        for part in keys:gmatch("[^+]+") do
            part = part:gsub("^%s+", ""):gsub("%s+$", "")
            if MODS[part:upper()] then mods[#mods + 1] = part:upper() else
                if key then err("bind " .. keys .. ": two non-modifier keys") end
                key = part
            end
        end
        binds[#binds + 1] = {
            submap = current_submap, mods = mods, key = key or "(none)",
            action = describe(action), note = flags.description or "",
            locked = flags.locked or false,
        }
        return { unbind = function() end, remove = function() end, set_enabled = function() end }
    end,
    define_submap = function(name, a, b)
        local fn = type(a) == "function" and a or b
        submaps_defined[name] = true
        local prev = current_submap
        current_submap = name
        fn()
        current_submap = prev
    end,
    window_rule = function(t)
        for k, v in pairs(t) do
            if k == "match" then
                for mk in pairs(v) do if not WRULE[mk] then err("window_rule match: unknown field " .. mk) end end
            elseif k ~= "name" and not WRULE[k] then err("window_rule: unknown effect " .. k) end
        end
        return { set_enabled = function() end }
    end,
    layer_rule = function(t)
        for k, v in pairs(t) do
            if k == "match" then
                for mk in pairs(v) do if not LRULE[mk] then err("layer_rule match: unknown field " .. mk) end end
            elseif k ~= "name" and not LRULE[k] then err("layer_rule: unknown effect " .. k) end
        end
        return { set_enabled = function() end }
    end,
    permission = function(bin, kind, mode)
        if not (kind == "screencopy" or kind == "plugin" or kind == "keyboard" or kind == "cursorpos") then err("permission: type " .. tostring(kind)) end
        if not (mode == "allow" or mode == "deny" or mode == "ask") then err("permission: mode " .. tostring(mode)) end
    end,
    dsp = make_dsp("hl.dsp"),
}
hl = setmetatable({}, {
    __index = function(_, k)
        if api[k] then return api[k] end
        err("unknown function hl." .. tostring(k))
        return function() end
    end,
    __newindex = function() err("writing to hl is not allowed") end,
})

local chunk, lerr = loadfile(cfg_path)
if not chunk then io.stderr:write("SYNTAX: " .. lerr .. "\n") os.exit(2) end
local ok, rerr = pcall(chunk)
if not ok then err("runtime error: " .. tostring(rerr)) end

for name in pairs(submaps_used) do
    if name ~= "reset" and not submaps_defined[name] then err("submap not defined: " .. name) end
end
for name in pairs(submaps_defined) do
    local has_exit = false
    for _, b in ipairs(binds) do
        if b.submap == name and b.action:match("^submap reset") then has_exit = true end
    end
    if not has_exit then err("submap " .. name .. " has no exit (submap reset)") end
end

-- JSON output (minimal serializer)
local function q(s) return '"' .. tostring(s):gsub('\\', '\\\\'):gsub('"', '\\"') .. '"' end
local out = {}
for _, b in ipairs(binds) do
    local m = {}
    for _, x in ipairs(b.mods) do m[#m + 1] = q(x) end
    out[#out + 1] = string.format('{"submap":%s,"mods":[%s],"key":%s,"action":%s,"note":%s}',
        q(b.submap), table.concat(m, ","), q(b.key), q(b.action), q(b.note))
end
print("[" .. table.concat(out, ",\n") .. "]")

if #errors > 0 then
    for _, e in ipairs(errors) do io.stderr:write("ERROR: " .. e .. "\n") end
    io.stderr:write(string.format("hypr-lint: FAIL (%d errors)\n", #errors))
    os.exit(1)
end
io.stderr:write(string.format("hypr-lint: PASS (%d binds; every option/dispatcher/rule exists in the 0.57.0 wiki)\n", #binds))
