# Read by zsh at login, before .zshrc. zsh does not read ~/.profile.

# Start sway after a login on the first console.
if [[ -z $WAYLAND_DISPLAY && $XDG_VTNR == 1 ]] && command -v sway >/dev/null; then
  exec sway
fi
