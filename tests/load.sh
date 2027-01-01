#!/bin/bash
# Starts the dashboard in a headless compositor with a throwaway home, and
# fails unless it loads. Needs sway. Run it before tagging a release.
#
#   tests/load.sh [dashboard folder]
set -u
ROOT="$(cd "${1:-$(dirname "$0")/..}" && pwd)"
TMP="$(mktemp -d)"
export HOME="$TMP/home" XDG_RUNTIME_DIR="$TMP/run"
export XDG_CONFIG_HOME="$HOME/.config" XDG_STATE_HOME="$HOME/.local/state" XDG_CACHE_HOME="$HOME/.cache" XDG_DATA_HOME="$HOME/.local/share"
mkdir -p "$HOME" "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"
unset WAYLAND_DISPLAY DISPLAY HYPRLAND_INSTANCE_SIGNATURE SWAYSOCK
export WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman
export QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software QS_DISABLE_CRASH_HANDLER=1

echo 'output HEADLESS-1 resolution 1920x1080' >"$TMP/sway.conf"
sway -c "$TMP/sway.conf" >"$TMP/sway.log" 2>&1 &
sway=$!
qs=""
trap 'kill $qs $sway 2>/dev/null; wait 2>/dev/null; rm -rf "$TMP"' EXIT
for _ in $(seq 100); do
  for s in "$XDG_RUNTIME_DIR"/wayland-?; do [ -S "$s" ] && export WAYLAND_DISPLAY="${s##*/}"; done
  [ -n "${WAYLAND_DISPLAY:-}" ] && break
  sleep 0.1
done
[ -n "${WAYLAND_DISPLAY:-}" ] || { cat "$TMP/sway.log"; echo "FAIL sway did not start"; exit 1; }

qs --no-color -p "$ROOT" >"$TMP/qs.log" 2>&1 &
qs=$!
for _ in $(seq 200); do
  grep -q 'Configuration Loaded' "$TMP/qs.log" && break
  kill -0 $qs 2>/dev/null || break
  sleep 0.1
done
sleep 2 # long enough for a crash, or an error in the first bindings
if ! grep -q 'Configuration Loaded' "$TMP/qs.log" || ! kill -0 $qs 2>/dev/null \
  || grep -qE 'ReferenceError|TypeError' "$TMP/qs.log"; then
  cat "$TMP/qs.log"
  echo "FAIL the dashboard doesn't load"
  exit 1
fi
echo "ok   the dashboard loads"
