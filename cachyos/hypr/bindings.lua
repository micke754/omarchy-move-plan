-- Oberon's keys on top of Omarchy's own, which hyprland.lua loads first. Super+K lists
-- them all and runs the one you pick.

local function app(command) return "uwsm-app -- " .. command end

-- --- the same personal keys as on the MacBook (omarchy/hypr/bindings.lua) --------------
o.rebind("SUPER + SHIFT + S", "Screenshot", "omarchy-capture-screenshot")
o.rebind("SUPER + CTRL + LEFT", "Previous workspace", hl.dsp.focus({ workspace = "m-1" }))
o.rebind("SUPER + CTRL + RIGHT", "Next workspace", hl.dsp.focus({ workspace = "m+1" }))

-- --- apps -------------------------------------------------------------------------------
o.bind("SUPER + ALT + RETURN", "Tmux", app("ghostty -e tmux new-session -A -s main"))
o.bind("SUPER + SHIFT + M", "Music", app("ghostty -e ncspot"))
o.rebind("SUPER + CTRL + H", "PS5 hardware control", app("oberon-once ps5-hwcon-gui ps5-hwcon-gui"))

-- Omarchy opens these as web apps; here they are browser windows.
for key, site in pairs({
  ["SUPER + SHIFT + A"] = { "ChatGPT", "https://chatgpt.com" },
  ["SUPER + SHIFT + Y"] = { "YouTube", "https://youtube.com/" },
  ["SUPER + SHIFT + X"] = { "X", "https://x.com/" },
  ["SUPER + SHIFT + P"] = { "Google Photos", "https://photos.google.com/" },
  ["SUPER + SHIFT + ALT + G"] = { "WhatsApp", "https://web.whatsapp.com/" },
  ["SUPER + SHIFT + CTRL + G"] = { "Google Messages", "https://messages.google.com/web/conversations" },
}) do
  o.bind(key, site[1], { webapp = site[2] })
end

-- --- Omarchy keys for things Oberon doesn't have ------------------------------------------
for _, keys in ipairs({
  "SUPER + CTRL + K", -- Herdr
  "SUPER + CTRL + S", -- sharing
  "SUPER + CTRL + PERIOD", -- transcoding
  "SUPER + CTRL + P", "SUPER + CTRL + ALT + B", -- battery
  "SUPER + CTRL + Delete", "SUPER + CTRL + ALT + Delete", -- laptop screen
  "SUPER + SHIFT + CTRL + ALT + C", "ALT + PRINT", "SUPER + ALT + code:34", "SUPER + ALT + code:35", -- screen recording
  "XF86KbdBrightnessUp", "XF86KbdBrightnessDown", "XF86KbdLightOnOff", -- keyboard backlight
  "CTRL + XF86MonBrightnessUp", "CTRL + XF86MonBrightnessDown",
}) do
  hl.unbind(keys)
end
