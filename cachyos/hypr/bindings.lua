-- Omarchy's key bindings, with standalone tools in place of omarchy-* commands.
-- Super+K lists them all and runs the one you pick. The two personal overrides from omarchy/hypr/bindings.lua
-- (Super+Shift+S, Super+Ctrl+Left/Right) are included.

local d = hl.dsp

-- Actions by description, for the Super+K menu. Bindings that share a description
-- must do the same thing.
local actions = {}
function oberon_run(description)
  local action = actions[description]
  if type(action) == "function" then action() else hl.dispatch(action) end
end

local function bind(keys, description, action, options)
  options = options or {}
  options.description = description
  if type(action) == "string" then action = d.exec_cmd(action) end
  actions[description] = action
  hl.bind(keys, action, options)
end

local function app(command) return "uwsm app -- " .. command end
local function tui(command) return app("oberon-once TUI." .. command .. " ghostty --class=TUI." .. command .. " -e " .. command) end

-- --- apps -----------------------------------------------------------------------
bind("SUPER + RETURN", "Terminal", app("ghostty"))
bind("SUPER + SHIFT + RETURN", "Browser", app("zen-browser"))
bind("SUPER + SHIFT + B", "Browser", app("zen-browser"))
bind("SUPER + SHIFT + ALT + B", "Browser (private)", app("zen-browser --private-window"))
bind("SUPER + SHIFT + F", "File manager", app("dolphin --new-window"))
bind("SUPER + SHIFT + N", "Editor", app("ghostty -e helix"))
bind("SUPER + SHIFT + T", "Activity", tui("btop"))

bind("SUPER + ALT + RETURN", "Tmux", app("ghostty -e tmux new-session -A -s main"))
bind("SUPER + SHIFT + M", "Music", app("ghostty -e ncspot"))
bind("SUPER + CTRL + E", "Emojis", app("plasma-emojier"))

-- Omarchy opens these as web apps; here they are browser windows.
for key, site in pairs({
  ["SUPER + SHIFT + A"] = { "ChatGPT", "https://chatgpt.com" },
  ["SUPER + SHIFT + Y"] = { "YouTube", "https://youtube.com/" },
  ["SUPER + SHIFT + X"] = { "X", "https://x.com/" },
  ["SUPER + SHIFT + P"] = { "Google Photos", "https://photos.google.com/" },
  ["SUPER + SHIFT + ALT + G"] = { "WhatsApp", "https://web.whatsapp.com/" },
  ["SUPER + SHIFT + CTRL + G"] = { "Google Messages", "https://messages.google.com/web/conversations" },
}) do
  bind(key, site[1], app("zen-browser --new-window " .. site[2]))
end

-- --- menus ----------------------------------------------------------------------
bind("SUPER + SPACE", "Launch apps", "oberon-menu apps")
bind("SUPER + ALT + SPACE", "Launch apps", "oberon-menu apps")
bind("SUPER + ESCAPE", "System menu", "oberon-menu system")
bind("SUPER + K", "Keybindings", "oberon-menu keys")
bind("SUPER + CTRL + V", "Clipboard manager", "oberon-menu clipboard")
bind("SUPER + CTRL + A", "Audio", tui("wiremix"))
bind("SUPER + CTRL + B", "Bluetooth", tui("bluetui"))
bind("SUPER + CTRL + N", "Network", tui("nmtui"))
bind("SUPER + CTRL + D", "Display", "oberon-display")
bind("SUPER + CTRL + H", "PS5 hardware control", app("oberon-once ps5-hwcon-gui ps5-hwcon-gui"))
bind("SUPER + CTRL + L", "Lock system", "loginctl lock-session")
bind("SUPER + CTRL + I", "Toggle locking on idle", "oberon-menu idle")
bind("SUPER + SHIFT + SPACE", "Toggle top bar", "pkill -USR1 -x waybar")
bind("SUPER + CTRL + Z", "Zoom in", function()
  hl.config({ cursor = { zoom_factor = (hl.get_config("cursor.zoom_factor") or 1) + 1 } })
end)
bind("SUPER + CTRL + ALT + Z", "Reset zoom", function() hl.config({ cursor = { zoom_factor = 1 } }) end)

