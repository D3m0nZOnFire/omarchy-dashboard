#!/bin/bash
# Prints the packages the dashboard needs that aren't installed. Used by
# install.sh, and by update.sh on a release's own copy before switching to it.
for pkg in qt6-5compat lm_sensors inotify-tools; do
  pacman -Qq "$pkg" >/dev/null 2>&1 || echo "$pkg"
done
command -v qs >/dev/null || echo quickshell
