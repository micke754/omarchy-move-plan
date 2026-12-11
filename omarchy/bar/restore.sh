#!/bin/bash
# Restore the saved bar without replacing the shell's other settings.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OMARCHY_PATH=${OMARCHY_PATH:-/usr/share/omarchy}
source omarchy-shell-config

if jq -e --slurpfile saved "$HERE/bar.json" '.bar == $saved[0]' "$(source_file)" >/dev/null; then
  exit 0
fi

if [[ -f $CONFIG_FILE ]]; then
  cp -pL -- "$CONFIG_FILE" "$CONFIG_FILE.bak.$(date +%s%N)"
fi
commit '.bar = $saved[0]' --slurpfile saved "$HERE/bar.json"
