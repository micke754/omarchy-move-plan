-- Hyprland on Oberon (PS5, CachyOS image), modelled on stock Omarchy.
-- Omarchy itself can't be installed here: docs/ps5-cachyos-bootstrap.md.
-- Machine-only tweaks go in ~/.config/hypr/local.lua, which bootstrap never touches.

local dir = os.getenv("HOME") .. "/.config/hypr/"

-- --- display ------------------------------------------------------------------
-- The PS5 sends DisplayPort through an HDMI converter chip that blanks on HDR,
-- wide-gamut or 10-bit signals, so stay on 8-bit sRGB. No VRR: the chip can't do
-- it at 144 Hz.
-- oberon-display calls this to try a mode. The saved one comes from its file.
function oberon_monitor(scale, refresh)
  hl.monitor({ output = "DP-1", mode = "2560x1440@" .. refresh, position = "0x0", scale = scale, bitdepth = 8, cm = "srgb", vrr = 0 })
end

local display = { scale = 1, refresh = 144, text = 13 }
local saved = io.open(os.getenv("HOME") .. "/.config/oberon/display")
if saved then
  for line in saved:lines() do
    local key, value = line:match("^(%w+)=([%d.]+)$")
    if display[key] then display[key] = tonumber(value) or display[key] end
  end
  saved:close()
end
oberon_monitor(display.scale, display.refresh)
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

-- --- environment --------------------------------------------------------------
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("GDK_BACKEND", "wayland,x11,*")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "kde")
hl.env("QT_FONT_DPI", tostring(math.floor(96 * display.text / 13 + 0.5)))
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "wayland")

-- --- look (Omarchy's gaps, borders and animations; Catppuccin Mocha) ------------
hl.config({
  general = {
    gaps_in = 5,
    gaps_out = 10,
    border_size = 2,
    col = { active_border = "rgb(89b4fa)", inactive_border = "rgba(585b70aa)" },
    resize_on_border = true,
    allow_tearing = false,
    layout = "dwindle",
  },
  decoration = { rounding = 0, shadow = { enabled = false }, blur = { enabled = false } },
  group = {
    col = { border_active = "rgb(89b4fa)", border_inactive = "rgba(585b70aa)" },
    groupbar = { font_family = "JetBrainsMono Nerd Font", font_size = 12, height = 22, col = { active = "rgb(313244)", inactive = "rgb(181825)" } },
  },
  dwindle = { preserve_split = true, force_split = 2 },
  misc = {
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    background_color = "rgb(1e1e2e)",
    focus_on_activate = true,
    key_press_enables_dpms = true,
    mouse_move_enables_dpms = true,
    allow_session_lock_restore = true,
  },
  cursor = { hide_on_key_press = true, warp_on_change_workspace = 1 },
  render = { cm_auto_hdr = 0 },
  binds = { hide_special_on_workspace_change = true },
  xwayland = { force_zero_scaling = true },
  ecosystem = { no_update_news = true, no_donation_nag = true },
  input = {
    kb_layout = "nz",
    kb_variant = "mao", -- US layout plus macrons on Right Alt + vowel
    follow_mouse = 1,
    repeat_rate = 40,
    repeat_delay = 250,
    numlock_by_default = true,
    touchpad = { natural_scroll = false, tap_to_click = false, clickfinger_behavior = true },
  },
})

hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1.0 } } })
hl.animation({ leaf = "windows", enabled = true, speed = 3.03, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 3.28, bezier = "easeOutQuint", style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.19, bezier = "linear", style = "popin 87%" })
hl.animation({ leaf = "fade", enabled = true, speed = 1.38, bezier = "almostLinear" })
hl.animation({ leaf = "layers", enabled = true, speed = 1.43, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspaces", enabled = false })

-- --- windows --------------------------------------------------------------------
hl.window_rule({ match = { class = ".*" }, suppress_event = "maximize" })
hl.window_rule({ match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false }, no_focus = true })
-- Small tools opened from the bar and menus (see bindings.lua, waybar/config.jsonc).
hl.window_rule({ match = { class = "TUI\\.float" }, float = true, center = true, size = { 875, 600 } })
hl.window_rule({ match = { class = "(xdg-desktop-portal-gtk|org\\.kde\\.polkit.*|hyprpolkitagent|ps5-hwcon-gui)" }, float = true, center = true })
hl.window_rule({ match = { title = "(Picture.?in.?[Pp]icture)" }, float = true, pin = true, size = { 600, 338 }, keep_aspect_ratio = true, move = { "(monitor_w-window_w-40)", "(monitor_h*0.04)" } })

-- --- autostart ------------------------------------------------------------------
-- Started here rather than as systemd user services: those hang off
-- graphical-session.target, so they would start inside KDE as well.
local wallpaper = "/usr/share/hypr/wall2.png"
local own_wallpaper = io.open(dir .. "background")
if own_wallpaper then
  own_wallpaper:close()
  wallpaper = dir .. "background"
end

hl.on("hyprland.start", function()
  hl.exec_cmd("gsettings set org.gnome.desktop.interface color-scheme prefer-dark")
  hl.exec_cmd("oberon-display start")
  for _, command in ipairs({
    "waybar",
    "mako",
    "hypridle",
    "swayosd-server",
    "/usr/lib/hyprpolkitagent/hyprpolkitagent",
    "swaybg -m fill -i " .. wallpaper,
    "wl-paste --type text --watch cliphist store",
    "wl-paste --type image --watch cliphist store",
  }) do
    hl.exec_cmd("uwsm app -- " .. command)
  end
end)

-- KDE reads the same GTK setting, so don't leave Hyprland's text size behind.
hl.on("hyprland.shutdown", function()
  os.execute("gsettings reset org.gnome.desktop.interface text-scaling-factor")
end)

dofile(dir .. "bindings.lua")

local file = io.open(dir .. "local.lua")
if file then
  file:close()
  dofile(dir .. "local.lua")
end
