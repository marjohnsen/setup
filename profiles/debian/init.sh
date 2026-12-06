#!/usr/bin/env bash

set -e

source "$SETUP_TOOLS/prompt.sh"

NEW_KEY=false

setup_sudo() {
  if command -v sudo >/dev/null && sudo -v; then
    return 0
  fi

  local user
  user=$(id -un)

  echo "sudo is not available for '$user'. Enter the root password to set it up."
  su - -c "
    set -e
    apt-get update
    apt-get install -y sudo
    tmp=\$(mktemp)
    echo '$user ALL=(ALL:ALL) ALL' >\"\$tmp\"
    /usr/sbin/visudo -cf \"\$tmp\"
    install -m 0440 -o root -g root \"\$tmp\" /etc/sudoers.d/$user
    rm -f \"\$tmp\"
  " </dev/tty

  sudo -v
}

apt_install() {
  sudo apt-get update
  sudo apt-get full-upgrade -y

  # Desktop utils
  sudo apt-get install -y firefox-esr ranger
  # System utils
  sudo apt-get install -y network-manager ca-certificates openssh-client fontconfig
  # CLI utils
  sudo apt-get install -y wget curl git unzip xz-utils tmux ripgrep fd-find fzf
  # Development tools
  sudo apt-get install -y build-essential pkg-config pipx nodejs npm
}

ask_identity() {
  ask GIT_NAME "Git user name" "$(git config --global user.name 2>/dev/null)"
  ask GIT_EMAIL "Git email" "$(git config --global user.email 2>/dev/null)"
}

git_setup() {
  git config --global user.name "$GIT_NAME"
  git config --global user.email "$GIT_EMAIL"
  git config --global core.editor "nvim"
  git config --global merge.tool nvimdiff
  git config --global mergetool.nvimdiff.cmd "nvim -d \$LOCAL \$REMOTE \$BASE \$MERGED"
}

install_fonts() {
  font_url="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz"
  font_name="JetBrainsMono"
  font_dir="/usr/local/share/fonts"

  sudo mkdir -p "$font_dir"
  wget -q --show-progress "$font_url" -O "$font_name.tar.xz"
  sudo tar -xf "$font_name.tar.xz" -C "$font_dir"
  sudo fc-cache -fv >/dev/null
  rm "$font_name.tar.xz"

  if fc-list | grep -i "JetBrainsMono" >/dev/null; then
    echo "$font_name Nerd Font installed successfully!"
  else
    echo "Installation failed!"
    exit 1
  fi
}

generate_ssh_key_pair() {
  KEY_FILE="$HOME/.ssh/id_ed25519"

  if [[ -f "$KEY_FILE" ]]; then
    echo ""
    read -p "Do you want to create a new SSH key pair? (y/n): " choice </dev/tty
    if [[ "$choice" =~ ^[Yy]([Ee][Ss])?$ ]]; then
      rm -f "$KEY_FILE" "$KEY_FILE".pub
      ssh-keygen -t ed25519 -C "$GIT_EMAIL" -f "$KEY_FILE" -N "" -q
      NEW_KEY=true
      echo "Overwriting existing SSH key pair.."
    fi
  else
    ssh-keygen -t ed25519 -C "$GIT_EMAIL" -f "$KEY_FILE" -N "" -q
    NEW_KEY=true
    echo "A new SSH key pair was created.."
  fi
}

register_ssh_key() {
  [[ $NEW_KEY == true ]] || return 0

  printf '\nPublic key (%s):\n%s\n' "$KEY_FILE.pub" "$(cat "$KEY_FILE.pub")"

  wait_for_user \
    "Add the public key to your GitHub account: https://github.com/settings/keys" \
    "Verify with: ssh -T git@github.com"
}

setup_sudo
ask_identity
apt_install
git_setup
generate_ssh_key_pair
register_ssh_key
install_fonts
