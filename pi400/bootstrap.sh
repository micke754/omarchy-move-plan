#!/bin/bash
# Sets up pi400, a Raspberry Pi 400 on Raspberry Pi OS Lite (Debian 13, 64-bit).
# It runs without a screen. RUNSHEET.md says how to flash the card and copy this over.
#
#   bash ~/omarchy-move-plan/pi400/bootstrap.sh
#
# Safe to run again. Skip a step with SKIP_<STEP>=1:
#   TAILSCALE  private network, from Tailscale's own apt repo
#   PIHOLE     DNS server that blocks ads. Devices use it only once you point them at it
set -euo pipefail

{

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/../shared/steps.sh"

[[ $EUID != 0 ]] || { echo "Run this as your normal user, not with sudo." >&2; exit 1; }
[[ $(. /etc/os-release && echo "$VERSION_CODENAME") == trixie && $(dpkg --print-architecture) == arm64 ]] ||
  { echo "This target is 64-bit Raspberry Pi OS based on Debian 13 (trixie) only." >&2; exit 1; }
sudo -v

# --- TAILSCALE ------------------------------------------------------------------
if ! skip TAILSCALE; then
  log "Tailscale"
  key=/usr/share/keyrings/tailscale-archive-keyring.gpg
  if [[ ! -s $key ]]; then
    tmp=$(mktemp)
    curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.noarmor.gpg -o "$tmp"
    sudo install -Dm644 "$tmp" "$key"
    rm "$tmp"
  fi
  tmp=$(mktemp)
  echo "deb [signed-by=$key] https://pkgs.tailscale.com/stable/debian trixie main" >"$tmp"
  sudo install -m644 "$tmp" /etc/apt/sources.list.d/tailscale.list
  rm "$tmp"
  sudo apt-get update
  sudo apt-get install -y tailscale
  # The Pi will be the DNS server, so it must not take its own DNS from Tailscale.
  sudo tailscale set --accept-dns=false
  if ! tailscale status &>/dev/null; then
    echo "Open the link below to add this machine to your Tailscale network."
    sudo tailscale up --accept-dns=false
  fi
  tailscale status
fi

# --- PIHOLE ---------------------------------------------------------------------
PIHOLE_VERSION=v6.7
PIHOLE_COMMIT=f961c0b318cbfdb2e3e628e2f60c35952a915968
BLOCKLIST=https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts

pihole_set() { sudo pihole-FTL --config "$1" "$2" >/dev/null; }

if ! skip PIHOLE; then
  log "Pi-hole"
  if ! command -v pihole-FTL >/dev/null; then
    sudo apt-get install -y git
    tmp=$(mktemp -d)
    git -c advice.detachedHead=false clone -q --depth 1 --branch "$PIHOLE_VERSION" https://github.com/pi-hole/pi-hole.git "$tmp"
    [[ $(git -C "$tmp" rev-parse HEAD) == "$PIHOLE_COMMIT" ]] ||
      { echo "Pi-hole $PIHOLE_VERSION is not the commit that was reviewed." >&2; exit 1; }
    # The installer asks questions unless a config already exists. It then also skips
    # the blocklist and the web password, so both are set below.
    sudo install -d -m755 /etc/pihole
    sudo touch /etc/pihole/pihole.toml
    sudo bash "$tmp/automated install/basic-install.sh" --unattended
    rm -rf "$tmp"
  fi

  pihole_set dns.upstreams '[ "9.9.9.9", "149.112.112.112" ]'
  # The default answers only the home network, and Tailscale devices are outside it.
  # Never forward port 53 to the Pi: anyone could then use it.
  pihole_set dns.listeningMode ALL
  # systemd-timesyncd already keeps the clock.
  for k in ntp.ipv4.active ntp.ipv6.active ntp.sync.active; do pihole_set "$k" false; done

  if [[ -z $(sudo pihole-FTL --config webserver.api.pwhash) ]]; then
    sudo pihole setpassword "$(openssl rand -hex 24)" >/dev/null
    echo "The web page is locked with a random password. Set your own: sudo pihole setpassword"
  fi

  count() { sudo pihole-FTL sqlite3 /etc/pihole/gravity.db "SELECT count(*) FROM $1;"; }
  sudo test -s /etc/pihole/gravity.db || sudo /opt/pihole/gravity.sh --newdb
  if [[ $(count adlist) == 0 ]]; then sudo /opt/pihole/gravity.sh --addadlist "$BLOCKLIST"; fi
  if [[ $(count gravity) == 0 ]]; then sudo pihole -g; fi
  # Changing a setting can restart it, so give it a moment.
  for _ in {1..20}; do
    if sudo pihole status | grep 'listening on port 53' >/dev/null; then break; fi
    sleep 1
  done
  sudo pihole status
fi

exit
}
