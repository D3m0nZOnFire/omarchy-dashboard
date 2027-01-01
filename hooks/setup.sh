#!/bin/bash
# What a release needs outside its own folder: the autostart hook, the Omarchy
# menu rows, and cleaning up after older versions. No network, no password,
# safe to re-run. Run by install.sh and, after every update, by update.sh.
set -uo pipefail
HOOKS="$(cd "$(dirname "$0")" && pwd)"

reload=false
# Versions before v2.0.0 wrote managed blocks into ~/.config/hypr.
for file in "$HOME/.config/hypr/looknfeel.lua" "$HOME/.config/hypr/autostart.lua"; do
  grep -qs -- '^-- >>> omarchy-dashboard (managed) >>>' "$file" || continue
  sed -i --follow-symlinks '/^-- >>> omarchy-dashboard (managed) >>>/,/^-- <<< omarchy-dashboard (managed) <<</d' "$file"
  reload=true
done
# Versions up to v2.2.0 changed Hyprland's blur live; a reload puts it back.
old_blur="${XDG_RUNTIME_DIR:-}/hypr/${HYPRLAND_INSTANCE_SIGNATURE:-none}/omarchy-dashboard-blur"
if [ -e "$old_blur" ]; then rm -f "$old_blur"; reload=true; fi
$reload && hyprctl reload >/dev/null 2>&1

omarchy hook install post-boot "$HOOKS/post-boot.sh" >/dev/null || echo "Could not install the autostart hook." >&2
bash "$HOOKS/menu-rows.sh" || echo "Could not add Hide/Show Dashboard to the Omarchy menu." >&2
