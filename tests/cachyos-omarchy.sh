#!/bin/bash
# Builds /opt/omarchy in a temporary folder and checks that what Oberon relies on is
# still in it. Run it on Oberon before installing a new Omarchy version. Changes nothing.
#   tests/cachyos-omarchy.sh [folder with the omarchy and omarchy-settings packages]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
packages=${1:-/var/cache/pacman/pkg}
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
o=$tmp/omarchy
fail() { echo "FAIL: $*" >&2; exit 1; }

# --- it builds, and every edit still fits ---
bash "$ROOT/cachyos/omarchy/install.sh" "$packages" "$o" 2>"$tmp/err" || { cat "$tmp/err" >&2; fail "install.sh"; }
[[ ! -s $tmp/err ]] || { cat "$tmp/err" >&2; fail "install.sh gave warnings"; }

# --- nothing that changes the system came back under a new name ---
# debug only lists packages. models asks for the password before it adds a GPU driver.
allowed='omarchy-(debug|models)'
risky=$(grep -lE '\b(mkinitcpio|limine|bootctl|grub-|cryptsetup|mkfs|efibootmgr|visudo)|pacman -(S|U)|systemctl (poweroff|reboot|suspend|hibernate)' "$o"/bin/* | xargs -rn1 basename | grep -vxE "$allowed" || true)
[[ -z $risky ]] || fail "commands that change the system: $risky"

# --- no key, menu entry or panel calls a command that isn't there ---
# Left out on purpose. These belong to panels and services that stay hidden here.
known="battery-limit battery-low battery-status boot-backend brightness-keyboard camera channel-current
  hyprland-monitor-internal-mirror hyprland-monitor-layout install-ai-cli kernel powerprofiles-list
  powerprofiles-set setup-security-fingerprint setup-security-fingerprint-enroll
  setup-security-passwordless-login snapshot sudo-passwordless update update-available"
# Called by Omarchy's own commands: a laptop's microphone light, its first setup, and
# installers behind menu entries that are hidden here.
known+=" brightness-keyboard-mute provision-owner locale-session pkg-add setup-security-sshd sudo-docker
  system system-sleep-monitor install-browser install-browser-extensions install-chromium-claude
  install-editor-emacs install-editor-helix install-editor-vscode install-editor-zed
  install-gaming-battlenet install-hermes-cli install-openclaw-cli install-service-1password
  install-service-signal install-terminal"
calls() { grep -vhE '^[[:space:]]*(//|--|#|\*)' "$@" | grep -oE 'omarchy-[a-z0-9]+(-[a-z0-9]+)*' | sort -u; }
missing() {
  local command
  while read -r command; do
    if [[ ! -e $o/bin/$command ]]; then echo "${command#omarchy-}"; fi
  done
}
calls "$ROOT"/cachyos/hypr/* "$ROOT"/cachyos/omarchy/{bin/*,menu.jsonc,hooks/theme-set.d/*} "$o/default/omarchy/omarchy-menu.jsonc" |
  missing >"$tmp/missing-ours"
# In Omarchy's own files many other things are named omarchy-something, so there only
# look for commands that the package has and install.sh left out.
find "$o/shell" \( -name '*.qml' -o -name '*.js' \) -print0 | xargs -0 cat >"$tmp/shell"
file=$(pacman -Sddp --print-format '%f' omarchy/omarchy)
tar --force-local -tf "$packages/$file" usr/bin | sed -n 's#^usr/bin/omarchy-##p' | sort >"$tmp/all"
calls "$tmp/shell" "$o"/bin/* | missing | sort | comm -12 - "$tmp/all" |
  grep -vxFf <(printf '%s\n' $known) >"$tmp/missing-shell" || true
for list in ours shell; do
  [[ ! -s $tmp/missing-$list ]] || fail "commands that are called but not there ($list): $(paste -sd' ' "$tmp/missing-$list")"
done

# --- a new user gets a theme, and Hyprland accepts the settings ---
mkdir -p "$tmp/home/.config/hypr" "$tmp/run" "$tmp/stub"
chmod 700 "$tmp/run"
cp "$ROOT"/cachyos/hypr/* "$tmp/home/.config/hypr/"
mkdir -p "$tmp/home/.config/omarchy"
cp -r "$ROOT"/cachyos/omarchy/{themed,hooks} "$tmp/home/.config/omarchy/"
# Nothing here may reach the programs that are running now.
for command in pkill killall hyprctl systemctl busctl gsettings dconf notify-send plasma-apply-colorscheme sudo; do
  printf '#!/bin/sh\nexit 0\n' >"$tmp/stub/$command"
done
chmod +x "$tmp"/stub/*
clean() {
  env -i HOME="$tmp/home" USER="$USER" LANG=C.UTF-8 XDG_RUNTIME_DIR="$tmp/run" OMARCHY_PATH="$o" \
    PATH="$tmp/stub:$o/bin:/usr/local/bin:/usr/bin" "$@"
}
clean OMARCHY_THEME_HEADLESS=1 omarchy-theme-set catppuccin >"$tmp/theme.log" 2>&1 || { cat "$tmp/theme.log" >&2; fail "omarchy-theme-set"; }
theme=$tmp/home/.local/state/omarchy/current/theme
for file in hyprland.lua hyprlock.conf ghostty.conf btop.theme qtengine.colors; do
  [[ -s $theme/$file ]] || fail "the theme has no $file"
done
if grep -rlI '{{' "$theme"; then fail "unfilled colours in the theme (above)"; fi
clean Hyprland --verify-config -c "$tmp/home/.config/hypr/hyprland.lua" >"$tmp/hypr.log" 2>&1 &&
  grep -q 'config ok' "$tmp/hypr.log" || { cat "$tmp/hypr.log" >&2; fail "Hyprland's settings"; }

echo "ok: Omarchy $(cat "$o/oberon-version")"
