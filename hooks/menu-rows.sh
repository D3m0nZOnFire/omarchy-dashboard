#!/bin/bash
# Adds "Hide Dashboard" / "Show Dashboard" to the Omarchy menu, through the
# user's menu extension file. Only the one that applies is visible. Run by
# install.sh and hide.sh, and by post-boot.sh once the rows are there. Safe to
# re-run. Fails, leaving the file alone, when there is no Omarchy menu or the
# file can't be extended.
set -euo pipefail

MENU="$HOME/.config/omarchy/extensions/omarchy-menu.jsonc"

# The submenu is "Appearance" since Omarchy 4.5, "Style" before.
parent=""
for dir in "${OMARCHY_PATH:-}" "$HOME/.local/share/omarchy" /usr/share/omarchy; do
  default="$dir/default/omarchy/omarchy-menu.jsonc"
  [ -n "$dir" ] && [ -f "$default" ] || continue
  for id in appearance style; do
    if grep -qE "^[[:space:]]*\"$id\":" "$default"; then parent=$id; break 2; fi
  done
done
[ -n "$parent" ] || { echo "No Omarchy menu found." >&2; exit 1; }

# QS_DISABLE_FILE_WATCHER is set for Omarchy's own shell and inherited by what
# its menu starts; it would turn off the dashboard's hot reload.
ROWS='  "'$parent'.dashboard-hide": {"icon":"󰈉","label":"Hide Dashboard","when":"[[ ! -f ~/.local/state/omarchy/toggles/dashboard-off ]]","action":"qs -c dashboard ipc call dashboard hide"},
  "'$parent'.dashboard-show": {"icon":"󰈈","label":"Show Dashboard","when":"[[ -f ~/.local/state/omarchy/toggles/dashboard-off ]]","action":"uwsm-app -- env -u QS_DISABLE_FILE_WATCHER qs -c dashboard -d -n"},'

# Right after the opening brace, where they are valid whatever the user's own
# last row looks like. A missing, empty or comments-only file gets a new object.
old="$(cat "$MENU" 2>/dev/null || true)"
new="$(printf '%s\n' "$old" | ROWS="$ROWS" awk '
  /^[[:space:]]*"(appearance|style)\.dashboard-(hide|show)"/ { next }
  done || /^[[:space:]]*(\/\/.*)?$/ { print; next }
  !/^[[:space:]]*\{/ { exit 1 }
  {
    rest = $0; sub(/^[[:space:]]*\{/, "", rest)
    if (rest ~ /^[[:space:]]*$/) { print; print ENVIRON["ROWS"] }
    else { print "{"; print ENVIRON["ROWS"]; print rest }
    done = 1
  }
  END { if (!done) { print "{"; print ENVIRON["ROWS"]; print "}" } }')"
[ "$new" != "$old" ] || exit 0

# Only write what Omarchy will be able to read (it drops // lines and trailing
# commas, then parses plain JSON).
printf '%s\n' "$new" | sed -E '/^[[:space:]]*\/\//d' | sed -zE 's/,([[:space:]]*[]}])/\1/g' \
  | jq -e --arg id "$parent.dashboard-show" \
      '(if (.items | type) == "object" then .items else . end) | has($id)' >/dev/null 2>&1 \
  || { echo "Can't extend $MENU." >&2; exit 1; }

# In place (no mv), in case the file is a symlink into someone's dotfiles.
mkdir -p "$(dirname "$MENU")"
printf '%s\n' "$new" >"$MENU"
