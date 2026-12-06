#!/usr/bin/env bash
# deps: kitty

source "$SETUP_TOOLS/symlink.sh"
source "$SETUP_TOOLS/brew.sh"

brew_install() {
  brew_reinstall --cask nikitabobko/tap/aerospace
}

setup_aerospace() {
  safe_symlink "$SETUP_DOTFILES/aerospace/aerospace.toml" "$HOME/.aerospace.toml"
}

brew_install
setup_aerospace
