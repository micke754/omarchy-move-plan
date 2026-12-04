-- Personal keybinding overrides (loaded after Omarchy's defaults).
-- Everything else stays stock Omarchy: Super+K (or `omarchy menu keybindings
-- --print`) lists every binding.

-- Windows-style screenshot (Win+Shift+S). The MacBook has no Print Screen key,
-- so this runs the same capture Omarchy puts on Print / Super+Ctrl+Alt+C:
-- drag a region, click a window, or click empty space for the whole monitor;
-- the shot is saved to ~/Pictures/Screenshots and copied to the clipboard.
-- Replaces Omarchy's Google Maps web-app shortcut on this key.
o.rebind("SUPER + SHIFT + S", "Screenshot", "omarchy-capture-screenshot")
