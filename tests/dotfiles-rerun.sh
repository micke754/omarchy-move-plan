#!/bin/bash
# Running the dotfiles step twice must leave the Dotfiles repo untouched. stow links
# whole folders, so on a second run each file in ~ already is the file in the repo.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME=$tmp/home DOTFILES_DIR=$tmp/home/Dotfiles STOW_PACKAGES="app"
mkdir -p "$DOTFILES_DIR/app/.config/app" "$HOME/.config/app"
echo mine >"$DOTFILES_DIR/app/.config/app/config"
echo default >"$HOME/.config/app/config"
# No existing folder for this one, so stow links the folder itself.
mkdir -p "$DOTFILES_DIR/app/.config/linked"
echo mine >"$DOTFILES_DIR/app/.config/linked/config"

source "$root/shared/steps.sh"
step_dotfiles >/dev/null
sleep 1
step_dotfiles >/dev/null

for name in app linked; do
  [[ -f $DOTFILES_DIR/app/.config/$name/config ]] || { echo "FAIL: $name/config was moved out of the repo" >&2; exit 1; }
  [[ $HOME/.config/$name/config -ef $DOTFILES_DIR/app/.config/$name/config ]] || { echo "FAIL: ~/.config/$name/config is not the repo file" >&2; exit 1; }
done
[[ $(cat "$HOME"/.config-before-dotfiles-*/.config/app/config) == default ]] || { echo "FAIL: the default was not backed up once" >&2; exit 1; }
echo "Dotfiles re-run checks passed."
