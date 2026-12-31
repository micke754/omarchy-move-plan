#!/bin/bash
# bootstrap.sh: turn a fresh Omarchy (Apple Silicon) install into my setup.
#
# DRAFT, never run on real hardware. Rehearse it in a Try Omarchy VM first.
#
# Run once after the first login (safe to re-run):
#   bash ~/omarchy-move-plan/omarchy/bootstrap.sh
# Optional apps (packages/*-later.txt: extra fonts, editors, terminals, ...):
#   bash ~/omarchy-move-plan/omarchy/bootstrap.sh later
#
# The files it installs live next to this script (micke754/omarchy-move-plan).
# Your dotfiles (micke754/dotfiles, branch main) are cloned to ~/Dotfiles for stow.
#
# Steps (skip any with SKIP_<NAME>=1, e.g. SKIP_MISE=1). Steam is opt-in:
# INSTALL_STEAM=1 bash bootstrap.sh   (or later: omarchy-install-gaming-steam)
#   KEYBOARD  keyd: Colemak-DH + Caps->Ctrl + SpaceFN on the built-in keyboard
#   LAYOUT    Māori layout (nz:mao): Right Option + vowel = macron
#   PACKAGES  pacman + AUR lists (shared/packages/arch.txt, packages/*.txt)
#   APPS      Zen (default browser, + DRM), Ghostty; Steam only with INSTALL_STEAM=1
#   WEBAPPS   extra web apps from packages/webapps.tsv
#   MISE      pinned dev tools (shared/mise/)
#   DOTFILES  stow your dotfiles over Omarchy's defaults (backs up what it replaces)
#   HYPR      input.lua (touchpad) + bindings.lua (stock Omarchy keys + Super+Shift+S screenshot)
#   BAR       saved bar layout, compact CPU/RAM widget and network panel with Pi-hole
#   POWER     15-minute idle lock on AC, 5-minute lock on battery
#   BASH      vi keybindings in bash (a marked block appended to ~/.bashrc)

set -euo pipefail

