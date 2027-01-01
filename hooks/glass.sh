#!/bin/bash
# Turns the blur behind the cards on or off, the way Omarchy does for its bar:
# a toggle file that Hyprland loads with its config.
#
#   glass.sh on | off
set -euo pipefail

DIR="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/toggles/hypr"
FILE="$DIR/dashboard-glassy.lua"
SOURCE="$(dirname "$0")/dashboard-glassy.lua"

# Only Omarchy loads this directory.
[ -d "$DIR" ] || exit 0

# Reload Hyprland only when something changes.
case "${1:-}" in
on)
  [ -e "$FILE" ] && [ "$(<"$SOURCE")" = "$(<"$FILE")" ] && exit 0
  cp "$SOURCE" "$FILE"
  ;;
off)
  [ -e "$FILE" ] || exit 0
  rm -f "$FILE"
  ;;
*)
  echo "Usage: glass.sh on | off" >&2
  exit 1
  ;;
esac
hyprctl reload >/dev/null 2>&1 || true
