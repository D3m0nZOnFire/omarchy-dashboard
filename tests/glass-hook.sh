#!/bin/bash
# Tests hooks/glass.sh against a throwaway state dir and a fake hyprctl.
set -uo pipefail
HOOK="$(cd "$(dirname "$0")/.." && pwd)/hooks/glass.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export XDG_STATE_HOME="$TMP/state" PATH="$TMP/bin:$PATH" LOG="$TMP/log"
DIR="$XDG_STATE_HOME/omarchy/toggles/hypr"
FILE="$DIR/dashboard-glassy.lua"
mkdir -p "$TMP/bin" "$DIR"
printf '#!/bin/bash\necho "$*" >>"$LOG"\n' >"$TMP/bin/hyprctl"
chmod +x "$TMP/bin/hyprctl"
touch "$LOG"

failed=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; failed=1; fi; }
reloads() { grep -c '^reload$' "$LOG"; }

bash "$HOOK" off;  check "off when already off does not reload" '[ "$(reloads)" = 0 ]'
bash "$HOOK" on;   check "on installs the toggle and reloads" '[ -f "$FILE" ] && [ "$(reloads)" = 1 ]'
                   check "toggle is a real file (Omarchy skips symlinks)" '[ ! -L "$FILE" ]'
bash "$HOOK" on;   check "on again does not reload" '[ "$(reloads)" = 1 ]'
echo "-- old" >"$FILE"
bash "$HOOK" on;   check "an outdated toggle is replaced" '! grep -q "^-- old$" "$FILE" && [ "$(reloads)" = 2 ]'
bash "$HOOK" off;  check "off removes it and reloads" '[ ! -e "$FILE" ] && [ "$(reloads)" = 3 ]'
bash "$HOOK" nope; check "unknown argument fails" '! bash "$HOOK" nope 2>/dev/null && [ "$(reloads)" = 3 ]'
rm -rf "$XDG_STATE_HOME"
bash "$HOOK" on;   check "without Omarchy it does nothing" '[ ! -e "$XDG_STATE_HOME" ] && [ "$(reloads)" = 3 ]'
exit $failed
