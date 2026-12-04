-- Personal input overrides (Omarchy loads this after its defaults).
--
-- Keyboard layout is NOT set here. bootstrap.sh selects "nz:mao" (Māori)
-- through Omarchy's own keyboard setting (~/.config/omarchy/keyboard-layouts),
-- which also keeps fcitx5 in sync. Māori layout = US + macrons, like macOS:
--   Right Option + a/e/i/o/u        -> ā ē ī ō ū   (add Shift for capitals)
--   Shift + Right Option            -> Compose key (Omarchy's emoji/text shortcuts)
-- Colemak-DH, Caps->Ctrl and SpaceFN come from keyd (/etc/keyd/default.conf).

hl.config({
  input = {
    touchpad = {
      -- Matches your macOS settings: no natural scrolling, no tap-to-click.
      natural_scroll = false,
      tap_to_click = false,
      clickfinger_behavior = true,
    },
  },
})
