#!/bin/bash
# Tries Oberon's firewall and SSH settings in a private network, away from the real
# ones. Needs no root and changes nothing.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
S=$ROOT/cachyos/security
fail() { echo "FAIL: $*" >&2; exit 1; }

if [[ ${1:-} != inside ]]; then
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT

  # --- SSH: a key gets in, a password isn't even offered ---
  ssh-keygen -qt ed25519 -N '' -f "$tmp/host"
  ssh-keygen -qt ed25519 -N '' -f "$tmp/key"
  port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
  printf '%s\n' "Include $S/sshd.conf" "PasswordAuthentication yes" "ListenAddress 127.0.0.1:$port" \
    "HostKey $tmp/host" "AuthorizedKeysFile $tmp/key.pub" "StrictModes no" "UsePAM no" "PidFile none" >"$tmp/sshd_config"
  /usr/bin/sshd -t -f "$tmp/sshd_config"
  /usr/bin/sshd -D -e -f "$tmp/sshd_config" 2>"$tmp/sshd.log" &
  sshd=$!
  trap 'kill $sshd 2>/dev/null; rm -rf -- "$tmp"' EXIT
  sleep 1
  login() { ssh -F none -p "$port" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o IdentityAgent=none -o BatchMode=yes "$@"; }
  # shellcheck disable=SC2016
  login -i "$tmp/key" 127.0.0.1 'bash -c "cat \$SSH_USER_AUTH"' 2>"$tmp/ssh.log" | grep -q '^publickey ' || { cat "$tmp"/ssh*.log; fail "a login with a key"; }
  if login -o IdentitiesOnly=yes -i "$tmp/none" 127.0.0.1 true 2>"$tmp/refused"; then fail "a login without a key worked"; fi
  grep -q 'Permission denied (publickey)' "$tmp/refused" || { cat "$tmp/refused"; fail "something other than a key is offered"; }

  unshare -rmn bash "$0" inside "$tmp"
  echo "ok: SSH, firewall and lockdown.sh"
  exit
fi

# --- in the private network ---
tmp=$2
mount --make-rprivate /
sleep 60 & other=$!
unshare -n sleep 60 & peer=$!
trap 'kill $other $peer 2>/dev/null' EXIT
for _ in {1..50}; do [[ $(readlink /proc/$peer/ns/net) != $(readlink /proc/$$/ns/net) ]] && break; sleep 0.1; done
ip link add home type veth peer name eth0 netns $peer
ip link set lo up; ip link set home up
ip addr add 192.168.77.1/24 dev home; ip addr add 203.0.113.1/24 dev home
nsenter -t $peer -n sh -c 'ip link set lo up; ip link set eth0 up; ip addr add 192.168.77.2/24 dev eth0; ip addr add 203.0.113.2/24 dev eth0'

serve='
import socket, sys, threading, time
for port in map(int, sys.argv[1:]):
    s = socket.create_server(("0.0.0.0", port)); threading.Thread(target=lambda s=s: [s.accept() for _ in iter(int, 1)], daemon=True).start()
print("up", flush=True); time.sleep(50)'
python3 -Ic "$serve" 22 3773 1716 27036 27040 5432 8080 >"$tmp/up" & s1=$!
nsenter -t $peer -n python3 -Ic "$serve" 443 >"$tmp/up2" & s2=$!
trap 'kill $other $peer $s1 $s2 2>/dev/null' EXIT
for _ in {1..50}; do [[ -s $tmp/up && -s $tmp/up2 ]] && break; sleep 0.1; done
reach='
import socket, sys
s = socket.socket(); s.settimeout(0.7); s.bind((sys.argv[1], 0))
sys.exit(s.connect_ex((sys.argv[2], int(sys.argv[3]))) != 0)'
from_peer() { nsenter -t $peer -n python3 -Ic "$reach" "$@"; }

