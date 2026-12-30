#!/bin/bash
# pkg-drift.sh: compare Oberon with the lists in this repo.
#
#   bash ~/omarchy-move-plan/cachyos/pkg-drift.sh
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/../shared/steps.sh"
export LC_ALL=C

ours=$({ list "$SHARED/packages/arch.txt"; list "$HERE/packages.txt"; } | sed 's|.*/||' | sort -u)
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
echo "== Omarchy's shell (run cachyos/bootstrap.sh to update):"
ours=$(cat /opt/omarchy/oberon-version 2>/dev/null || echo none)
latest=$(pacman -Sddp --print-format '%v' omarchy/omarchy)
if [[ $ours != "$latest" ]]; then echo "  /opt/omarchy has $ours, the repo has $latest"; fi
if [[ $(pacman -Q quickshell) != "$(pacman -Sddp --print-format '%n %v' omarchy/quickshell)" ]]; then
  echo "  quickshell isn't the build from Omarchy's repo"
fi
echo
echo "== Flatpak apps (not restored by bootstrap):"
flatpak list --app --columns=application 2>/dev/null | sed 's/^/  ! /'
echo
echo "== mise:"
mise_drift
