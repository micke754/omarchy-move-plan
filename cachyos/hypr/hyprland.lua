-- Hyprland on Oberon (PS5, CachyOS image): Omarchy's own modules, loaded from
-- /opt/omarchy, plus what this machine needs. cachyos/omarchy/install.sh puts them
-- there. Omarchy itself can't be installed here: docs/ps5-cachyos-bootstrap.md.
-- Machine-only tweaks go in ~/.config/hypr/local.lua, which bootstrap never touches.

local dir = os.getenv("HOME") .. "/.config/hypr/"
local omarchy = os.getenv("OMARCHY_PATH") or "/opt/omarchy"
hl.env("OMARCHY_PATH", omarchy)

-- --- display ------------------------------------------------------------------
-- The PS5 sends DisplayPort through an HDMI converter chip that blanks on HDR,
-- wide-gamut or 10-bit signals, so stay on 8-bit sRGB. No VRR: the chip can't do
-- it at 144 Hz.
-- oberon-display calls this to try a mode. The saved one comes from its file.
function oberon_monitor(scale, refresh)
  hl.monitor({ output = "DP-1", mode = "2560x1440@" .. refresh, position = "0x0", scale = scale, bitdepth = 8, cm = "srgb", vrr = 0 })
end

local display = { scale = 1, refresh = 144, text = 12 }
local saved = io.open(os.getenv("HOME") .. "/.config/oberon/display")
if saved then
  for line in saved:lines() do
    local key, value = line:match("^(%w+)=([%d.]+)$")
    if display[key] then display[key] = tonumber(value) or display[key] end
  end
  saved:close()
end
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
oberon_monitor(display.scale, display.refresh)

-- --- rescue -------------------------------------------------------------------
-- Hyprland stops at the first error in here, for example when an Omarchy update has
-- moved a file. What was set before that still works, so have a terminal by now.
-- "ps5-session plasma" in it goes back to KDE.
hl.bind("CTRL + ALT + T", hl.dsp.exec_cmd("ghostty"), { description = "Terminal (always works)" })

-- --- Omarchy --------------------------------------------------------------------
-- The same list as default/hypr/omarchy.lua, without its autostart and monitor rules.
dofile(omarchy .. "/default/hypr/bootstrap.lua")
require("default.hypr.helpers")
-- Its app shortcuts expect Omarchy's preinstalled apps. bindings.lua has ours.
omarchy_preinstalled_bindings = false
-- The panel's choices are saved by oberon-display and applied above.
omarchy_monitor_panel_settings = false
for _, module in ipairs({
  "monitor-workspaces",
  "bindings.media", "bindings.clipboard", "bindings.tiling", "bindings.utilities", "bindings.dictation", "bindings.applications",
  "envs", "looknfeel", "qconsole", "input", "windows", "pop", "dictation-backend",
}) do
  require("default.hypr." .. module)
end
-- The colours of the current theme.
require("default.hypr.require_optional").module("omarchy.current.theme.hyprland")

-- --- Oberon ---------------------------------------------------------------------
-- KDE's own Qt theme, so Dolphin and the others use the colours the theme hook sets.
hl.env("QT_QPA_PLATFORMTHEME", "kde")
hl.env("QT_FONT_DPI", tostring(math.floor(96 * display.text / 12 + 0.5)))

hl.config({
  input = {
    kb_layout = "nz",
    kb_variant = "mao", -- US layout plus macrons on Right Alt + vowel
    kb_options = "",
    touchpad = { tap_to_click = false },
  },
})

-- Small tools opened from the menu (see bindings.lua, omarchy/menu.jsonc).
o.window("TUI\\..*", { float = true, center = true, size = { 875, 600 } })
o.window("ps5-hwcon-gui", { float = true, center = true })

-- --- autostart ------------------------------------------------------------------
-- Started here rather than as systemd user services: those hang off
-- graphical-session.target, so they would start inside KDE as well.
hl.on("hyprland.start", function()
  -- Apps started by systemd or D-Bus find Omarchy's commands through this.
  hl.exec_cmd("uwsm finalize OMARCHY_PATH")
  hl.exec_cmd("omarchy-launch-shell")
  hl.exec_cmd("oberon-display start")
  hl.exec_cmd("omarchy-theme-set-gnome")
  hl.exec_cmd("uwsm app -- hypridle")
end)

-- KDE reads the same GTK settings, so don't leave Hyprland's behind.
hl.on("hyprland.shutdown", function()
  os.execute("gsettings reset org.gnome.desktop.interface text-scaling-factor;"
    .. "gsettings set org.gnome.desktop.interface gtk-theme Breeze;"
    .. "gsettings set org.gnome.desktop.interface icon-theme breeze")
end)

dofile(dir .. "bindings.lua")
-- What the menu turns on and off, such as window gaps and workspace layouts.
require("default.hypr.toggles")

local file = io.open(dir .. "local.lua")
if file then
  file:close()
  dofile(dir .. "local.lua")
end
