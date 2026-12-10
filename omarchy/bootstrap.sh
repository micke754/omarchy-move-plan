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
#   PACKAGES  pacman + AUR lists (packages/*.txt)
#   APPS      Zen (default browser, + DRM), Ghostty; Steam only with INSTALL_STEAM=1
#   WEBAPPS   extra web apps from packages/webapps.tsv
#   MISE      pinned dev tools (mise/config.toml + mise.lock + mise/locks/)
#   DOTFILES  stow your dotfiles over Omarchy's defaults (backs up what it replaces)
#   HYPR      input.lua (touchpad) + bindings.lua (stock Omarchy keys + Super+Shift+S screenshot)
#   BAR       compact CPU/RAM widget (placed when Omarchy Shell is running)
#   POWER     15-minute idle lock on AC, 5-minute lock on battery
#   BASH      vi keybindings in bash (a marked block appended to ~/.bashrc)

set -euo pipefail

# The whole script is one { ... } block, so bash reads all of it before running.
# Editing this file (e.g. via the Try Omarchy shared folder) can't break a run in progress.
{

DOTFILES_REPO=${DOTFILES_REPO:-https://github.com/micke754/dotfiles.git}
DOTFILES_BRANCH=${DOTFILES_BRANCH:-main}
DOTFILES_DIR=${DOTFILES_DIR:-$HOME/Dotfiles}
# Stow packages that are already cross-platform. Add ghostty once its config
# includes linux.conf (see ghostty/linux.conf).
STOW_PACKAGES=${STOW_PACKAGES:-"helix nushell zellij tmux starship harper mods"}

log() { printf '\n\033[1;35m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m!!  %s\033[0m\n' "$*" >&2; }
skip() { local var="SKIP_$1"; [[ ${!var:-0} == 1 ]]; }
list() { sed -e 's/[[:space:]]*#.*$//' -e '/^[[:space:]]*$/d' "$1"; }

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
      warn "not in the repos, skipped: $pkg (move it to mise/config.toml or an AUR list)"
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

# Install a file, keeping a .bak of an existing different one.
put() {
  local src=$1 dest=$2
  if [[ -f $dest && ! -L $dest ]] && ! cmp -s "$src" "$dest"; then
    cp "$dest" "$dest.bak.$(date +%s)"
  fi
  install -Dm644 "$src" "$dest"
}

# --- sanity -----------------------------------------------------------------
[[ $(uname -m) == aarch64 ]] || warn "Not aarch64. This script was written for Omarchy on Apple Silicon."
command -v omarchy-pkg-add >/dev/null || { echo "Omarchy not found (omarchy-pkg-add missing)" >&2; exit 1; }
[[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] || warn "Not inside Hyprland: LAYOUT and HYPR reloads will be skipped."

sudo -v
while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done 2>/dev/null &

# --- locate files ------------------------------------------------------------
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ -f $HERE/keyd/default.conf ]] || { echo "Run this from its checkout: bash ~/omarchy-move-plan/omarchy/bootstrap.sh" >&2; exit 1; }
require_fresh_package_lists

if [[ ! -d $DOTFILES_DIR/.git ]]; then
  log "Cloning dotfiles into $DOTFILES_DIR"
  git clone --branch "$DOTFILES_BRANCH" "$DOTFILES_REPO" "$DOTFILES_DIR"
fi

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

# --- MISE -----------------------------------------------------------------------
if ! skip MISE; then
  log "mise: pinned dev tools"
  # cargo: tools build with Rust. Make sure the stable toolchain actually works:
  # an interrupted install leaves it broken ("missing manifest in toolchain"),
  # so reinstall it when rustc can't run.
  if command -v rustup >/dev/null; then
    if ! rustup run stable rustc --version >/dev/null 2>&1; then
      rustup toolchain uninstall stable >/dev/null 2>&1 || true
      rustup toolchain install stable --profile minimal
    fi
    rustup default stable >/dev/null
  fi
  put "$HERE/mise/config.toml" "$HOME/.config/mise/config.toml"
  [[ -f $HERE/mise/mise.lock ]] && put "$HERE/mise/mise.lock" "$HOME/.config/mise/mise.lock"
  # Per-package lock files for npm/pipx tools; mise refuses to install them without these.
  if [[ -d $HERE/mise/locks ]]; then
    while IFS= read -r -d '' f; do
      put "$f" "$HOME/.config/mise/locks/${f#"$HERE/mise/locks/"}"
    done < <(find "$HERE/mise/locks" -type f -print0)
  fi
  mise trust "$HOME/.config/mise/config.toml" >/dev/null 2>&1 || true
  # Prebuilt tools first (fast); source builds can take a while on 8 GB.
  mise install --jobs 2 || warn "some mise tools failed: run 'mise install' again to see which"
fi

# --- DOTFILES -------------------------------------------------------------------
if ! skip DOTFILES; then
  log "Stowing dotfiles: $STOW_PACKAGES"
  backup="$HOME/.config-omarchy-defaults-$(date +%Y%m%d%H%M%S)"
  for pkg in $STOW_PACKAGES; do
    [[ -d $DOTFILES_DIR/$pkg ]] || { warn "no stow package '$pkg'"; continue; }
    # Move Omarchy's default files out of the way (real files only, not symlinks).
    while IFS= read -r -d '' src; do
      rel=${src#"$DOTFILES_DIR/$pkg/"}
      dest="$HOME/$rel"
      if [[ -e $dest && ! -L $dest ]]; then
        mkdir -p "$backup/$(dirname "$rel")"
        mv "$dest" "$backup/$rel"
      fi
    done < <(find "$DOTFILES_DIR/$pkg" -type f -print0)
    stow --dir "$DOTFILES_DIR" --target "$HOME" --restow "$pkg"
  done
  if [[ -d $backup ]]; then echo "Omarchy's replaced defaults are backed up in $backup"; fi
  if [[ -f $HERE/ghostty/linux.conf ]]; then
    put "$HERE/ghostty/linux.conf" "$HOME/.config/ghostty/linux.conf"
    # Load it from Ghostty's main config (Nushell as the shell).
    if [[ -f $HOME/.config/ghostty/config ]] && ! grep -q '^config-file = ?linux.conf' "$HOME/.config/ghostty/config"; then
      printf '\n# Linux-only settings (Nushell as the shell), installed by bootstrap.sh\nconfig-file = ?linux.conf\n' >>"$HOME/.config/ghostty/config"
    fi
  fi
fi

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
  log "Bar: install CPU and RAM widget"
  plugin="$HERE/plugins/kmichaels.resources"
  plugin_dest="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/kmichaels.resources"
  for file in BarWidget.qml i18n/en.json manifest.json; do
    put "$plugin/$file" "$plugin_dest/$file"
  done
  if ! omarchy-shell shell rescanPlugins >/dev/null 2>&1 ||
     ! omarchy bar put kmichaels.resources --section right; then
    warn "Widget installed but not placed. In the desktop session, run: omarchy bar put kmichaels.resources --section right"
  fi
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

# --- BASH ------------------------------------------------------------------------
# Vi mode for bash. Omarchy's ~/.bashrc is yours to edit; its defaults live in
# $OMARCHY_PATH/default/bash/rc. The block goes at the end so it runs after
# those defaults, and the marker keeps re-runs from adding it twice.
if ! skip BASH; then
  log "bash: vi keybindings"
  if ! grep -q '>>> vi mode (bootstrap.sh)' "$HOME/.bashrc" 2>/dev/null; then
    cat >>"$HOME/.bashrc" <<'EOF'

# >>> vi mode (bootstrap.sh) >>>
set -o vi
# Omarchy binds its readline tweaks (arrow-key history search, Tab cycling)
# in emacs mode only; apply them to the vi keymaps too.
bind -m vi-insert -f "$OMARCHY_PATH/default/bash/inputrc"
bind -m vi-command -f "$OMARCHY_PATH/default/bash/inputrc"
# Esc switches to normal mode without the default half-second lag.
bind 'set keyseq-timeout 50'
# Cursor shows the mode: bar = insert, block = normal.
bind 'set show-mode-in-prompt on'
bind 'set vi-ins-mode-string \1\e[6 q\2'
bind 'set vi-cmd-mode-string \1\e[2 q\2'
# <<< vi mode (bootstrap.sh) <<<
EOF
    echo "Added vi mode to ~/.bashrc (open a new terminal to use it)."
  else
    echo "Already in ~/.bashrc."
  fi
fi

log "Done. Manual follow-ups (see PLAN.md, 'After bootstrap'):"
cat <<'EOF'
  - Work through the keyboard checklist (PLAN.md §3.5) and keybinding checks (§4)
  - omarchy-install-service-tailscale      (log in)
  - gh auth login && gh auth setup-git
  - restore ~/.ssh, ~/.gnupg, ~/.password-store, ~/.azure, ~/.databrickscfg
EOF

exit
}
