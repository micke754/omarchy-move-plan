#!/bin/bash
# pkg-drift.sh: compare what's installed with the text files.
#
#   bash ~/omarchy-move-plan/omarchy/pkg-drift.sh
#
# Shows:
#   + installed by hand but not in packages/*.txt (or Omarchy's defaults)
#   - listed in packages/*.txt but not installed
#   mise: tools in config.toml that aren't installed (and the reverse)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
list() { sed -e 's/[[:space:]]*#.*$//' -e '/^[[:space:]]*$/d' "$1"; }

local_packages() { awk -F= '$1 == "pkgname" {print $2}' "$HERE"/packages/*/PKGBUILD; }
wanted=$( { for f in "$HERE"/packages/*.txt "$HERE/../shared/packages/arch.txt"; do list "$f"; done; local_packages; omarchy-pkg-defaults; } | sort -u)
installed=$(pacman -Qqe | sort -u)

echo "== Installed explicitly, not in any list (add to packages/*.txt or remove):"
comm -13 <(echo "$wanted") <(echo "$installed") | sed 's/^/  + /'
echo
echo "== Day-one packages (repo, AUR and local), not installed:"
comm -23 <( { list "$HERE/../shared/packages/arch.txt"; list "$HERE/packages/pacman.txt"; list "$HERE/packages/aur.txt"; local_packages; } | sort -u) <(pacman -Qq | sort -u) | sed 's/^/  - /'
echo
echo "== mise:"
mise ls --missing 2>/dev/null | sed 's/^/  missing: /' || true
mise outdated --bump 2>/dev/null | sed 's/^/  newer available: /' || true
