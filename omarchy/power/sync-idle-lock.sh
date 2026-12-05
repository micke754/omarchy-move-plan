#!/bin/bash
# Keep Omarchy's lock timeout in sync with the current power source.
set -euo pipefail

config=${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/shell.json
[[ -f $config ]] || exit 0

lock=300
if omarchy-power-present; then
  lock=900
fi

# Don't rewrite the file or wake the shell's config watcher if nothing changed.
current=$(jq -r '.idle.lock' "$config")
[[ $current != "$lock" ]] || exit 0

# Keep unrelated settings and replace atomically so the shell never reads partial JSON.
tmp=$(mktemp -- "${config}.tmp.XXXXXXXX")
trap 'rm -f -- "$tmp"' EXIT
jq --argjson lock "$lock" '.idle.lock = $lock' "$config" >"$tmp"
chmod --reference="$config" "$tmp"
mv -T -- "$tmp" "$config"
