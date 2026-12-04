-- Mock harness: load Omarchy's default binding files, then your
-- ~/.config/hypr/bindings.lua, against a fake `hl`, and report:
--   * Omarchy defaults your file replaces
--   * chords that end up with two bindings (both would fire in Hyprland)
--   * what each of your bindings runs
--
--   lua check.lua <omarchy-checkout> <dir-with-bindings.lua>
-- Rerun after big Omarchy updates to catch new defaults on keys you've taken.

local OMARCHY, MINE = arg[1], arg[2]
local binds, displaced = {}, {}
local source = "?"

local function norm(keys)
  local parts = {}
  for p in keys:gmatch("[^+]+") do parts[#parts + 1] = p:gsub("^%s+", ""):gsub("%s+$", "") end
  local key = table.remove(parts)
  local mods = {}
  for _, m in ipairs(parts) do mods[#mods + 1] = m:upper() end
  table.sort(mods)
  mods[#mods + 1] = key:lower()
  return table.concat(mods, "+")
end

local function stub(name)
  return setmetatable({}, {
    __index = function(_, k) return stub(name .. "." .. k) end,
    __call = function() return { dsp = name } end,
  })
end

hl = setmetatable({
  dsp = stub("dsp"),
  bind = function(keys, dispatcher, opts)
    local k = norm(keys)
    binds[k] = binds[k] or {}
    table.insert(binds[k], { run = dispatcher, desc = opts and opts.description or "", src = source, keys = keys })
  end,
  unbind = function(keys)
    for _, b in ipairs(binds[norm(keys)] or {}) do
      if b.src ~= "mine" then table.insert(displaced, b) end
    end
    binds[norm(keys)] = nil
  end,
  get_config = function() return nil end,
  on = function() end,
}, { __index = function(_, k) return stub("hl." .. k) end })

local function describe(d)
  if type(d) == "table" then
    if d.dsp then return "<" .. d.dsp .. ">" end
    local k, v = next(d)
    return "{" .. tostring(k) .. "=" .. tostring(v) .. "}"
  end
  return tostring(d)
end

o = {
  workspaces = setmetatable({}, { __index = function(_, k) return function() return { dsp = "workspaces." .. k } end end }),
  window = function() end,
  preinstalled_bindings_enabled = function() return true end,
  region = function() return "global" end,
  cmd_present = function() return true end,
  cmd_missing = function() return false end,
  tiny = function() return false end,
  launch_terminal = function() return function() end end,
  bind_commands = {}, bind_expressions = {},
}
function o.bind(keys, description, dispatcher, options)
  local opts = options or {}
  opts.description = description
  hl.bind(keys, describe(dispatcher), opts)
end
function o.rebind(keys, d, disp, opts) hl.unbind(keys); o.bind(keys, d, disp, opts) end
function o.bind_toggle(keys, d, t, opts) o.bind(keys, d, "omarchy-toggle-" .. t, opts) end
function o.bind_hold(keys, d) o.bind(keys, d, "hold") end

package.preload["default.hypr.keyboard"] = function()
  return { key = function(k) return k:lower() end, altgr = function() return true end, jis = function() return false end, selected = function() return {} end }
end
package.preload["default.hypr.require_optional"] = function()
  return { module = function(name)
    source = "omarchy:" .. name:match("[^.]+$")
    dofile(OMARCHY .. "/" .. name:gsub("%.", "/") .. ".lua")
  end }
end
package.preload["default.hypr.paths"] = function() return { omarchy_path = OMARCHY, config_home = "/tmp", home = "/tmp" } end

for _, f in ipairs({ "clipboard", "tiling", "applications", "utilities", "media", "dictation", "input-method" }) do
  source = "omarchy:" .. f
  local ok, err = pcall(dofile, OMARCHY .. "/default/hypr/bindings/" .. f .. ".lua")
  if not ok then print("WARN loading " .. f .. ": " .. tostring(err)) end
end

source = "mine"
dofile(MINE .. "/bindings.lua")

print("== Omarchy defaults replaced by your bindings.lua (" .. #displaced .. ")")
for _, d in ipairs(displaced) do print(string.format("  %-24s %s (%s)", d.keys, d.desc, d.src)) end

print("\n== Your bindings")
for _, list in pairs(binds) do
  for _, b in ipairs(list) do
    if b.src == "mine" then print(string.format("  %-24s %-20s -> %s", b.keys, b.desc, b.run)) end
  end
end

print("\n== Chords with more than one binding (Omarchy's two Alt+Tab ones are intentional)")
for k, list in pairs(binds) do
  if #list > 1 then
    local s = {}
    for _, b in ipairs(list) do s[#s + 1] = b.src .. ":" .. b.desc end
    print("  " .. k .. "  ->  " .. table.concat(s, " | "))
  end
end