# The whole script is one { ... } block, so bash reads all of it before running.
# Editing this file (e.g. via the Try Omarchy shared folder) can't break a run in progress.
{

# Stop early unless the system is fully up to date. Two failure modes:
#  - stale package lists: mirrors delete old package files once newer ones
#    land, so installs fail with 404s partway through a download;
#  - a failed `omarchy update` leaves fresh lists but un-upgraded packages, and
#    installing on top of that is a partial upgrade.
# The fix for both is a successful `omarchy update`, never `pacman -Sy` alone.
require_fresh_package_lists() {
  [[ ${SKIP_FRESH_CHECK:-0} == 1 ]] && return 0
  local newest age pending
  newest=$(stat -c %Y /var/lib/pacman/sync/*.db 2>/dev/null | sort -n | tail -1)
  age=$(( $(date +%s) - ${newest:-0} ))
  pending=$(pacman -Qu 2>/dev/null | grep -vc '\[ignored\]' || true)
  if (( age > 24 * 3600 || pending > 0 )); then
    if (( pending > 0 )); then
      warn "$pending package(s) are waiting to be upgraded (did the last 'omarchy update' fail?)."
    else
      warn "Package lists are $(( age / 3600 ))h old."
    fi
    warn "Run this first, fix any error it shows, reboot if it asks, then re-run:"
    warn "  omarchy update"
    exit 1
  fi
}

# Install a pacman list, skipping (and reporting) anything the repos no longer
# carry, so one missing package doesn't abort the whole transaction.
install_pacman_list() {
  local pkg pkgs=()
  while read -r pkg; do
    if pacman -Si -- "$pkg" &>/dev/null; then
      pkgs+=("$pkg")
    else
      warn "not in the repos, skipped: $pkg (move it to shared/mise/config.toml or an AUR list)"
    fi
  done < <(list "$1")
  if (( ${#pkgs[@]} )); then omarchy-pkg-add "${pkgs[@]}"; fi
}

# Install an AUR list one by one (each compiles from source); failures are warnings.
install_aur_list() {
  local pkg
  while read -r pkg; do
    omarchy-pkg-aur-add "$pkg" || warn "AUR package failed: $pkg"
  done < <(list "$1")
}

# Let Zen use the system Widevine CDM (DRM), the way the widevine package sets
# up Arch's Firefox: preferences in Zen's install dir + MOZ_GMP_PATH for the
# desktop session (takes effect at the next login).
zen_widevine() {
  local gmp=/opt/WidevineCdm/firefox/gmp-widevinecdm/system-installed
  local manifest=$gmp/manifest.json version
  [[ -d /opt/zen-browser && -f $manifest ]] || { warn "Zen or widevine not installed; skipping Zen DRM"; return 0; }
  version=$(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' "$manifest" | head -1)
  sudo install -d /opt/zen-browser/defaults/pref
  sudo tee /opt/zen-browser/defaults/pref/widevine.js >/dev/null <<EOF
// Written by bootstrap.sh: use the system Widevine CDM (DRM)
pref("media.gmp-widevinecdm.version", "$version");
pref("media.gmp-widevinecdm.visible", true);
pref("media.gmp-widevinecdm.enabled", true);
pref("media.gmp-widevinecdm.autoupdate", false);
pref("media.eme.enabled", true);
pref("media.eme.encrypted-media-encryption-scheme.enabled", true);
EOF
  mkdir -p "$HOME/.config/uwsm/env.d"
  printf 'export MOZ_GMP_PATH="${MOZ_GMP_PATH:-%s}"\n' "$gmp" >"$HOME/.config/uwsm/env.d/50-zen-widevine"
}

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ -f $HERE/keyd/default.conf && -f $HERE/../shared/steps.sh ]] || { echo "Run this from its checkout: bash ~/omarchy-move-plan/omarchy/bootstrap.sh" >&2; exit 1; }
source "$HERE/../shared/steps.sh"

# --- sanity -----------------------------------------------------------------
[[ $(uname -m) == aarch64 ]] || warn "Not aarch64. This script was written for Omarchy on Apple Silicon."
command -v omarchy-pkg-add >/dev/null || { echo "Omarchy not found (omarchy-pkg-add missing)" >&2; exit 1; }
[[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] || warn "Not inside Hyprland: LAYOUT and HYPR reloads will be skipped."

sudo -v
while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done 2>/dev/null &

require_fresh_package_lists
clone_dotfiles

# --- LATER (optional apps only, then stop) ------------------------------------
if [[ ${1:-} == later ]]; then
  log "Optional pacman packages (packages/pacman-later.txt)"
  install_pacman_list "$HERE/packages/pacman-later.txt"
  log "Optional AUR packages (packages/aur-later.txt; these compile, so they're slow)"
  install_aur_list "$HERE/packages/aur-later.txt"
  log "Done."
  exit 0
fi

# --- KEYBOARD -----------------------------------------------------------------
# Print full keyd ids (vvvv:pppp:hash) of Apple-made keyboards with a "kbd" handler.
# The built-in keyboard and trackpad share vendor:product 05ac:0281, and keyd's
# k: prefix still matches the trackpad, which breaks it. The hash is keyd's own
# per-node id (djb2 over key count, ABS/REL masks and name; see generate_uid in
# keyd's src/device.c), so it is computed here before keyd is installed.
apple_keyboard_ids() {
  python3 - <<'PY'
import re
for block in open("/proc/bus/input/devices").read().strip().split("\n\n"):
    info, bits, name, handlers = {}, {}, "", ""
    for line in block.splitlines():
        if line.startswith("I:"):
            info.update(f.split("=", 1) for f in line[3:].split())
        elif line.startswith("N:"):
            m = re.match(r'N: Name="(.*)"', line)
            name = m.group(1) if m else ""
        elif line.startswith("H:"):
            handlers = line
        elif line.startswith("B:"):
            key, value = line[3:].split("=", 1)
            bits[key] = value.split()
    if info.get("Vendor") != "05ac" or "keyboard" not in name.lower() or "kbd" not in handlers.split():
        continue
    num_keys = sum(bin(int(w, 16)).count("1") for w in bits.get("KEY", ["0"]))
    absmask = int(bits.get("ABS", ["0"])[-1], 16) & 0xFF
    relmask = int(bits.get("REL", ["0"])[-1], 16) & 0xFF
    h = 5183
    for b in [(num_keys >> s) & 0xFF for s in (24, 16, 8, 0)] + [absmask, relmask] + list(name.encode()):
        h = (h * 33 + b) & 0xFFFFFFFF
    print(f"{info['Vendor']}:{info['Product']}:{h:08x}")
PY
}

if ! skip KEYBOARD; then
  log "Keyboard: keyd (Colemak-DH + Caps->Ctrl + SpaceFN on the built-in keyboard)"
  omarchy-pkg-add keyd
  ids=$(apple_keyboard_ids || true)
  if [[ -z $ids ]]; then
    warn "Couldn't find the built-in Apple keyboard in /proc/bus/input/devices."
    warn "In the Try Omarchy VM that's expected: Karabiner on the Mac already remaps, so keyd isn't needed there."
    warn "Run 'sudo keyd monitor', put its id in $HERE/keyd/default.conf ([ids]) and re-run."
  else
    echo "Built-in keyboard id(s): $ids"
    tmp=$(mktemp)
    IDS="$ids" awk '/^# @IDS@/ { print ENVIRON["IDS"]; next } { print }' "$HERE/keyd/default.conf" >"$tmp"
    sudo install -Dm644 "$tmp" /etc/keyd/default.conf
    rm -f "$tmp"
    sudo systemctl enable --now keyd
    sudo keyd reload || true
    echo "Panic exit if keys go wrong: Backspace+Escape+Enter."
  fi
fi

# --- LAYOUT -------------------------------------------------------------------
# Use Omarchy's own keyboard-setting code (the Setup > Keyboard picker), so
# Hyprland and fcitx5 agree on the layout.
if ! skip LAYOUT; then
  log "Keyboard layout: Māori (nz:mao)"
  if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    python3 - <<'PY' || warn "Couldn't set nz:mao. Write XKBLAYOUT=nz / XKBVARIANT=mao to ~/.config/omarchy/keyboard-layouts and run 'hyprctl reload'."
import os, sys
sys.path.insert(0, os.path.join(os.environ.get("OMARCHY_PATH", "/usr/share/omarchy"), "default/input-methods"))
import typing_setup
typing_setup.save_keyboard(["nz:mao"])
print("Layout set to nz:mao")
PY
  fi
fi

# --- PACKAGES -----------------------------------------------------------------
if ! skip PACKAGES; then
  log "Pacman packages"
  install_pacman_list "$SHARED/packages/arch.txt"
  install_pacman_list "$HERE/packages/pacman.txt"
  if [[ -n $(list "$HERE/packages/aur.txt") ]]; then
    log "AUR packages (failures are reported, not fatal)"
    install_aur_list "$HERE/packages/aur.txt"
  fi
fi

# Build the pinned upstream ARM64 release rather than the pre-OAuth repo package.
install_ncspot() (
  local_recipe="$HERE/packages/ncspot/PKGBUILD"
  minimum=$(awk -F= '$1 == "pkgver" {print $2; exit}' "$local_recipe")
  installed=$(pacman -Q ncspot 2>/dev/null | awk '{print $2}' || true)
  if [[ -n $installed ]] && (( $(vercmp "$installed" "$minimum") >= 0 )); then
    return 0
  fi
  omarchy pkg add libpulse openssl
  build_dir=$(mktemp -d)
  trap 'rm -rf -- "$build_dir"' EXIT
  cp -- "$local_recipe" "$build_dir/PKGBUILD"
  cd "$build_dir"
  makepkg --noconfirm
  package=$(makepkg --packagelist)
  sudo pacman -U --needed --noconfirm -- "$package"
)

# --- APPS ---------------------------------------------------------------------
if ! skip APPS; then
  if [[ $(uname -m) == aarch64 ]]; then
    log "ncspot: browser OAuth support"
    install_ncspot
  else
    omarchy pkg add ncspot
  fi
  log "Omarchy installers"
  # Zen is the default browser. Chrome (shipped by Omarchy) stays for DRM and
  # runs Omarchy's web apps, which need a Chromium-based browser.
  omarchy-install-browser zen || warn "zen failed"
  omarchy-default-browser zen || warn "couldn't set default browser"
  zen_widevine || warn "couldn't set up DRM (Widevine) for Zen"
  omarchy-install-terminal ghostty || warn "ghostty failed"
  if [[ ${INSTALL_STEAM:-0} == 1 ]]; then
    omarchy-install-gaming-steam || warn "Steam failed (FEX-based on Apple Silicon; try again later)"
  fi
  # Interactive (login), so do by hand afterwards: omarchy-install-service-tailscale
fi

# --- WEBAPPS --------------------------------------------------------------------
if ! skip WEBAPPS && [[ -f $HERE/packages/webapps.tsv ]]; then
  log "Web apps"
  while IFS=$'\t' read -r name url icon; do
    if [[ -z ${name// /} || $name == \#* ]]; then continue; fi
    omarchy-webapp-install "$name" "$url" "$icon" || warn "web app failed: $name"
  done <"$HERE/packages/webapps.tsv"
fi

# --- MISE and DOTFILES (shared/steps.sh) -----------------------------------------
if ! skip MISE; then step_mise; fi
if ! skip DOTFILES; then step_dotfiles; fi

# --- HYPR -----------------------------------------------------------------------
if ! skip HYPR; then
  log "Hyprland: input, keybinding and monitor overrides"
  put "$HERE/hypr/input.lua" "$HOME/.config/hypr/input.lua"
  put "$HERE/hypr/bindings.lua" "$HOME/.config/hypr/bindings.lua"
  put "$HERE/hypr/monitors.lua" "$HOME/.config/hypr/monitors.lua"
  if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    hyprctl reload >/dev/null
    errors=$(hyprctl configerrors 2>/dev/null || true)
    if [[ -n $errors && $errors != *"no errors"* ]]; then
      warn "Hyprland config errors:"; echo "$errors"
    fi
  fi
fi

# --- BAR -------------------------------------------------------------------------
if ! skip BAR; then
  log "Bar: restore layout and install CPU and RAM widget"
  plugin="$HERE/plugins/kmichaels.resources"
  plugin_dest="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/kmichaels.resources"
  for file in BarWidget.qml i18n/en.json manifest.json; do
    put "$plugin/$file" "$plugin_dest/$file"
  done
  # The saved bar names this panel, so it has to exist first.
  bash "$HERE/bar/network-panel.sh"
  bash "$HERE/bar/restore.sh"
  omarchy-shell shell rescanPlugins >/dev/null 2>&1 ||
    warn "Shell not available to rescan plugins; the bar will load on login."
fi

# --- POWER -----------------------------------------------------------------------
if ! skip POWER; then
  log "Power: restore AC/battery idle lock timing"
  put "$HERE/power/sync-idle-lock.sh" "$HOME/.local/lib/omarchy-move-plan/sync-idle-lock.sh"
  for unit in omarchy-idle-power.service omarchy-idle-power.timer; do
    put "$HERE/power/$unit" "${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/$unit"
  done
  systemctl --user daemon-reload
  systemctl --user enable omarchy-idle-power.timer
  if systemctl --user is-active --quiet graphical-session.target; then
    systemctl --user start omarchy-idle-power.timer omarchy-idle-power.service
  fi
fi

# --- BASH (shared/steps.sh) --------------------------------------------------------
if ! skip BASH; then step_bash; fi

log "Done. Manual follow-ups (see PLAN.md, 'After bootstrap'):"
cat <<'EOF'
  - Work through the keyboard checklist (PLAN.md §3.5) and keybinding checks (§4)
  - omarchy-install-service-tailscale      (log in)
  - gh auth login && gh auth setup-git
  - restore ~/.ssh, ~/.gnupg, ~/.password-store, ~/.azure, ~/.databrickscfg
EOF

exit
}
