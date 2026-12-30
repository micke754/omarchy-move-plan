#!/bin/bash
# Creates the same default keyring as Omarchy: one without a password, because
# autologin gives nothing to unlock it with. Apps' saved sign-ins go in here.
set -euo pipefail
umask 077

dir=$HOME/.local/share/keyrings
mkdir -p "$dir"
# Never replace either file: they hold the user's saved sign-ins and choice.
[[ -e $dir/Default_keyring.keyring ]] || cat >"$dir/Default_keyring.keyring" <<EOF
[keyring]
display-name=Default keyring
ctime=$(date +%s)
mtime=0
lock-on-idle=false
lock-after=false
EOF
[[ -e $dir/default ]] || echo Default_keyring >"$dir/default"
