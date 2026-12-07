#!/usr/bin/env bash
# deps: zsh

set -o pipefail

install_build_dependencies() {
  sudo apt-get update
  sudo apt-get install -y libssl-dev zlib1g-dev \
    libbz2-dev libreadline-dev libsqlite3-dev libncurses-dev \
    tk-dev libxml2-dev libxmlsec1-dev libffi-dev liblzma-dev pipx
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
