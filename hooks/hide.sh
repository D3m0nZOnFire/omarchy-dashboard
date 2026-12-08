#!/bin/bash
# "Hide everything" (Dashboard Settings -> Layout, or Hide Dashboard in the
# Omarchy menu): everything that has to happen before the dashboard quits. Run
# by hideAll() in shell.qml, which only quits when this succeeds.
set -euo pipefail

HOOKS="$(dirname "$0")"
FLAG="$HOME/.local/state/omarchy/toggles/dashboard-off"

# The way back: Show Dashboard in the Omarchy menu, or a command without one.
if bash "$HOOKS/menu-rows.sh"; then
  back='Bring it back with "Show Dashboard" in the Omarchy menu.'
else
  back="Bring it back by running: qs -c dashboard -d"
fi

# Keeps it off after a reboot (see post-boot.sh); every start removes it.
mkdir -p "$(dirname "$FLAG")"
touch "$FLAG"

# The rest is best effort. Older Omarchy versions have no --action.
bash "$HOOKS/blur.sh" restore || true
omarchy-notification-send -u normal -g "󰈉" "Dashboard hidden" "$back" \
  --action "Show Dashboard" uwsm-app -- env -u QS_DISABLE_FILE_WATCHER qs -c dashboard -d -n 2>/dev/null \
  || omarchy-notification-send -u normal -g "󰈉" "Dashboard hidden" "$back" 2>/dev/null \
  || notify-send "Dashboard hidden" "$back" 2>/dev/null \
  || true
