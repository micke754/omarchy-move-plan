#!/bin/bash
# Puts Omarchy's shell, themes and commands in /opt/omarchy, from the signed omarchy and
# omarchy-settings packages. Those are never installed: they bring a bootloader, a login
# manager and system settings, which ps5-boot-guard.hook blocks.
#
#   bash cachyos/omarchy/install.sh [folder with both package files] [target folder]
#
# Both arguments are for testing. A target folder is written without sudo.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
packages=${1:-/var/cache/pacman/pkg}
target=${2:-/opt/omarchy}
as_root=(sudo)
if [[ -n ${2:-} ]]; then as_root=(); fi

if [[ -z ${1:-} ]]; then
  # Only downloads and checks the signatures. -dd: the dependencies aren't wanted.
  sudo pacman -Swdd --noconfirm omarchy/omarchy omarchy/omarchy-settings
fi
mapfile -t files < <(pacman -Sddp --print-format '%f' omarchy/omarchy omarchy/omarchy-settings)

work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
# A package version can hold a colon, which tar would take for a remote host.
# usr/share/omarchy/bin only holds links to usr/bin, so take the files themselves.
for file in "${files[@]}"; do
  tar --force-local -xf "$packages/$file" -C "$work" --exclude usr/share/omarchy/bin
done
tree=$work/usr/share/omarchy
# For pkg-drift.sh.
version=$(pacman -Sddp --print-format '%v' omarchy/omarchy)
echo "$version" >"$tree/oberon-version"
mkdir "$tree/bin"
cp -P "$work"/usr/bin/omarchy* "$tree/bin/"

# Left out: everything that changes packages, boot, drives, logins or root's files.
# Oberon has its own way to do those, or must not do them at all.
(
  cd "$tree/bin"
  rm -f omarchy-{apply,boot,channel,dev,drive,hibernation,install,kernel,migrate,n1x,plymouth,provision,refresh,reinstall,remove,setup,snapshot,sudo,update,upgrade,windows}{,-*} \
    omarchy-pkg-{add,aur,defaults,drop,install,remove}* omarchy-system* omarchy-locale* omarchy-region-set \
    omarchy-dns omarchy-camera* omarchy-powerprofiles* omarchy-battery* omarchy-realtime* omarchy-lifecycle* \
    omarchy-hyprland-monitor-{clamshell,internal,internal-mirror,layout,watch} omarchy-brightness-{display-,keyboard}* \
    omarchy-device-{gpu,keyboard}* omarchy-crash-watch omarchy-toggle-{hybrid-gpu,suspend,crash-capture} \
    omarchy-theme-set-{browser-policy,splash-*}
)
# The launcher's own "remove this app". It asks first, and the pacman guard applies.
cp -P "$work"/usr/bin/omarchy-remove-launcher-entry "$tree/bin/"
rm -rf "${tree:?}/install" "${tree:?}/migrations" "${tree:?}/etc-overrides"

# Oberon's versions of the commands that would touch the screen, the session or root.
install -m755 "$HERE"/bin/* "$HERE/../../shared/omarchy/omarchy-dns" "$tree/bin/"

# Small edits to Omarchy's files. A new version may have reworded one: say so and go on.
edit() {
  local file=$tree/$1 old=$2 new=$3 text
  text=$(<"$file")
  if [[ $text != *"$old"* ]]; then
    echo "!!  $1 changed in Omarchy, so an edit for Oberon no longer fits: $old" >&2
    return
  fi
  printf '%s\n' "${text//"$old"/"$new"}" >"$file"
}
# 1.33x is the scale this 27-inch 1440p monitor uses.
edit shell/plugins/panels/monitor/Panel.qml '["1", "1.25", "1.6",' '["1", "1.25", "1.33", "1.6",'
# Pi-hole runs on the Raspberry Pi at home. shared/omarchy/omarchy-dns does the switching.
edit shell/plugins/panels/network/Panel.qml '["DHCP", "Cloudflare", "Google", "Custom"]' '["DHCP", "Pi-hole", "Cloudflare", "Google"]'
# The HDMI chip is only known to work at 1440p, so offer its refresh rates and no other size.
edit bin/omarchy-monitor-state 'availableModes:(.availableModes // [])' \
  'availableModes:[(.availableModes // [])[] | select(startswith("2560x1440@"))]'
# Ghostty follows the GTK text size here, so instead of its font size, save ours.
# shellcheck disable=SC2016
edit bin/omarchy-display-text-size 'set_terminal_size "$(term_pt_for "$size")"' 'oberon-display text "$size"'
# shellcheck disable=SC2016
edit bin/omarchy-display-text-size 'set_terminal_size "$TERM_DEFAULT_PT"' 'oberon-display text 12'
# Show the audio codec beside the battery level of a connected Bluetooth device. The tracker
# is needed because Quickshell only fills in a node's properties while something tracks it.
bluetooth=shell/plugins/panels/bluetooth/Panel.qml
edit $bluetooth '  function setDefaultAudioSink(sink) {' '  PwObjectTracker { objects: root.opened ? root.audioSinks() : [] }

  function codecLabel(device) {
    var codec = String(Model.nodeProps(bluetoothAudioSink(device))["api.bluez5.codec"] || "")
    var names = { sbc_xq: "SBC-XQ", aptx: "aptX", aptx_hd: "aptX HD", aptx_ll: "aptX LL", msbc: "mSBC", opus_g: "Opus" }
    return names[codec] || codec.toUpperCase().replace(/_/g, " ")
  }

  function setDefaultAudioSink(sink) {'
edit $bluetooth '        if (dev.batteryAvailable) return Commons.I18n.formatNumber(Math.round(dev.battery * 100)) + "%"' \
  '        var codec = root.codecLabel(dev)
        if (dev.batteryAvailable) return Commons.I18n.formatNumber(Math.round(dev.battery * 100)) + "%" + (codec ? " · " + codec : "")
        if (codec) return codec'

# The menu has one entry per line. Keep the ones that work here. menu.jsonc adds ours.
python3 -I - "$tree/default/omarchy/omarchy-menu.jsonc" "$HERE/menu-hidden.txt" <<'PY'
import re, sys
menu, hidden_file = sys.argv[1:]
hidden = [l.strip() for l in open(hidden_file) if l.strip() and not l.startswith("#")]
kept = []
for line in open(menu, encoding="utf-8"):
    entry = re.match(r'\s*"([a-z0-9.-]+)":', line)
    if entry and any(entry[1] == h or entry[1].startswith(h + ".") for h in hidden):
        continue
    kept.append(line)
open(menu, "w", encoding="utf-8").writelines(kept)
PY

# Turning the screen off can leave the PS5's HDMI chip without a picture.
if grep -rnE 'dpms\(' "$tree/bin" "$tree/shell"; then
  echo "This Omarchy version can turn the screen off (above). Not installed: replace those commands first." >&2
  exit 1
fi

"${as_root[@]}" rm -rf "${target:?}.new" "${target:?}.old"
"${as_root[@]}" cp -r --no-preserve=ownership "$tree" "$target.new"
if [[ -e $target ]]; then "${as_root[@]}" mv "$target" "$target.old"; fi
"${as_root[@]}" mv "$target.new" "$target"
"${as_root[@]}" rm -rf "${target:?}.old"
if [[ -z ${2:-} ]]; then
  # The bar's own icons.
  sudo install -Dm644 -t /usr/local/share/fonts/omarchy "$work"/usr/share/fonts/omarchy/*
  fc-cache
fi
echo "Omarchy $version is in $target"
