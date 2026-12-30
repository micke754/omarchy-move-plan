# shellcheck shell=bash
# Steps every target shares. Sourced by omarchy/bootstrap.sh and cachyos/bootstrap.sh,
# which decide what to run and in which order. Nothing here may call pacman or a
# distro's own commands: package installs belong to each target.

SHARED="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_REPO=${DOTFILES_REPO:-https://github.com/micke754/dotfiles.git}
DOTFILES_BRANCH=${DOTFILES_BRANCH:-main}
DOTFILES_DIR=${DOTFILES_DIR:-$HOME/Dotfiles}
# Stow packages that are already cross-platform. Add ghostty once its config
# includes linux.conf (see shared/ghostty/linux.conf).
STOW_PACKAGES=${STOW_PACKAGES:-"helix nushell zellij tmux starship harper mods"}

log() { printf '\n\033[1;35m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m!!  %s\033[0m\n' "$*" >&2; }
skip() { local var="SKIP_$1"; [[ ${!var:-0} == 1 ]]; }
list() { sed -e 's/[[:space:]]*#.*$//' -e '/^[[:space:]]*$/d' "$1"; }

# Install a file, keeping a .bak of an existing different one. The rename means a
# program watching its config, such as Hyprland, never sees the file missing.
put() {
  local src=$1 dest=$2
  if [[ -f $dest && ! -L $dest ]]; then
    if cmp -s "$src" "$dest"; then return 0; fi
    cp "$dest" "$dest.bak.$(date +%s)"
  fi
  install -Dm644 "$src" "$dest.new"
  mv -fT "$dest.new" "$dest"
}

clone_dotfiles() {
  if [[ ! -d $DOTFILES_DIR/.git ]]; then
    log "Cloning dotfiles into $DOTFILES_DIR"
    git clone --branch "$DOTFILES_BRANCH" "$DOTFILES_REPO" "$DOTFILES_DIR"
  fi
}

step_mise() {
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
  put "$SHARED/mise/config.toml" "$HOME/.config/mise/config.toml"
  [[ -f $SHARED/mise/mise.lock ]] && put "$SHARED/mise/mise.lock" "$HOME/.config/mise/mise.lock"
  # Per-package lock files for npm/pipx tools; mise refuses to install them without these.
  if [[ -d $SHARED/mise/locks ]]; then
    while IFS= read -r -d '' f; do
      put "$f" "$HOME/.config/mise/locks/${f#"$SHARED/mise/locks/"}"
    done < <(find "$SHARED/mise/locks" -type f -print0)
  fi
  mise trust "$HOME/.config/mise/config.toml" >/dev/null 2>&1 || true
  # Prebuilt tools first (fast); source builds can take a while on 8 GB.
  mise install --jobs 2 || warn "some mise tools failed: run 'mise install' again to see which"
}

# For the pkg-drift.sh scripts.
mise_drift() {
  mise ls --missing 2>/dev/null | sed 's/^/  missing: /' || true
  mise outdated --bump 2>/dev/null | sed 's/^/  newer available: /' || true
  diff "$SHARED/mise/config.toml" "$HOME/.config/mise/config.toml" |
    sed -n 's/^> /  only on this machine: /p; s/^< /  only in the repo: /p' || true
}

step_dotfiles() {
  log "Stowing dotfiles: $STOW_PACKAGES"
  backup="$HOME/.config-before-dotfiles-$(date +%Y%m%d%H%M%S)"
  for pkg in $STOW_PACKAGES; do
    [[ -d $DOTFILES_DIR/$pkg ]] || { warn "no stow package '$pkg'"; continue; }
    # Move the distro's default files out of the way (real files only, not symlinks).
    while IFS= read -r -d '' src; do
      rel=${src#"$DOTFILES_DIR/$pkg/"}
      dest="$HOME/$rel"
      # On a re-run, dest is the repo's own file seen through a linked folder.
      if [[ -e $dest && ! -L $dest && ! $dest -ef $src ]]; then
        mkdir -p "$backup/$(dirname "$rel")"
        mv "$dest" "$backup/$rel"
      fi
    done < <(find "$DOTFILES_DIR/$pkg" -type f -print0)
    stow --dir "$DOTFILES_DIR" --target "$HOME" --restow "$pkg"
  done
  if [[ -d $backup ]]; then echo "The replaced defaults are backed up in $backup"; fi
  if [[ -f $SHARED/ghostty/linux.conf ]]; then
    put "$SHARED/ghostty/linux.conf" "$HOME/.config/ghostty/linux.conf"
    # Load it from Ghostty's main config (Nushell as the shell).
    if [[ -f $HOME/.config/ghostty/config ]] && ! grep -q '^config-file = ?linux.conf' "$HOME/.config/ghostty/config"; then
      printf '\n# Linux-only settings (Nushell as the shell), installed by bootstrap.sh\nconfig-file = ?linux.conf\n' >>"$HOME/.config/ghostty/config"
    fi
  fi
}

# Vi mode for bash. The block goes at the end of ~/.bashrc so it runs after the
# distro's defaults, and the marker keeps re-runs from adding it twice.
step_bash() {
  log "bash: vi keybindings"
  if ! grep -q '>>> vi mode (bootstrap.sh)' "$HOME/.bashrc" 2>/dev/null; then
    cat >>"$HOME/.bashrc" <<'EOF'

# >>> vi mode (bootstrap.sh) >>>
set -o vi
# Omarchy binds its readline tweaks (arrow-key history search, Tab cycling)
# in emacs mode only; apply them to the vi keymaps too.
if [[ -r ${OMARCHY_PATH:-}/default/bash/inputrc ]]; then
  bind -m vi-insert -f "$OMARCHY_PATH/default/bash/inputrc"
  bind -m vi-command -f "$OMARCHY_PATH/default/bash/inputrc"
fi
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
}
