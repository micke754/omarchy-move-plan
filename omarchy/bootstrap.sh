#!/bin/bash
# bootstrap.sh: turn a fresh Omarchy (Apple Silicon) install into my setup.
#
# DRAFT, never run on real hardware. Rehearse it in a Try Omarchy VM first.
#
# Run once after the first login (safe to re-run):
#   bash ~/omarchy-move-plan/omarchy/bootstrap.sh
#
# The files it installs live next to this script (micke754/omarchy-move-plan).
# Your dotfiles (micke754/dotfiles, branch main) are cloned to ~/Dotfiles for stow.
#
# Steps (skip any with SKIP_<NAME>=1, e.g. SKIP_MISE=1). Steam is opt-in:
# INSTALL_STEAM=1 bash bootstrap.sh   (or later: omarchy-install-gaming-steam)
#   KEYBOARD  keyd: Colemak-DH + Caps->Ctrl + SpaceFN on the built-in keyboard
#   LAYOUT    Māori layout (nz:mao): Right Option + vowel = macron
#   PACKAGES  pacman + AUR lists (packages/*.txt)
#   APPS      Omarchy installers (browsers, terminal; Steam only with INSTALL_STEAM=1)
#   WEBAPPS   extra web apps from packages/webapps.tsv
#   MISE      pinned dev tools (mise/config.toml + mise.lock)
#   DOTFILES  stow your dotfiles over Omarchy's defaults (backs up what it replaces)
#   HYPR      input.lua (touchpad) + bindings.lua (stock Omarchy keys + Super+Shift+S screenshot)

set -euo pipefail

DOTFILES_REPO=${DOTFILES_REPO:-https://github.com/micke754/dotfiles.git}
DOTFILES_BRANCH=${DOTFILES_BRANCH:-main}
DOTFILES_DIR=${DOTFILES_DIR:-$HOME/Dotfiles}
# Stow packages that are already cross-platform. Add ghostty once its config
# includes linux.conf (see ghostty/linux.conf).
STOW_PACKAGES=${STOW_PACKAGES:-"helix nushell zellij tmux starship harper"}

log() { printf '\n\033[1;35m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m!!  %s\033[0m\n' "$*" >&2; }
skip() { local var="SKIP_$1"; [[ ${!var:-0} == 1 ]]; }
list() { sed -e 's/[[:space:]]*#.*$//' -e '/^[[:space:]]*$/d' "$1"; }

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

if [[ ! -d $DOTFILES_DIR/.git ]]; then
  log "Cloning dotfiles into $DOTFILES_DIR"
  git clone --branch "$DOTFILES_BRANCH" "$DOTFILES_REPO" "$DOTFILES_DIR"
fi

# --- KEYBOARD -----------------------------------------------------------------
# Print keyd ids (k:vvvv:pppp) of Apple-made keyboards with a "kbd" handler.
apple_keyboard_ids() {
  awk '
    /^I:/ { vendor = ""; product = ""
            for (i = 1; i <= NF; i++) {
              if ($i ~ /^Vendor=/)  vendor  = substr($i, 8)
              if ($i ~ /^Product=/) product = substr($i, 9)
            } }
    /^N:/ { name = $0 }
    /^H:/ { if (vendor == "05ac" && tolower(name) ~ /keyboard/ && $0 ~ /kbd/)
              print "k:" vendor ":" product }
  ' /proc/bus/input/devices | sort -u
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
  # Skip (and report) anything the repos no longer carry, so one missing
  # package doesn't abort the whole transaction.
  pkgs=()
  while read -r pkg; do
    if pacman -Si -- "$pkg" &>/dev/null; then
      pkgs+=("$pkg")
    else
      warn "not in the repos, skipped: $pkg (move it to mise/config.toml or aur.txt)"
    fi
  done < <(list "$HERE/packages/pacman.txt")
  omarchy-pkg-add "${pkgs[@]}"

  log "AUR packages (failures are reported, not fatal)"
  while read -r pkg; do
    omarchy-pkg-aur-add "$pkg" || warn "AUR package failed: $pkg"
  done < <(list "$HERE/packages/aur.txt")
fi

# --- APPS ---------------------------------------------------------------------
if ! skip APPS; then
  log "Omarchy installers"
  omarchy-install-browser brave || warn "brave failed"
  omarchy-install-browser zen || warn "zen failed"
  omarchy-default-browser brave || warn "couldn't set default browser"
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
  # cargo: tools build with Rust, so give rustup a default toolchain first.
  if command -v rustup >/dev/null && ! rustup default >/dev/null 2>&1; then
    rustup default stable
  fi
  put "$HERE/mise/config.toml" "$HOME/.config/mise/config.toml"
  [[ -f $HERE/mise/mise.lock ]] && put "$HERE/mise/mise.lock" "$HOME/.config/mise/mise.lock"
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
  fi
fi

# --- HYPR -----------------------------------------------------------------------
if ! skip HYPR; then
  log "Hyprland: input + keybinding overrides"
  put "$HERE/hypr/input.lua" "$HOME/.config/hypr/input.lua"
  put "$HERE/hypr/bindings.lua" "$HOME/.config/hypr/bindings.lua"
  if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    hyprctl reload >/dev/null
    errors=$(hyprctl configerrors 2>/dev/null || true)
    if [[ -n $errors && $errors != *"no errors"* ]]; then
      warn "Hyprland config errors:"; echo "$errors"
    fi
  fi
fi

log "Done. Manual follow-ups (see PLAN.md, 'After bootstrap'):"
cat <<'EOF'
  - Work through the keyboard checklist (PLAN.md §3.5) and keybinding checks (§4)
  - omarchy-install-service-tailscale      (log in)
  - gh auth login && gh auth setup-git
  - restore ~/.ssh, ~/.gnupg, ~/.password-store, ~/.azure, ~/.databrickscfg
  - Ghostty: add 'config-file = ?linux.conf' to your ghostty config
  - nushell: put mise's shims on PATH (see PLAN.md §5.4)
EOF