-- A click outside an open menu closes it. The click still reaches what is under it.
bind("mouse:272", "", function()
  local menu = hl.get_layers({ namespace = "launcher" })[1]
  local cursor = hl.get_cursor_pos()
  if not menu or not cursor then return end
  local inside = cursor.x >= menu.x and cursor.x < menu.x + menu.w
    and cursor.y >= menu.y and cursor.y < menu.y + menu.h
  if not inside then hl.exec_cmd("oberon-menu dismiss") end
end, { non_consuming = true })

-- --- capture --------------------------------------------------------------------
bind("SUPER + SHIFT + S", "Screenshot region", "oberon-menu screenshot region")
bind("PRINT", "Screenshot region", "oberon-menu screenshot region")
bind("SHIFT + PRINT", "Screenshot screen", "oberon-menu screenshot screen")
bind("SUPER + PRINT", "Color picker", "pkill hyprpicker || hyprpicker -a")

-- --- notifications ---------------------------------------------------------------
bind("SUPER + comma", "Dismiss last notification", "makoctl dismiss")
bind("SUPER + SHIFT + comma", "Dismiss all notifications", "makoctl dismiss --all")
bind("SUPER + SHIFT + ALT + comma", "Restore last notification", "makoctl restore")
bind("SUPER + CTRL + ALT + comma", "Toggle silencing notifications", "makoctl mode -t do-not-disturb")

-- --- windows ----------------------------------------------------------------------
bind("SUPER + W", "Close window", d.window.close())
bind("SUPER + Q", "Close window", d.window.close())
bind("SUPER + J", "Toggle window split", d.layout("togglesplit"))
bind("SUPER + T", "Toggle window floating/tiling", d.window.float({ action = "toggle" }))
bind("SUPER + F", "Full screen", d.window.fullscreen({ mode = "fullscreen" }))
bind("SUPER + ALT + F", "Full width", d.window.fullscreen({ mode = "maximized" }))

bind("SUPER + CTRL + F", "Tiled full screen", function()
  local window = hl.get_active_window()
  if not window then return end
  hl.dispatch(d.window.fullscreen_state({ internal = 0, client = window.fullscreen_client == 2 and 0 or 2 }))
end)
bind("SUPER + O", "Pop window out (float & pin)", function()
  local window = hl.get_active_window()
  if not window then return end
  if window.pinned then
    hl.dispatch(d.window.pin())
    hl.dispatch(d.window.float({ action = "toggle" }))
  else
    hl.dispatch(d.window.float({ action = "enable" }))
    hl.dispatch(d.window.resize({ x = 1300, y = 900 }))
    hl.dispatch(d.window.center())
    hl.dispatch(d.window.pin())
  end
end)
bind("CTRL + ALT + DELETE", "Close all windows", function()
  for _, window in ipairs(hl.get_windows()) do
    hl.dispatch(d.window.close({ window = "address:" .. window.address }))
  end
end)

for key, side in pairs({ LEFT = "left", RIGHT = "right", UP = "up", DOWN = "down" }) do
  local dir = side:sub(1, 1)
  bind("SUPER + " .. key, "Focus " .. side .. " window", d.focus({ direction = dir }))
  bind("SUPER + SHIFT + " .. key, "Swap window " .. side, d.window.swap({ direction = dir }))
  bind("SUPER + ALT + " .. key, "Move window to group " .. side, d.window.move({ into_group = dir }))
end

bind("ALT + TAB", "Next window", d.window.cycle_next())
bind("ALT + TAB", "Raise window", d.window.bring_to_top())
bind("ALT + SHIFT + TAB", "Previous window", d.window.cycle_next({ next = false }))

-- code:20 and code:21 are - and =.
bind("SUPER + code:20", "Resize left", d.window.resize({ x = -100, y = 0, relative = true }))
bind("SUPER + code:21", "Resize right", d.window.resize({ x = 100, y = 0, relative = true }))
bind("SUPER + SHIFT + code:20", "Resize up", d.window.resize({ x = 0, y = -100, relative = true }))
bind("SUPER + SHIFT + code:21", "Resize down", d.window.resize({ x = 0, y = 100, relative = true }))
bind("SUPER + mouse:272", "Move window", d.window.drag(), { mouse = true })
bind("SUPER + mouse:273", "Resize window", d.window.resize(), { mouse = true })

