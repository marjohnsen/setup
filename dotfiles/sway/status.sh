#!/usr/bin/env bash
# Status line for swaybar. A left click on a block opens its menu or switches its setting.
#
#   status.sh               print the status every $interval seconds
#   status.sh refresh       print now (for key bindings that change a value)
#   status.sh cycle-power   switch to the next power profile
#   status.sh cycle-layout  switch to the next keyboard layout

interval=5
low_battery=15
battery_dir=/sys/class/power_supply/BAT0
pid_file="${XDG_RUNTIME_DIR:-/tmp}/sway-status.pid"

volume() {
  wpctl get-volume "$1" 2>/dev/null |
    awk '{ if ($3 == "[MUTED]") print "muted"; else printf "%d%%\n", $2 * 100 + 0.5 }
         END { if (!NR) print "n/a" }'
}

bluetooth() {
  local devices
  if [[ $(timeout 2 bluetoothctl show 2>/dev/null) != *"Powered: yes"* ]]; then
    echo off
    return
  fi
  devices=$(timeout 2 bluetoothctl devices Connected 2>/dev/null | cut -d' ' -f3- | paste -sd, -)
  echo "${devices:-on}"
}

network() {
  local dev ssid quality
  dev=$(ip route show default 2>/dev/null | sed -n 's/.* dev \([^ ]*\).*/\1/p;q')

  if [[ -z $dev ]]; then
    echo "NET down"
  elif [[ -d /sys/class/net/$dev/wireless ]]; then
    # iw is in /usr/sbin, which is not in the PATH of a normal user.
    ssid=$(PATH=$PATH:/usr/sbin iw dev "$dev" link 2>/dev/null | sed -n 's/^[[:space:]]*SSID: //p')
    quality=$(awk -v dev="$dev:" '$1 == dev { printf "%d%%", $3 * 100 / 70 }' /proc/net/wireless)
    echo "WIFI ${ssid:-$dev} $quality"
  else
    echo "NET $dev"
  fi
}

battery() {
  if [[ -r $battery_dir/capacity ]]; then
    echo "$(<"$battery_dir/capacity")% $(<"$battery_dir/status")"
  else
    echo n/a
  fi
}

# Notify once each time the battery gets low.
warn_low_battery() {
  local capacity state
  [[ -r $battery_dir/capacity ]] || return 0
  read -r capacity <"$battery_dir/capacity"
  read -r state <"$battery_dir/status"
  if [[ $state != Discharging ]] || ((capacity > low_battery)); then
    battery_warned=
  elif [[ -z $battery_warned ]]; then
    battery_warned=1
    notify-send -u critical "Battery low" "$capacity% left. Connect the charger."
  fi
}

power_profile() {
  powerprofilesctl get 2>/dev/null || echo n/a
}

layout() {
  local name
  name=$(swaymsg -t get_inputs 2>/dev/null |
    sed -n 's/.*"xkb_active_layout_name": "\([^"]*\)".*/\1/p' | head -n 1)
  case $name in
  Norwegian*) echo nb ;;
  "English (US)") echo us ;;
  *) echo "${name:-n/a}" ;;
  esac
}

# block <name> <text>: one JSON block. The name identifies the block in click events.
block() {
  local text=${2//\\/\\\\}
  text=${text//\"/\\\"}
  printf '{"name":"%s","full_text":"%s"}' "$1" "$text"
}

status_line() {
  printf '[%s,%s,%s,%s,%s,%s,%s,%s]\n' \
    "$(block power "PWR $(power_profile)")" \
    "$(block battery "BAT $(battery)")" \
    "$(block network "$(network)")" \
    "$(block bluetooth "BT $(bluetooth)")" \
    "$(block mic "MIC $(volume @DEFAULT_AUDIO_SOURCE@)")" \
    "$(block volume "VOL $(volume @DEFAULT_AUDIO_SINK@)")" \
    "$(block layout "KB $(layout)")" \
    "$(block clock "$(date +'%a %d %b %H:%M')")"
}

refresh() {
  kill -USR1 "$(cat "$pid_file" 2>/dev/null)" 2>/dev/null || true
}

cycle_power() {
  case $(powerprofilesctl get) in
  power-saver) powerprofilesctl set balanced ;;
  balanced) powerprofilesctl set performance ;;
  *) powerprofilesctl set power-saver ;;
  esac
  refresh
}

cycle_layout() {
  swaymsg -q input type:keyboard xkb_switch_layout next
  refresh
}

# menu <program>: open a terminal program in a floating window.
menu() {
  swaymsg -q exec "kitty --class bar-menu $1"
}

# swaybar writes one click event per line to stdin.
handle_clicks() {
  local event
  while read -r event; do
    [[ $event =~ \"button\":\ ?1, ]] || continue
    [[ $event =~ \"name\":\ ?\"([a-z]+)\" ]] || continue
    case ${BASH_REMATCH[1]} in
    power) cycle_power ;;
    network) menu nmtui-connect ;;
    bluetooth) menu bluetoothctl ;;
    mic | volume) menu pulsemixer ;;
    layout) cycle_layout ;;
    esac
  done
}

run() {
  echo $$ >"$pid_file"
  handle_clicks <&0 &

  # USR1 (sent by refresh) ends the wait. status_line runs in a subshell, because
  # bash 5.2 fails when a trap runs between its nested command substitutions.
  trap 'refresh_now=1' USR1
  printf '{"version":1,"click_events":true}\n[\n'
  while refresh_now= && line=$(status_line); do
    printf '%s\n' "$line"
    warn_low_battery
    if [[ -z $refresh_now ]]; then
      sleep "$interval" &
      wait $!
      kill $! 2>/dev/null
    fi
    printf ','
  done
}

case ${1:-} in
"") run ;;
refresh) refresh ;;
cycle-power) cycle_power ;;
cycle-layout) cycle_layout ;;
*)
  echo "status.sh: unknown command '$1'" >&2
  exit 1
  ;;
esac
