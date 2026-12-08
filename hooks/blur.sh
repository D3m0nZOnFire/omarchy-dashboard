#!/bin/bash
# Hyprland's global blur, driven by shell.qml (see _syncCompositorBlur).
#
#   blur.sh set <true|false> <size> <passes>   apply the dashboard's values
#   blur.sh reloaded <...same>                 same, after a Hyprland config reload
#   blur.sh restore                            put the user's own values back
#
# The user's values are read before the first change of a Hyprland session, and
# again after each config reload (which resets them), and kept in Hyprland's
# own per-session runtime dir. Anything else would read back our own values.
SAVED="${XDG_RUNTIME_DIR:-/run/user/$UID}/hypr/${HYPRLAND_INSTANCE_SIGNATURE:-none}/omarchy-dashboard-blur"

# First line of getoption is "bool: true" or, on older versions, "int: 1".
opt() { hyprctl getoption "decoration:blur:$1" 2>/dev/null | sed -nE '1s/^[a-z]+: //p'; }
apply() {
  [[ $1 =~ ^(true|false)$ && $2 =~ ^[0-9]+$ && $3 =~ ^[0-9]+$ ]] || return 1
  hyprctl eval "hl.config({decoration={blur={enabled=$1,size=$2,passes=$3}}})" >/dev/null 2>&1
}

case "$1" in
set | reloaded)
  if [ "$1" = reloaded ] || [ ! -s "$SAVED" ]; then
    enabled="$(opt enabled)"
    case "$enabled" in 1) enabled=true ;; 0) enabled=false ;; esac
    echo "$enabled $(opt size) $(opt passes)" 2>/dev/null >"$SAVED"
  fi
  apply "$2" "$3" "$4"
  ;;
restore)
  read -r enabled size passes 2>/dev/null <"$SAVED" || exit 0
  apply "$enabled" "$size" "$passes"
  ;;
esac