bind("SUPER + G", "Toggle window grouping", d.group.toggle())
bind("SUPER + ALT + G", "Move window out of group", d.window.move({ out_of_group = true }))
bind("SUPER + ALT + TAB", "Next window in group", d.group.next())
bind("SUPER + ALT + SHIFT + TAB", "Previous window in group", d.group.prev())

bind("SUPER + ALT + mouse_down", "Next window in group", d.group.next())
bind("SUPER + ALT + mouse_up", "Previous window in group", d.group.prev())
for n = 1, 5 do
  bind("SUPER + ALT + code:" .. (n + 9), "Switch to group window " .. n, d.group.active({ index = n }))
end

-- --- workspaces ---------------------------------------------------------------------
for n = 1, 10 do
  local key = "code:" .. (n + 9)
  bind("SUPER + " .. key, "Workspace " .. n, d.focus({ workspace = tostring(n) }))
  bind("SUPER + SHIFT + " .. key, "Move window to workspace " .. n, d.window.move({ workspace = tostring(n) }))
  bind("SUPER + SHIFT + ALT + " .. key, "Move window silently to workspace " .. n, d.window.move({ workspace = tostring(n), follow = false }))
end
bind("SUPER + TAB", "Next workspace", d.focus({ workspace = "m+1" }))
bind("SUPER + SHIFT + TAB", "Previous workspace", d.focus({ workspace = "m-1" }))
bind("SUPER + CTRL + RIGHT", "Next workspace", d.focus({ workspace = "m+1" }))
bind("SUPER + CTRL + LEFT", "Previous workspace", d.focus({ workspace = "m-1" }))
bind("SUPER + CTRL + TAB", "Former workspace", d.focus({ workspace = "previous_per_monitor" }))
bind("SUPER + mouse_down", "Next workspace", d.focus({ workspace = "m+1" }))
bind("SUPER + mouse_up", "Previous workspace", d.focus({ workspace = "m-1" }))
bind("SUPER + S", "Toggle scratchpad", d.workspace.toggle_special("scratchpad"))
bind("SUPER + ALT + S", "Move window to scratchpad", d.window.move({ workspace = "special:scratchpad", follow = false }))

-- --- universal copy and paste ----------------------------------------------------------
-- Super+C/V/X work everywhere; terminals get Ctrl+Shift. Key down and up are sent
-- separately because send_shortcut can leave the key stuck (Hyprland #14099).
local function send(mods, key)
  hl.dispatch(d.send_key_state({ mods = mods, key = key, state = "down" }))
  hl.timer(function()
    hl.dispatch(d.send_key_state({ mods = mods, key = key, state = "up" }))
  end, { timeout = 50, type = "oneshot" })
end

local function clipboard(key)
  return function()
    local window = hl.get_active_window()
    local class = window and window.class or ""
    local terminal = class:find("ghostty") or class:find("konsole") or class:find("^TUI%.")
    send(terminal and "CTRL SHIFT" or "CTRL", key)
  end
end

bind("SUPER + C", "Universal copy", clipboard("C"))
bind("SUPER + V", "Universal paste", clipboard("V"))
bind("SUPER + X", "Universal cut", function() send("CTRL", "X") end)
bind("SUPER + A", "Select all", function() send("CTRL", "A") end)

-- --- media keys --------------------------------------------------------------------------
local held = { locked = true, repeating = true }
bind("XF86AudioRaiseVolume", "Volume up", "swayosd-client --output-volume raise", held)
bind("XF86AudioLowerVolume", "Volume down", "swayosd-client --output-volume lower", held)
bind("ALT + XF86AudioRaiseVolume", "Volume up precise", "swayosd-client --output-volume +1", held)
bind("ALT + XF86AudioLowerVolume", "Volume down precise", "swayosd-client --output-volume -1", held)
bind("XF86AudioMute", "Mute", "swayosd-client --output-volume mute-toggle", { locked = true })
bind("XF86AudioMicMute", "Mute microphone", "swayosd-client --input-volume mute-toggle", { locked = true })
bind("XF86AudioPlay", "Play or pause", "playerctl play-pause", { locked = true })
bind("XF86AudioPause", "Play or pause", "playerctl play-pause", { locked = true })
bind("XF86AudioNext", "Next track", "playerctl next", { locked = true })
bind("XF86AudioPrev", "Previous track", "playerctl previous", { locked = true })
