#!/bin/bash
# Tests hooks/update.sh against throwaway repos: no network, fake home, fake pacman/omarchy.
set -u   # no pipefail: grep -q stops reading early
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
URL="https://github.com/D3m0nZOnFire/omarchy-dashboard.git"
export HOME="$TMP/home" XDG_CONFIG_HOME="$TMP/home/.config" XDG_STATE_HOME="$TMP/home/.local/state" GIT_CONFIG_GLOBAL="$TMP/home/.gitconfig" XDG_RUNTIME_DIR="$TMP/run" PATH="$TMP/bin:$PATH" GIT_ALLOW_PROTOCOL=file GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid
mkdir -p "$TMP/bin" "$HOME" "$TMP/run"
printf '#!/bin/bash\n[ "$1" = -Qq ] && ! grep -qx -- "$2" "%s/missing" 2>/dev/null\n' "$TMP" >"$TMP/bin/pacman"
printf '#!/bin/bash\n' | tee "$TMP/bin/omarchy" "$TMP/bin/hyprctl" >"$TMP/bin/qs"; chmod +x "$TMP/bin/"*
git config --global url."$TMP/origin.git".insteadOf "$URL"
git config --global init.defaultBranch main

failed=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; failed=1; fi; }
up() { bash "$TMP/app/hooks/update.sh" "$@" 2>/dev/null; }
head_() { git -C "$TMP/app" describe --tags; }
release() { # tag [file content]
  [ $# -lt 3 ] || { mkdir -p "$(dirname "$TMP/src/$2")"; echo "$3" >"$TMP/src/$2"; }
  git -C "$TMP/src" add -A; git -C "$TMP/src" commit -q --allow-empty -m "change for $1"; git -C "$TMP/src" tag -m "$1" "$1"
  git -C "$TMP/src" push -q --tags "$TMP/origin.git" main
}
fresh() { # a new origin with v1.0.0, and an app checkout on it
  rm -rf "$TMP/src" "$TMP/origin.git" "$TMP/app" "$TMP/missing"; git init -q --bare "$TMP/origin.git"; git init -q "$TMP/src"
  cp -r "$ROOT/hooks" "$ROOT/Config.qml" "$TMP/src/"; release v1.0.0
  git clone -q "$TMP/origin.git" "$TMP/app"
}

fresh
check "up to date: nothing offered" '[ "$(up check)" = "cur v1.0.0" ]'
release v1.9.0 a.qml one; release v1.10.0 b.qml two; release v1.11.0-rc1 c.qml rc
out="$(up check)"
check "newest release, sorted as versions, no prereleases" 'grep -qx "new v1.10.0" <<<"$out"'
check "one log line per change" '[ "$(grep -c "^log " <<<"$out")" = 2 ]'
check "check changes nothing" '[ "$(head_)" = v1.0.0 ] && [ ! -e "$TMP/app/a.qml" ]'
before="$(git -C "$TMP/app" rev-parse HEAD)"
check "apply moves to it and says where it was" '[ "$(up apply v1.10.0)" = "ok $before" ] && [ "$(head_)" = v1.10.0 ] && [ -e "$TMP/app/b.qml" ]'
check "the new version reports the update once" 'up version | grep -qx updated && ! up version | grep -qx updated'
check "undo goes back" 'up undo "$before"; [ "$(head_)" = v1.0.0 ] && [ ! -e "$TMP/app/b.qml" ]'

fresh; release v1.1.0 a.qml one; up check >/dev/null
echo "// mine" >>"$TMP/app/Config.qml"; old="$(git -C "$TMP/app" rev-parse HEAD)"
check "an edited file the release doesn't touch is kept" 'up apply v1.1.0 | grep -q ^ok && grep -q "// mine" "$TMP/app/Config.qml"'
check "undo keeps it too" 'up undo "$old"; [ "$(head_)" = v1.0.0 ] && grep -q "// mine" "$TMP/app/Config.qml"'
release v1.2.0 Config.qml theirs; up check >/dev/null
check "an edited file the release changes blocks, by name" '[ "$(up apply v1.2.0)" = "blocked Config.qml" ] && [ "$(head_)" = v1.0.0 ] && [ ! -e "$TMP/app/a.qml" ]'
git -C "$TMP/app" checkout -q Config.qml; echo x >"$TMP/app/a.qml"
check "an untracked file in the way blocks, by name" '[ "$(up apply v1.2.0)" = "blocked a.qml" ] && [ "$(head_)" = v1.0.0 ]'
rm "$TMP/app/a.qml"; git -C "$TMP/app" commit -q --allow-empty -m mine
check "own commits: refused, nothing changed" 'up apply v1.2.0 | grep -q "^error .*commits of its own" && [ ! -e "$TMP/app/a.qml" ]'

fresh; sed -i 's/inotify-tools; do/inotify-tools libfoo; do/' "$TMP/src/hooks/deps.sh"; release v1.1.0; echo libfoo >"$TMP/missing"; up check >/dev/null
check "a new package: named before anything changes" '[ "$(up apply v1.1.0)" = "packages libfoo" ] && [ "$(head_)" = v1.0.0 ]'
rm "$TMP/missing"; check "and applied once it's there" 'up apply v1.1.0 | grep -q ^ok'

fresh; release v1.1.0 a.qml one; up check >/dev/null
git -C "$TMP/src" tag -f -m moved v1.1.0 v1.0.0 >/dev/null; git -C "$TMP/origin.git" tag -d v1.1.0 >/dev/null; release v1.2.0 a.qml two
check "a moved tag doesn't block later releases" 'up check | grep -qx "new v1.2.0"'
git -C "$TMP/origin.git" tag -d v1.2.0 >/dev/null; git -C "$TMP/origin.git" tag -d v1.1.0 >/dev/null 2>&1
check "a withdrawn release is no longer offered" '[ "$(up check)" = "cur v1.0.0" ]'

fresh; git -C "$TMP/app" checkout -q --detach; release v1.1.0 a.qml one; up check >/dev/null
check "a detached checkout updates too" 'up apply v1.1.0 | grep -q ^ok && [ "$(head_)" = v1.1.0 ]'
git -C "$TMP/app" commit -q --allow-empty -m "after the release"
check "a checkout ahead of the release is up to date" '! up check | grep -q ^new'
mv "$TMP/origin.git" "$TMP/gone"
check "offline: one clear error" '[ "$(up check)" = "error Couldn'"'"'t reach GitHub. Check your connection and retry." ]'
exit $failed
