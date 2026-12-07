#!/usr/bin/env bash
# deps: zsh

set -o pipefail

source "$SETUP_TOOLS/brew.sh"

install_build_dependencies() {
  brew_reinstall ncurses openssl readline sqlite3 xz zlib tcl-tk pipx
}

# Install pyenv if it is missing, then update it. Installed Python versions and virtualenvs are kept.
install_pyenv() {
  export PYENV_ROOT="$HOME/.pyenv"
  if [[ ! -x $PYENV_ROOT/bin/pyenv ]]; then
    curl -fsSL https://pyenv.run | bash
  fi
  export PATH="$PYENV_ROOT/bin:$PATH"
  eval "$(pyenv init -)"
  eval "$(pyenv virtualenv-init -)"
  pyenv update
}

install_latest_stable() {
  latest_stable=$(pyenv install --list | grep -E '^\s*3\.[0-9]+\.[0-9]+$' | tail -1 | xargs)
  pyenv install --skip-existing "$latest_stable"
  pyenv global "$latest_stable"
}

install_build_dependencies
install_pyenv
install_latest_stable