from_peer 203.0.113.2 203.0.113.1 5432 || fail "the test network itself"
nft add table inet docker_stands_in
nft -f "$S/firewall.nft"
nft -f "$S/firewall.nft" # loading it twice is fine
nft list table inet docker_stands_in >/dev/null || fail "other tables were removed"
for port in 22 3773 1716 27036 27040; do
  from_peer 192.168.77.2 192.168.77.1 $port || fail "home network can't reach port $port"
  if from_peer 203.0.113.2 203.0.113.1 $port; then fail "the internet can reach port $port"; fi
done
for port in 5432 8080; do
  if from_peer 192.168.77.2 192.168.77.1 $port; then fail "home network can reach port $port"; fi
done
python3 -Ic "$reach" 127.0.0.1 127.0.0.1 5432 || fail "this machine can't reach itself"
python3 -Ic "$reach" 203.0.113.1 203.0.113.2 443 || fail "outgoing connections"
nft destroy table inet oberon

# --- lockdown.sh, with a copy of /etc and stand-ins for sudo and systemd ---
mkdir -p "$tmp/etc/ssh/sshd_config.d" "$tmp/etc/systemd/system" "$tmp/bin" "$tmp/home/.ssh"
cp /etc/{passwd,group,nsswitch.conf,protocols,services} "$tmp/etc/"
printf 'Include /etc/ssh/sshd_config.d/*.conf\nPasswordAuthentication yes\nHostKey %s\n' "$tmp/host" >"$tmp/etc/ssh/sshd_config"
mount --bind "$tmp/etc" /etc
# sshd wants root to own this one, and here root is only a stand-in.
mkdir -m755 "$tmp/empty"; mount --bind "$tmp/empty" /usr/share/empty.sshd
printf '#!/bin/sh\nexec "$@"\n' >"$tmp/bin/sudo"
printf '#!/bin/sh\necho "$(basename "$0") $*" >>"%s/calls"\n' "$tmp" | tee "$tmp/bin/systemctl" >"$tmp/bin/systemd-run"
chmod +x "$tmp"/bin/*
export PATH=$tmp/bin:$PATH HOME=$tmp/home
unset SSH_USER_AUTH
conf=/etc/ssh/sshd_config.d/00-oberon.conf
lockdown() { bash "$S/lockdown.sh" "$@" >"$tmp/out" 2>&1; }

if lockdown try; then fail "try went ahead without an SSH key"; fi
[[ ! -e $conf && ! -e $tmp/calls ]] || fail "try changed something without an SSH key"
cp "$tmp/key.pub" "$HOME/.ssh/authorized_keys"
chmod 700 "$HOME/.ssh"; chmod 755 "$HOME"; chmod 600 "$HOME/.ssh/authorized_keys"
lockdown check || { cat "$tmp/out"; fail "check"; }
[[ ! -e $conf && ! -e $tmp/calls ]] || fail "check changed something"
lockdown try || { cat "$tmp/out"; fail "try"; }
grep -vx -m1 'systemctl stop oberon-lockdown-undo.timer' "$tmp/calls" | grep -q '^systemd-run .*10min' || fail "the way back isn't set first"
[[ -e $conf && -e /etc/oberon/firewall.nft ]] || fail "try didn't put the files in place"
if lockdown keep; then fail "keep worked without a login that used a key"; fi
echo "publickey ssh-ed25519 AAAA" >"$tmp/auth"
SSH_USER_AUTH=$tmp/auth lockdown keep || { cat "$tmp/out"; fail "keep"; }
grep -q 'enable oberon-firewall' "$tmp/calls" && grep -q 'stop oberon-lockdown-undo.timer' "$tmp/calls" || fail "keep"
lockdown undo || { cat "$tmp/out"; fail "undo"; }
[[ ! -e $conf && ! -e /etc/oberon/firewall.nft ]] || fail "undo left files behind"
# A broken file must be taken back at once.
printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/sshd"; chmod +x "$tmp/bin/sshd"
if lockdown try; then fail "try accepted a broken SSH file"; fi
[[ ! -e $conf ]] || fail "a broken SSH file stayed"
