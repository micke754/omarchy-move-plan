#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" OMARCHY_PATH="$tmp/omarchy" PATH="$tmp/bin:$PATH"
mkdir -p "$HOME/.config/omarchy" "$OMARCHY_PATH/config/omarchy" "$tmp/bin"
printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/omarchy-shell"
chmod +x "$tmp/bin/omarchy-shell"
config="$HOME/.config/omarchy/shell.json"

printf '%s\n' '{"bar":{"position":"bottom"},"idle":{"lock":900},"dock":{"visibility":"hidden"},"plugins":["keep"]}' >"$config"
chmod 600 "$config"
bash "$ROOT/omarchy/bar/restore.sh"
jq -e --slurpfile saved "$ROOT/omarchy/bar/bar.json" '
  .bar == $saved[0] and .idle.lock == 900 and .dock.visibility == "hidden" and .plugins == ["keep"]
' "$config" >/dev/null
[[ $(stat -c %a "$config") == 600 ]]
backups=("$config".bak.*)
[[ ${#backups[@]} == 1 ]]
jq -e '.bar.position == "bottom"' "${backups[0]}" >/dev/null

before=$(sha256sum "$config")
bash "$ROOT/omarchy/bar/restore.sh"
[[ $(sha256sum "$config") == "$before" ]]
backups=("$config".bak.*)
[[ ${#backups[@]} == 1 ]]

rm "$config"
printf '%s\n' '{"version":1,"bar":{},"idle":{"lock":300}}' >"$OMARCHY_PATH/config/omarchy/shell.json"
bash "$ROOT/omarchy/bar/restore.sh"
jq -e --slurpfile saved "$ROOT/omarchy/bar/bar.json" '.bar == $saved[0] and .idle.lock == 300' "$config" >/dev/null

printf '%s\n' '{"bar":{"position":"left"},"idle":{"lock":123}}' >"$tmp/linked.json"
rm "$config"
ln -s "$tmp/linked.json" "$config"
bash "$ROOT/omarchy/bar/restore.sh"
[[ -L $config ]]
jq -e --slurpfile saved "$ROOT/omarchy/bar/bar.json" '.bar == $saved[0] and .idle.lock == 123' "$tmp/linked.json" >/dev/null
backups=("$config".bak.*)
[[ ${#backups[@]} == 2 && -f ${backups[1]} && ! -L ${backups[1]} ]]
jq -e '.bar.position == "left"' "${backups[1]}" >/dev/null

printf 'Bar restore checks passed.\n'
