#!/bin/bash
# Turns on key-only SSH and the firewall, with a way back. bootstrap.sh never runs this.
#   lockdown.sh check   what would happen, changes nothing
#   lockdown.sh try     turns both on. They go off again after 10 minutes
#   lockdown.sh keep    keeps them. Only works from a new SSH login that used a key
#   lockdown.sh undo    turns both off
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
sshd_file=/etc/ssh/sshd_config.d/00-oberon.conf
timer=oberon-lockdown-undo

fail() { echo "!!  $*" >&2; exit 1; }

check() {
  # sshd ignores the keys if others can write to the file or the folders above it.
  local keys=$HOME/.ssh/authorized_keys path
  ssh-keygen -lf "$keys" 2>/dev/null || fail "No SSH key in $keys yet. From the other computer: ssh-copy-id $USER@$(uname -n).local"
  for path in "$HOME" "$HOME/.ssh" "$keys"; do
    if [[ -n $(find "$path" -maxdepth 0 -perm /022) ]]; then fail "Others can write to $path, so sshd would ignore the key: chmod go-w $path"; fi
  done
  sudo nft -c -f "$HERE/firewall.nft" || fail "The firewall rules don't load."
}

undo() {
  sudo systemctl disable --now oberon-firewall.service 2>/dev/null || true
  sudo rm -f "$sshd_file" /etc/systemd/system/oberon-firewall.service /etc/oberon/firewall.nft
  sudo systemctl daemon-reload
  sudo systemctl reload sshd.service
  sudo systemctl stop "$timer.timer" 2>/dev/null || true
}

case ${1:-} in
  check) check; echo "Ready for: lockdown.sh try" ;;
  try)
    check
    # First the way back, which needs none of these files to still be there.
    sudo systemctl stop "$timer.timer" 2>/dev/null || true
    sudo systemd-run --quiet --collect --unit "$timer" --on-active=10min /bin/bash -c \
      "rm -f $sshd_file; systemctl reload sshd.service; systemctl stop oberon-firewall.service"
    trap 'echo "Something failed, going back." >&2; undo' ERR
    sudo install -Dm644 "$HERE/sshd.conf" "$sshd_file"
    sudo install -Dm644 "$HERE/firewall.nft" /etc/oberon/firewall.nft
    sudo install -Dm644 "$HERE/oberon-firewall.service" /etc/systemd/system/oberon-firewall.service
    sudo systemctl daemon-reload
    sudo sshd -t
    sudo systemctl reload sshd.service
    sudo systemctl restart oberon-firewall.service
    trap - ERR
    echo "On for 10 minutes. Keep this window open. From the other computer, log in with ssh"
    echo "again, then run there: bash $HERE/lockdown.sh keep"
    ;;
  keep)
    grep -qs '^publickey ' "${SSH_USER_AUTH:-/dev/null}" ||
      fail "Run this from a new SSH login with a key, made after \"try\". That proves you can still get in."
    sudo test -f "$sshd_file" || fail "The 10 minutes are over. Run \"try\" again."
    sudo systemctl enable oberon-firewall.service
    sudo systemctl stop "$timer.timer"
    echo "Kept. Both stay on after a restart." ;;
  undo) undo; echo "Both are off." ;;
  *) sed -n '3,6s/^# \{0,1\}//p' "$0" >&2; exit 2 ;;
esac
