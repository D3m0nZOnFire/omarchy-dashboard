#!/bin/bash
# Everything git does for the About page's updater (Updater.qml).
#
#   update.sh version        "ver <tag>", "about <subject> · <age>", and "updated" once after an update
#   update.sh check          "cur <tag>", "new <tag>" and a "log <subject>" per change when there is a newer release
#   update.sh apply <tag>    "ok <previous commit>", "packages <names>" or "blocked <file>"; all or nothing
#   update.sh undo <commit>  back to where apply came from
#
# Problems are one "error <message>" line. Only tags named vX.Y.Z count.
set -uo pipefail
export LC_ALL=C GIT_TERMINAL_PROMPT=0
DIR="$(cd "$(dirname "$0")/.." && pwd)"
URL="https://github.com/D3m0nZOnFire/omarchy-dashboard.git"

git() { command git -C "$DIR" -c core.hooksPath=/dev/null "$@"; }
online() { timeout 30 git -C "$DIR" -c core.hooksPath=/dev/null "$@" 2>/dev/null; }
error() { echo "error $*"; exit 0; }
current() { git describe --tags --abbrev=0 --match 'v[0-9]*' --exclude '*-*' 2>/dev/null; }

# In a function, so that bash has read all of it before git replaces this file.
main() {
  local mark; mark="$(git rev-parse --absolute-git-dir)/dashboard-updated"
  case "${1:-}" in
  version)
    echo "ver $(git describe --tags --always 2>/dev/null)"
    git log -1 --format='about %s · %cr'
    if [ -e "$mark" ]; then rm -f "$mark"; echo updated; fi
    ;;
  check)
    local refs new cur
    refs="$(online ls-remote --tags --refs "$URL")" || error "Couldn't reach GitHub. Check your connection and retry."
    new="$(sed -nE 's#.*refs/tags/(v[0-9]+\.[0-9]+\.[0-9]+)$#\1#p' <<<"$refs" | sort -V | tail -n1)"
    [ -n "$new" ] || error "No release found on GitHub."
    # The diff downloads what the switch needs: installs are blobless clones,
    # and git would otherwise fetch files halfway through it.
    online fetch --quiet --force --no-tags "$URL" "refs/tags/$new:refs/tags/$new" \
      && online diff --stat HEAD "$new" >/dev/null || error "Couldn't download $new. Check your connection and retry."
    cur="$(current)"
    echo "cur $cur"
    git merge-base --is-ancestor "$new" HEAD && exit 0
    echo "new $new"
    git log --format='log %s' ${cur:+"$cur.."}"$new"
    ;;
  apply)
    local tag="${2:?}" missing old out
    missing="$(git show "$tag:hooks/deps.sh" 2>/dev/null | bash | xargs)"
    [ -z "$missing" ] || { echo "packages $missing"; exit 0; }
    git merge-base --is-ancestor HEAD "$tag" || error "This copy has commits of its own, so it can't be updated from here: $DIR"
    old="$(git rev-parse HEAD)"
    trap '' HUP INT TERM   # quitting the dashboard must not stop git halfway
    if ! out="$(git merge --ff-only --quiet "$tag" 2>&1)"; then
      grep -P '^\t' <<<"$out" | sed 's/^\t/blocked /' | grep . || error "git: $(tail -n1 <<<"$out")"
      exit 0
    fi
    bash "$DIR/hooks/setup.sh" >&2
    touch "$mark"
    echo "ok $old"
    ;;
  undo)
    trap '' HUP INT TERM
    rm -f "$mark"
    git reset --keep --quiet "${2:?}" || error "Couldn't go back: $DIR"
    bash "$DIR/hooks/setup.sh" >&2
    ;;
  esac
}
main "$@"
exit
