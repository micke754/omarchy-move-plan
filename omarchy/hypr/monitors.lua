-- Keep Omarchy's panel in charge of mode, position, scale and rotation.
-- Asahi's EDID color management requires 10-bit output to avoid Hyprland's warning.
-- The direct display connector can be named DP-1 or DP-2 after reconnecting.
hl.monitor({ output = "DP-1", bitdepth = 10 })
hl.monitor({ output = "DP-2", bitdepth = 10 })
