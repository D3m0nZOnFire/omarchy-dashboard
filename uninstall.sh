#!/usr/bin/env bash
# Back out what install.sh changed: remove the post-boot autostart hook and
# stop the running dashboard. Leaves the clone and any installed packages in
# place.
#
# Versions before the ext-background-effect blur rework used to edit
# ~/.config/hypr/looknfeel.lua and autostart.lua directly (marked with the
# BEGIN/END banner below) - this also strips those if still present, so it
# cleans up either generation of install.

set -euo pipefail

HYPR="$HOME/.config/hypr"
DEST="$HOME/.config/quickshell/dashboard"
HOOK="$HOME/.config/omarchy/hooks/post-boot.d/post-boot.sh"
MENU="$HOME/.config/omarchy/extensions/omarchy-menu.jsonc"
BEGIN="-- >>> omarchy-dashboard (managed) >>>"
END="-- <<< omarchy-dashboard (managed) <<<"

say() { printf '\033[1;32m::\033[0m %s\n' "$*"; }

if [ -f "$HOOK" ]; then
  say "Removing autostart hook ($HOOK)"
  rm -f "$HOOK"
fi
# The "Hide everything" flag and the Omarchy menu rows (hooks/menu-rows.sh).
rm -f "$HOME/.local/state/omarchy/toggles/dashboard-off"
# The blur toggle (hooks/glass.sh); Hyprland is reloaded below.
rm -f "${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/toggles/hypr/dashboard-glassy.lua"
if [ -f "$MENU" ] && grep -qE '^\s*"(appearance|style)\.dashboard-(hide|show)"' "$MENU"; then
  say "Removing the dashboard rows from $MENU"
  sed -i --follow-symlinks -E '/^\s*"(appearance|style)\.dashboard-(hide|show)"/d' "$MENU"
fi

# Legacy cleanup - pre-hook installs only.
for file in "$HYPR/looknfeel.lua" "$HYPR/autostart.lua"; do
  [ -f "$file" ] || continue
  if grep -qF -- "$BEGIN" "$file"; then
    say "Removing managed block from $file"
    # delete the marker range, then squeeze runs of blank lines left behind
    awk -v b="$BEGIN" -v e="$END" '
      $0 == b { skip = 1 }
      !skip   { if ($0 == "" && prev == "") next; print; prev = $0 }
      $0 == e { skip = 0 }
    ' "$file" >"$file.tmp" && mv "$file.tmp" "$file"
  fi
done
if command -v hyprctl >/dev/null && hyprctl version >/dev/null 2>&1; then
  hyprctl reload >/dev/null 2>&1 || true
fi

for _ in {1..20}; do timeout 10 qs kill -c dashboard >/dev/null 2>&1 || break; sleep 0.1; done

say "Done. The clone is still at $DEST - 'rm -rf $DEST' to remove it."
