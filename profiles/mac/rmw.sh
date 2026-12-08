#!/usr/bin/env bash
# deps: init

source "$SETUP_TOOLS/symlink.sh"
source "$SETUP_TOOLS/brew.sh"

install_rmw() {
  brew_reinstall rmw
}

configure_rmw() {
  mkdir -p "$HOME/.waste" "$HOME/.config"
  safe_symlink "$SETUP_DOTFILES/rmw/rmwrc" "$HOME/.config/rmwrc"
}

install_rmw
configure_rmw
