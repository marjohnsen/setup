#!/usr/bin/env bash
# deps: init

set -e

source "$SETUP_TOOLS/symlink.sh"

install_rmw() {
  local repo="theimpossibleastronaut/rmw"
  local tag deb url tmp_dir

  tag=$(curl -fsSL "https://api.github.com/repos/$repo/releases/latest" | grep -Po '"tag_name": "\K[^"]*')
  deb="rmw_${tag#v}_$(dpkg --print-architecture).deb"
  url="https://github.com/$repo/releases/download/$tag"
  tmp_dir=$(mktemp -d /tmp/rmw.XXXXXX)

  curl -fsSL -o "$tmp_dir/$deb" "$url/$deb"
  curl -fsSL -o "$tmp_dir/$deb.sha256sum" "$url/$deb.sha256sum"
  (cd "$tmp_dir" && sha256sum -c "$deb.sha256sum")

  sudo apt-get install -y "$tmp_dir/$deb"
  rm -rf "$tmp_dir"
}

configure_rmw() {
  mkdir -p "$HOME/.waste" "$HOME/.config"
  safe_symlink "$SETUP_DOTFILES/rmw/rmwrc" "$HOME/.config/rmwrc"
}

install_rmw
configure_rmw
