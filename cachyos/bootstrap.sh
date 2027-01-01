#!/bin/bash
# Sets up a CachyOS machine like the Omarchy MacBook. Written for Oberon, the PS5
# running the PS5-CachyOS image. Hyprland is the default session, KDE Plasma the backup.
#
#   git clone <this repo> ~/omarchy-move-plan && bash ~/omarchy-move-plan/cachyos/bootstrap.sh
#
# Safe to run again. Skip a step with SKIP_<STEP>=1:
#   PACKAGES  pacman lists (shared/packages/arch.txt, cachyos/packages.txt)
#   HYPR      Hyprland with Omarchy's shell and themes, lock screen, Ghostty
#   DICTATION Superwhisper, set up like on the MacBook
#   MODEL     local AI model (downloads 5.7 GB)
#   UPKEEP    memory guard, overflow file, USB disk read-ahead, weekly notice about updates
#   FAN       fan curve from startup, without a login (PS5 only)
#   SESSION   ps5-session, the boot default and the sudo password (PS5 only)
#   DOCKER    start Docker on demand (use it with sudo)
#   TAILSCALE private network. Log in by hand afterwards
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

# Omarchy's repo goes last, so Oberon's own repos win when both have a package. The
# keys are a copy of the ones pacman trusts on the MacBook. omarchy-keyring renews them.
add_omarchy_repo() {
  if grep -q '^\[omarchy\]' /etc/pacman.conf; then return; fi
  local key
  sudo pacman-key --add "$HERE/pacman/omarchy.gpg"
  for key in 40DFB630FF42BCFFB047046CF0134EE680CAC571 0C370F6E842C95CE724A651F8421F6BC798B6132; do
    sudo pacman-key --lsign-key "$key"
  done
  sudo cp /etc/pacman.conf "/etc/pacman.conf.bak.$(date +%s)"
  printf '\n[omarchy]\nServer = https://pkgs.omarchy.org/stable/$arch\n' | sudo tee -a /etc/pacman.conf >/dev/null
}

install_packages() {
  local pkg pkgs=()
  while read -r pkg; do
    if pacman -Si -- "$pkg" &>/dev/null; then pkgs+=("$pkg"); else warn "not in the repos, skipped: $pkg"; fi
  done < <(list "$SHARED/packages/arch.txt"; list "$HERE/packages.txt")
  # --noconfirm answers "no" to replacing a conflicting package, so nothing is removed.
  sudo pacman -S --needed --noconfirm "${pkgs[@]}"
}

# --- PACKAGES -------------------------------------------------------------------
if ! skip PACKAGES; then
  log "Pacman packages"
  if is_ps5; then sudo install -Dm644 "$HERE/pacman/ps5-boot-guard.hook" /etc/pacman.d/hooks/ps5-boot-guard.hook; fi
  add_omarchy_repo
  sudo pacman -Sy
  # Installing on top of pending upgrades is a partial upgrade, which Arch doesn't support.
  if [[ -n $(pacman -Qu | grep -v '\[ignored\]') ]]; then
    warn "Upgrades are pending. Install them the way you normally do, reboot, then re-run."
    exit 1
  fi
  install_packages
  # Lets GameMode switch the CPU to full speed while a game runs, without a password.
  if getent group gamemode >/dev/null; then sudo gpasswd -a "$USER" gamemode; fi
  if [[ -z $(xdg-settings get default-web-browser 2>/dev/null) ]]; then
    xdg-settings set default-web-browser zen.desktop || warn "could not make Zen the default browser"
  fi
fi
clone_dotfiles

