#!/bin/bash
# pkg-drift.sh: compare Oberon with the lists in this repo.
#
#   bash ~/omarchy-move-plan/cachyos/pkg-drift.sh
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/../shared/steps.sh"
export LC_ALL=C

ours=$({ list "$SHARED/packages/arch.txt"; list "$HERE/packages.txt"; } | sort -u)
image=$(list "$HERE/packages-image.txt")

echo "== Installed by hand, not in a list (add to cachyos/packages.txt or remove):"
comm -13 <(printf '%s\n' "$ours" "$image" | sort -u) <(pacman -Qqe | sort -u) | sed 's/^/  + /'
echo
echo "== In a list, not installed:"
comm -23 <(echo "$ours") <(pacman -Qq | sort -u) | sed 's/^/  - /'
echo
echo "== From outside the pacman repos (AUR or a downloaded package):"
pacman -Qqm | { grep -vx linux-ps5 || true; } | sed 's/^/  ! /'
echo
echo "== Flatpak apps (not restored by bootstrap):"
flatpak list --app --columns=application 2>/dev/null | sed 's/^/  ! /'
echo
echo "== mise:"
mise_drift
