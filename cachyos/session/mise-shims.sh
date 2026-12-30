# /etc/profile.d/mise-shims.sh: puts mise's tools and ~/.local/bin on the PATH of
# the whole desktop, so an editor started from a shortcut finds its language servers.
case ":$PATH:" in
  *":$HOME/.local/share/mise/shims:"*) ;;
  *) [ "$(id -u)" = 0 ] || export PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:$PATH" ;;
esac
