# /etc/profile.d/ps5-hyprland-session.sh: boot default and Hyprland for tty1.
#
# Sorts before the image's ps5-tty-session.sh, which keeps starting Plasma and
# Gaming Mode. A separate file, because the PS5 updater patches that one.
# Sourced by every login shell: outside tty1 it must do nothing.

_ps5_hyprland_session() {
  [ "$(tty 2>/dev/null)" = /dev/tty1 ] || return 0
  [ -z "${WAYLAND_DISPLAY-}${DISPLAY-}" ] || return 0

  local config=${XDG_CONFIG_HOME:-$HOME/.config}
  local next=$config/ps5-next-session booted=/tmp/ps5-session-booted-$(id -u)
  local log=/tmp/ps5-hyprland-session.log session i rv=0

  # The image writes "gamescope" whenever Plasma exits, shutdown included, so
  # without this a restart from KDE comes back in Gaming Mode. /tmp is a tmpfs.
  if [ ! -e "$booted" ]; then
    : >"$booted"
    cat "$config/ps5-default-session" 2>/dev/null >"$next" || echo plasma >"$next"
  fi

  read -r session <"$next" 2>/dev/null
  [ "$session" = hyprland ] || return 0

  # Whatever happens to Hyprland, the next login on tty1 is KDE.
  echo plasma >"$next"
  command -v uwsm >/dev/null && command -v Hyprland >/dev/null || return 0

  # Wait until the previous compositor has let go of the GPU (max 10 s).
  i=0
  while [ $i -lt 20 ]; do
    if ! pgrep -u "$(id -u)" -x 'gamescope|gamescope-wl|kwin_wayland|Xwayland' >/dev/null 2>&1 &&
       [ "$(loginctl show-session "${XDG_SESSION_ID-}" -p Active --value 2>/dev/null)" = yes ]; then
      break
    fi
    sleep 0.5; i=$((i + 1))
  done
  sleep 1

  export LIBSEAT_BACKEND=logind
  echo "$(date) starting Hyprland after $i waits" >>"$log"
  # -g -1: the image boots to multi-user.target, so graphical.target never comes.
  uwsm start -g -1 -e -D Hyprland hyprland.desktop >>"$log" 2>&1 || rv=$?
  echo "$(date) Hyprland ended, status $rv" >>"$log"
  # End this login. getty logs in again and starts KDE.
  exit 0
}
_ps5_hyprland_session
unset -f _ps5_hyprland_session