# --- HYPR -----------------------------------------------------------------------
if ! skip HYPR; then
  log "Hyprland desktop"
  put_exec "$HERE/bin/oberon-display"
  # Before the configs that load it. A running shell keeps the old files open, so it
  # is restarted at the end.
  bash "$HERE/omarchy/install.sh"
  export OMARCHY_PATH=/opt/omarchy PATH=/opt/omarchy/bin:$PATH
  for f in hypr/hyprland.lua hypr/bindings.lua hypr/hypridle.conf hypr/hyprlock.conf ghostty/config \
           xdg-desktop-portal/hyprland-portals.conf; do
    put "$HERE/$f" "$HOME/.config/$f"
  done
  for f in themed/hyprlock.conf.tpl hooks/theme-set.d/kde-colours; do
    put "$HERE/omarchy/$f" "$HOME/.config/omarchy/$f"
  done
  # Tells Omarchy that Right Alt types macrons, so a short press never starts dictation.
  put "$HERE/omarchy/keyboard-layouts" "$HOME/.config/omarchy/keyboard-layouts"
  put "$HERE/omarchy/menu.jsonc" "$HOME/.config/omarchy/extensions/omarchy-menu.jsonc"
  # The MacBook's CPU and memory widget. Here it shows the temperature too.
  for f in BarWidget.qml i18n/en.json manifest.json; do
    put "$HERE/../omarchy/plugins/kmichaels.resources/$f" "$HOME/.config/omarchy/plugins/kmichaels.resources/$f"
  done
  # The shell writes to this one when you change the bar or dock, so only seed it.
  [[ -f $HOME/.config/omarchy/shell.json ]] || put "$HERE/omarchy/shell.json" "$HOME/.config/omarchy/shell.json"
  put "$HERE/xdg-terminals.list" "$HOME/.config/xdg-terminals.list"
  mkdir -p "$HOME/.local/state/omarchy/defaults"
  [[ -f $HOME/.local/state/omarchy/defaults/editor ]] || echo helix >"$HOME/.local/state/omarchy/defaults/editor"
  put "$HERE/t3code/t3code-flags.conf" "$HOME/.config/t3code-flags.conf"
  # Read when PipeWire and WirePlumber next start.
  put "$HERE/pipewire/50-sample-rates.conf" "$HOME/.config/pipewire/pipewire.conf.d/50-sample-rates.conf"
  for f in 50-bluetooth-session.conf 51-gsx-stereo.conf; do
    put "$HERE/wireplumber/$f" "$HOME/.config/wireplumber/wireplumber.conf.d/$f"
  done
  bash "$HERE/keyring/default-keyring.sh"
  sudo install -Dm644 "$HERE/session/mise-shims.sh" /etc/profile.d/mise-shims.sh
  # btop rewrites its own config, so only seed it and point it at the current theme.
  [[ -f $HOME/.config/btop/btop.conf ]] || put "$HERE/btop/btop.conf" "$HOME/.config/btop/btop.conf"
  sed -i 's/^color_theme = .*/color_theme = "current"/' "$HOME/.config/btop/btop.conf"
  mkdir -p "$HOME/.config/btop/themes"
  ln -sfn "$HOME/.local/state/omarchy/current/theme/btop.theme" "$HOME/.config/btop/themes/current.theme"
  # KDE restores the adapter's last state at login. Once it has saved "off", Bluetooth
  # goes off at every KDE login and stays off in Hyprland. Leave a choice already made.
  if command -v kwriteconfig6 >/dev/null &&
     [[ -z $(kreadconfig6 --file bluedevilglobalrc --group General --key launchState) ]]; then
    kwriteconfig6 --file bluedevilglobalrc --group General --key launchState enable
  fi
  put_exec "$HERE/bin/oberon-once"
  put_exec "$HERE/bin/oberon-pkg"
  sudo install -Dm644 -t /usr/local/share/applications "$HERE"/applications/{install,remove}-software.desktop
  # Other notification programs register themselves with D-Bus, which could start one
  # inside KDE. Point the name at KDE's own file. In Hyprland the shell takes it.
  kde=/usr/share/dbus-1/services/org.kde.plasma.Notifications.service
  if [[ -f $kde ]]; then
    mkdir -p "$HOME/.local/share/dbus-1/services"
    ln -sfn "$kde" "$HOME/.local/share/dbus-1/services/org.freedesktop.Notifications.service"
    busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig || true
  fi
  # A running session doesn't always notice changed files by itself.
  if pgrep -u "$USER" -x Hyprland >/dev/null; then
    hyprctl --instance 0 reload || true
    # Its exit status is no use here: it also fails when hyprlock holds the lock.
    omarchy-restart-shell || true
    omarchy-shell shell ping >/dev/null || warn "Omarchy's shell didn't start. Log in to Hyprland again."
  fi
  # Sets every app's colours, KDE's too. Keeps the theme you last picked.
  theme=$(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null || echo catppuccin)
  if pgrep -u "$USER" -x Hyprland >/dev/null; then
    OMARCHY_THEME_WAIT=1 omarchy-theme-set "$theme"
  else
    OMARCHY_THEME_HEADLESS=1 omarchy-theme-set "$theme"
    omarchy-hook theme-set "$theme"
  fi
fi

# --- DICTATION ------------------------------------------------------------------
# What omarchy-install-dictation-superwhisper does on the MacBook.
if ! skip DICTATION && command -v superwhisper >/dev/null; then
  log "Superwhisper"
  export OMARCHY_PATH=/opt/omarchy PATH=/opt/omarchy/bin:$PATH
  prefs=$HOME/.config/superwhisper/preferences.json
  if [[ ! -e $prefs ]]; then
    # The microphone opens only while you dictate, as on the MacBook.
    mkdir -p "$(dirname "$prefs")"
    install -m600 /dev/stdin "$prefs" <<<'{"toggleRecordingShortcut":"Ctrl+Alt+Space","pushToTalkShortcut":"","cancelRecordingShortcut":"Escape","keepMicrophoneReady":false}'
    if bash /usr/share/superwhisper/setup-user; then
      superwhisper models select offline_lite >/dev/null
      superwhisper general set linux.autoUnloadModels true >/dev/null
      for model in cohere-transcription-nano voice-detection vocabulary; do
        superwhisper models download "$model" >/dev/null
      done
    else
      warn "Superwhisper didn't start. Run: bash /usr/share/superwhisper/setup-user"
    fi
  fi
  omarchy-dictation-use superwhisper
  if pgrep -u "$USER" -x Hyprland >/dev/null; then hyprctl --instance 0 reload || true; fi
fi

