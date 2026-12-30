#!/bin/bash
# Sets up a CachyOS machine like the Omarchy MacBook. Written for Oberon, the PS5
# running the PS5-CachyOS image. KDE Plasma stays the default session.
#
#   git clone <this repo> ~/omarchy-move-plan && bash ~/omarchy-move-plan/cachyos/bootstrap.sh
#
# Safe to run again. Skip a step with SKIP_<STEP>=1:
#   PACKAGES  pacman lists (shared/packages/arch.txt, cachyos/packages.txt)
#   HYPR      Hyprland, Waybar, launcher, notifications, lock screen, Ghostty
#   SESSION   ps5-session and the boot default (PS5 only)
#   DOCKER    start Docker on demand and let this user run it
#   MISE      pinned dev tools (shared/mise/)
#   DOTFILES  stow your dotfiles (backs up what they replace)
#   BASH      vi keybindings in ~/.bashrc
set -euo pipefail

{

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/../shared/steps.sh"

[[ $EUID != 0 ]] || { echo "Run this as your normal user, not with sudo." >&2; exit 1; }
[[ $(uname -m) == x86_64 ]] || { echo "This target is x86_64 only. On the MacBook use omarchy/bootstrap.sh." >&2; exit 1; }
sudo -v

is_ps5() { pacman -Qq linux-ps5 &>/dev/null; }

put_exec() { sudo install -Dm755 "$1" "/usr/local/bin/$(basename "$1")"; }

# The PS5 only boots linux-ps5. Look at the whole transaction before running it,
# and stop if a dependency would bring in another kernel or bootloader.
# --noconfirm answers "no" to replacing a conflicting package, so nothing is removed.
install_packages() {
  local pkg pkgs=() planned blocked
  while read -r pkg; do
    if pacman -Si -- "$pkg" &>/dev/null; then pkgs+=("$pkg"); else warn "not in the repos, skipped: $pkg"; fi
  done < <(list "$SHARED/packages/arch.txt"; list "$HERE/packages.txt")
  planned=$(pacman -S --needed --print --print-format '%n' "${pkgs[@]}")
  blocked=$(grep -xE 'linux|linux-(cachyos|lts|zen|hardened|rt)[a-z0-9-]*|limine.*|grub|greetd|sddm' <<<"$planned" || true)
  if [[ -n $blocked ]]; then
    warn "Stopped: this would install $(tr '\n' ' ' <<<"$blocked")and could stop the machine booting."
    exit 1
  fi
  sudo pacman -S --needed --noconfirm "${pkgs[@]}"
}

# --- PACKAGES -------------------------------------------------------------------
if ! skip PACKAGES; then
  log "Pacman packages"
  sudo pacman -Sy
  # Installing on top of pending upgrades is a partial upgrade, which Arch doesn't support.
  if [[ -n $(pacman -Qu | grep -v '\[ignored\]') ]]; then
    warn "Upgrades are pending. Install them the way you normally do, reboot, then re-run."
    exit 1
  fi
  install_packages
  if [[ -z $(xdg-settings get default-web-browser 2>/dev/null) ]]; then
    xdg-settings set default-web-browser zen.desktop || warn "could not make Zen the default browser"
  fi
fi
clone_dotfiles

# --- HYPR -----------------------------------------------------------------------
if ! skip HYPR; then
  log "Hyprland desktop"
  # First, because the configs below include the text size files it writes.
  put_exec "$HERE/bin/oberon-display"
  oberon-display files
  for f in hypr/hyprland.lua hypr/bindings.lua hypr/hypridle.conf hypr/hyprlock.conf \
           waybar/config.jsonc waybar/style.css mako/config fuzzel/fuzzel.ini ghostty/config \
           btop/themes/catppuccin.theme; do
    put "$HERE/$f" "$HOME/.config/$f"
  done
  sudo install -Dm644 "$HERE/session/mise-shims.sh" /etc/profile.d/mise-shims.sh
  # btop rewrites its own config, so only seed it.
  [[ -f $HOME/.config/btop/btop.conf ]] || put "$HERE/btop/btop.conf" "$HOME/.config/btop/btop.conf"
  # KDE apps use the same colours in both desktops. Go dark like Omarchy, unless
  # someone has already picked a scheme.
  if command -v plasma-apply-colorscheme >/dev/null &&
     [[ -z $(kreadconfig6 --file kdeglobals --group General --key ColorScheme) ]]; then
    QT_QPA_PLATFORM=offscreen plasma-apply-colorscheme BreezeDark
  fi
  put_exec "$HERE/bin/oberon-menu"
  put_exec "$HERE/bin/oberon-once"
  # mako registers itself as the notification service, so D-Bus could start it inside
  # KDE. Point that name back at KDE's own file. Hyprland starts mako itself.
  kde=/usr/share/dbus-1/services/org.kde.plasma.Notifications.service
  if [[ -f $kde ]]; then
    mkdir -p "$HOME/.local/share/dbus-1/services"
    ln -sfn "$kde" "$HOME/.local/share/dbus-1/services/org.freedesktop.Notifications.service"
    busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig || true
  fi
  # A running session doesn't always notice changed files by itself.
  if pgrep -u "$USER" -x Hyprland >/dev/null; then
    hyprctl --instance 0 reload || true
    pkill -USR2 -u "$USER" -x waybar || true
  fi
fi

# --- SESSION --------------------------------------------------------------------
if ! skip SESSION && is_ps5; then
  log "Session switching"
  put_exec "$HERE/session/ps5-session"
  sudo install -Dm644 "$HERE/session/ps5-hyprland-session.sh" /etc/profile.d/ps5-hyprland-session.sh
  sudo install -Dm644 "$HERE/session/switch-to-hyprland.desktop" /usr/local/share/applications/switch-to-hyprland.desktop
  sudo install -Dm644 "$HERE/session/getty-session-type.conf" /etc/systemd/system/getty@tty1.service.d/session-type.conf
  sudo systemctl daemon-reload
  # The image also starts sessions from ~/.bashrc, for logins that skip /etc/profile.
  # Ours has to run first there too. Below that, scripts and scp need nothing.
  if ! grep -q 'ps5-hyprland-session.sh' "$HOME/.bashrc" 2>/dev/null; then
    cp "$HOME/.bashrc" "$HOME/.bashrc.bak.$(date +%s)"
    {
      echo '[ -f /etc/profile.d/ps5-hyprland-session.sh ] && . /etc/profile.d/ps5-hyprland-session.sh'
      cat "$HOME/.bashrc"
      printf '\n[[ $- == *i* ]] || return 0\n'
    } >"$HOME/.bashrc.new"
    mv "$HOME/.bashrc.new" "$HOME/.bashrc"
  fi
  [[ -f $HOME/.config/ps5-default-session ]] || ps5-session default plasma
fi

# --- DOCKER ---------------------------------------------------------------------
if ! skip DOCKER; then
  log "Docker"
  # The image runs NetworkManager but also waits for systemd-networkd, which has no
  # network to manage. Docker's first start would hang on that for two minutes.
  if systemctl is-active -q NetworkManager; then sudo systemctl disable systemd-networkd-wait-online.service; fi
  sudo systemctl enable --now docker.socket
  # Same as Omarchy. Members of this group can act as root.
  sudo usermod -aG docker "$USER"
fi

if ! skip MISE; then step_mise; fi
if ! skip DOTFILES; then step_dotfiles; fi
if ! skip BASH; then step_bash; fi

log "Done. Manual follow-ups: RUNSHEET.md, section \"Oberon (PS5, CachyOS)\""
exit 0
}
