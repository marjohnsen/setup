#!/usr/bin/env bash
# deps: kitty

set -e

source "$SETUP_TOOLS/symlink.sh"

apt_install() {
  sudo apt-get update

  # Window manager, launcher, idle and lock
  sudo apt-get install -y sway swaybg swayidle swaylock wmenu xwayland
  # Sound and microphone, also for Bluetooth headsets; media keys
  sudo apt-get install -y pipewire-audio pulsemixer bluez playerctl
  # Status bar data: Wi-Fi name, power profiles, screen brightness
  sudo apt-get install -y iw power-profiles-daemon brightnessctl
  # Screenshots, notifications, clipboard history
  sudo apt-get install -y grimshot sway-notification-center cliphist
  # Password prompts, USB drives, night light, file manager
  sudo apt-get install -y lxpolkit udiskie wlsunset thunar
  # Browser: screen sharing, file dialogs, emoji
  sudo apt-get install -y xdg-desktop-portal-wlr xdg-desktop-portal-gtk fonts-noto-color-emoji
}

enable_services() {
  sudo systemctl enable --now power-profiles-daemon
  systemctl --user enable --now pipewire.socket pipewire-pulse.socket wireplumber.service
}

configure_sway() {
  mkdir -p "$HOME/.config" "$HOME/Pictures/screenshots"
  safe_symlink "$SETUP_DOTFILES/sway" "$HOME/.config/sway"
  xdg-mime default thunar.desktop inode/directory
}

# The Debian installer puts the network in /etc/network/interfaces, which hides it from
# NetworkManager and thus from the Wi-Fi menu. This drops the connection, so it runs last.
use_network_manager() {
  local interfaces=/etc/network/interfaces
  local ssid psk

  sudo grep -qE '^\s*iface\s+\S+\s+inet6?\s+(dhcp|static|auto)' "$interfaces" || return 0

  ssid=$(sudo sed -nE 's/^\s*wpa-ssid\s+//p' "$interfaces")
  psk=$(sudo sed -nE 's/^\s*wpa-psk\s+//p' "$interfaces")

  echo "Moving the network from $interfaces to NetworkManager (backup: $interfaces.bak)."
  sudo cp -p "$interfaces" "$interfaces.bak"
  sudo ifdown --all --force --exclude=lo
  printf '%s\n' \
    '# Only the loopback interface. NetworkManager controls all other interfaces.' \
    'source /etc/network/interfaces.d/*' \
    '' \
    'auto lo' \
    'iface lo inet loopback' | sudo tee "$interfaces" >/dev/null
  sudo systemctl restart NetworkManager

  # Carry the Wi-Fi network over. Without it, or if it fails, join a network by hand.
  if [[ -n $ssid && -n $psk ]]; then
    sudo nmcli connection add type wifi con-name "$ssid" ssid "$ssid" \
      wifi-sec.key-mgmt wpa-psk wifi-sec.psk "$psk" >/dev/null || true
  fi
  nm-online -q -t 30 || nmtui-connect </dev/tty
}

apt_install
enable_services
configure_sway
use_network_manager