# --- MODEL ----------------------------------------------------------------------
if ! skip MODEL; then
  log "Local AI model"
  models=$HOME/.local/share/models file=Qwen3.5-9B-Q4_K_M.gguf
  if [[ ! -f $models/$file ]]; then
    mkdir -p "$models"
    if curl -fL --retry 5 -C - -o "$models/$file.part" "https://huggingface.co/unsloth/Qwen3.5-9B-GGUF/resolve/main/$file" &&
       echo "03b74727a860a56338e042c4420bb3f04b2fec5734175f4cb9fa853daf52b7e8  $models/$file.part" | sha256sum -c --quiet; then
      mv "$models/$file.part" "$models/$file"
    else
      warn "The model didn't download. Re-run to continue."
    fi
  fi
  put "$HERE/model/models.ini" "$HOME/.config/oberon/models.ini"
  put "$HERE/model/oberon-model.service" "$HOME/.config/systemd/user/oberon-model.service"
  # These also hold your own providers, so only seed them.
  [[ -e $HOME/.pi/agent/models.json ]] || put "$HERE/model/pi-models.json" "$HOME/.pi/agent/models.json"
  [[ -e $HOME/.config/opencode/opencode.json ]] || put "$HERE/model/opencode.json" "$HOME/.config/opencode/opencode.json"
  systemctl --user daemon-reload
  systemctl --user enable --now oberon-model.service
fi

# --- UPKEEP ---------------------------------------------------------------------
if ! skip UPKEEP; then
  log "USB disk read-ahead, memory guard and update notice"
  sudo install -Dm644 "$HERE/disk/61-usb-disk-read-ahead.rules" /etc/udev/rules.d/61-usb-disk-read-ahead.rules
  sudo udevadm control --reload
  sudo udevadm trigger --action=change --subsystem-match=block --property-match=ID_BUS=usb
  sudo install -Dm644 "$HERE/memory/earlyoom" /etc/default/earlyoom
  sudo systemctl enable earlyoom.service
  sudo systemctl restart earlyoom.service
  # Overflow for when zram is full.
  [[ -e /swapfile ]] || sudo mkswap --file /swapfile --size 8G
  sudo install -Dm644 "$HERE/memory/swapfile.swap" /etc/systemd/system/swapfile.swap
  sudo systemctl daemon-reload
  sudo systemctl enable --now swapfile.swap
  put_exec "$HERE/bin/oberon-updates"
  for unit in oberon-updates.service oberon-updates.timer; do
    put "$HERE/updates/$unit" "$HOME/.config/systemd/user/$unit"
  done
  systemctl --user daemon-reload
  systemctl --user enable --now oberon-updates.timer
fi

# --- FAN ------------------------------------------------------------------------
if ! skip FAN && is_ps5; then
  log "Fan curve"
  put_exec "$HERE/fan/oberon-fan"
  sudo install -Dm644 "$HERE/fan/oberon-fan.service" /etc/systemd/system/oberon-fan.service
  sudo systemctl daemon-reload
  sudo systemctl enable oberon-fan.service
  sudo systemctl start oberon-fan.service || warn "The fan curve wasn't set: journalctl -u oberon-fan"
fi

# --- SESSION --------------------------------------------------------------------
if ! skip SESSION && is_ps5; then
  log "Session switching"
  put_exec "$HERE/session/ps5-session"
  put_exec "$HERE/session/steamos-session-select"
  sudo install -Dm644 "$HERE/session/ps5-hyprland-session.sh" /etc/profile.d/ps5-hyprland-session.sh
  sudo install -Dm644 "$HERE/applications/switch-to-hyprland.desktop" /usr/local/share/applications/switch-to-hyprland.desktop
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
  [[ -f $HOME/.config/ps5-default-session ]] || ps5-session default hyprland
  # After the files above, which it refers to. A broken file here would disable sudo.
  sudo visudo -cqf "$HERE/session/sudoers"
  sudo install -m440 "$HERE/session/sudoers" /etc/sudoers.d/zz-oberon
fi

# --- DOCKER ---------------------------------------------------------------------
if ! skip DOCKER; then
  log "Docker"
  # The image runs NetworkManager but also waits for systemd-networkd, which has no
  # network to manage. Docker's first start would hang on that for two minutes.
  if systemctl is-active -q NetworkManager; then sudo systemctl disable systemd-networkd-wait-online.service; fi
  sudo systemctl enable --now docker.socket
  # Unlike Omarchy. This group gives root without a password, so use "sudo docker".
  if id -nG "$USER" | grep -qw docker; then sudo gpasswd -d "$USER" docker; fi
fi

# --- TAILSCALE ------------------------------------------------------------------
if ! skip TAILSCALE; then
  log "Tailscale"
  sudo systemctl enable --now tailscaled.service
  # Oberon stays at home and asks Pi-hole directly, so the DNS buttons keep working.
  sudo tailscale set --operator="$USER" --accept-dns=false
fi

if ! skip MISE; then step_mise; fi
if ! skip DOTFILES; then step_dotfiles; fi
if ! skip BASH; then step_bash; fi

log "Done. Manual follow-ups: RUNSHEET.md, section \"Oberon (PS5, CachyOS)\""
exit 0
}
