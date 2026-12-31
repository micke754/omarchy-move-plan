#!/bin/bash
# Install kmichaels.network: Omarchy's own network panel with a Pi-hole DNS button.
# It is a copy, so Omarchy updates leave it alone. Run this again after one to pick up
# their changes to the panel. It is what `omarchy plugin clone` makes, but repeatable.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/../../shared/steps.sh"
panel=${OMARCHY_PATH:-/usr/share/omarchy}/shell/plugins/panels/network
dest=${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/kmichaels.network
dns=$HOME/.local/lib/omarchy-move-plan/omarchy-dns

put "$HERE/../../shared/omarchy/omarchy-dns" "$dns"
chmod +x "$dns"

work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
cp -L "$panel"/* "$work/"
# clonedFrom sends Omarchy's shortcuts for the built-in panel to this one.
jq '.id = "kmichaels.network" | .name = "My Network" | .barWidget.displayName = "My Network" |
  .omarchy.clonedFrom = "omarchy.network"' "$panel/manifest.json" >"$work/manifest.json"

providers='["DHCP", "Cloudflare", "Google", "Custom"]' command='var command = "omarchy-dns"'
text=$(<"$panel/Panel.qml")
if [[ $text == *"$providers"* && $text == *"$command"* ]]; then
  text=${text//"$providers"/'["DHCP", "Pi-hole", "Cloudflare", "Google"]'}
  # shellcheck disable=SC2016
  text=${text//"$command"/'var command = "$HOME/.local/lib/omarchy-move-plan/omarchy-dns"'}
  printf '%s\n' "$text" >"$work/Panel.qml"
else
  warn "Omarchy's network panel changed, so it has no Pi-hole button. Update $0"
fi

for file in "$work"/*; do put "$file" "$dest/${file##*/}"; done
