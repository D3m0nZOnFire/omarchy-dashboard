#!/usr/bin/env bash
# omarchy-dashboard installer.
#
#   bash <(curl -fsSL https://raw.githubusercontent.com/D3m0nZOnFire/omarchy-dashboard/main/install.sh)
#
# Clones (or updates) the dashboard, installs its dependencies, and wires it
# into Omarchy's post-boot hooks so it autostarts. Safe to re-run - that is
# also how you update. Tracks tagged releases (vX.Y.Z), not raw main; see
# RELEASING.md. Never adds to ~/.config/hypr/* - blur goes through Omarchy's
# toggles (hooks/glass.sh) and autostart through `omarchy hook install`. Requires Omarchy (uses
# the `omarchy` CLI); for vanilla Hyprland see the README's "Manual setup"
# section. Back it out with ./uninstall.sh.
#
# Track a branch tip instead of releases (dev testing):
#   BRANCH=dev bash <(curl -fsSL https://raw.githubusercontent.com/D3m0nZOnFire/omarchy-dashboard/dev/install.sh)

set -euo pipefail

REPO_URL="https://github.com/D3m0nZOnFire/omarchy-dashboard"
BRANCH="${BRANCH:-main}"
DEST="$HOME/.config/quickshell/dashboard"

say()  { printf '\033[1;32m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

# Never run repo-local hook scripts during any git operation here.
GIT=(git -c core.hooksPath=/dev/null)

# Newest vX.Y.Z tag in $DEST, or empty if there are none.
latest_release_tag() {
  "${GIT[@]}" -C "$DEST" tag -l --sort=-v:refname \
    | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | head -n1 || true
}

# Move $DEST onto the newest release tag. $1 = "clone" forces the checkout
# (fresh tree, nothing to lose); otherwise fast-forward only. Fetches over
# HTTPS ($REPO_URL) so it never depends on an SSH key.
sync_to_release() {
  "${GIT[@]}" -C "$DEST" fetch --tags --quiet "$REPO_URL" \
    || { warn "Could not fetch tags - staying on the current version."; return 0; }
  local tag; tag="$(latest_release_tag)"
  if [ -z "$tag" ]; then
    warn "No release tags found - using '$BRANCH' HEAD."; return 0
  fi
  if [ "$("${GIT[@]}" -C "$DEST" describe --tags --abbrev=0 2>/dev/null || true)" = "$tag" ]; then
    say "Already on the latest release ($tag)."
  elif [ "${1:-}" = "clone" ]; then
    say "Checking out $tag"
    "${GIT[@]}" -C "$DEST" checkout -q -B "$BRANCH" "$tag"
  else
    say "Updating to $tag"
    "${GIT[@]}" -C "$DEST" merge --ff-only "$tag" \
      || warn "Could not fast-forward to $tag - resolve manually (git -C $DEST status)."
  fi
}

# --- a. preflight -----------------------------------------------------------
command -v pacman >/dev/null || die "This installer is for Arch/Omarchy (no pacman found)."
command -v omarchy >/dev/null || die \
  "The 'omarchy' command wasn't found. See the README's Manual setup section for vanilla Hyprland."

# --- b. clone / update -----------------------------------------------------
# Default (BRANCH=main): $DEST tracks the newest vX.Y.Z release tag. Setting
# BRANCH=<name> tracks that branch's tip instead, for dev testing.
DEV_BRANCH=false; [ "$BRANCH" = "main" ] || DEV_BRANCH=true

if [ -e "$DEST/.git" ] && git -C "$DEST" remote get-url origin 2>/dev/null | grep -q 'omarchy-dashboard'; then
  cur="$(git -C "$DEST" symbolic-ref --short -q HEAD || echo '')"
  if [ "$cur" != "$BRANCH" ]; then
    warn "$DEST is on branch '$cur' (expected '$BRANCH') - leaving it as-is."
  elif $DEV_BRANCH; then
    say "Updating $DEST (branch $cur)"
    "${GIT[@]}" -C "$DEST" pull --ff-only origin "$cur" \
      || warn "Could not fast-forward $cur - update manually."
  else
    say "Updating $DEST"
    sync_to_release
  fi
elif [ -e "$DEST" ]; then
  die "$DEST already exists and is not an omarchy-dashboard checkout. Move it aside and re-run."
else
  say "Cloning into $DEST"
  mkdir -p "$(dirname "$DEST")"
  # Full history but no historical file blobs - lets `git describe` / release
  # tags work while keeping the download small.
  "${GIT[@]}" clone --filter=blob:none --branch "$BRANCH" "$REPO_URL" "$DEST"
  $DEV_BRANCH || sync_to_release clone
fi

# --- b2. re-exec into the just-synced install.sh ---------------------------
# raw.githubusercontent.com/.../main/install.sh can lag a few seconds behind
# a just-pushed main (CDN propagation), so `bash <(curl .../main/install.sh)`
# run right after a release can start executing an install.sh from BEFORE
# that release - even though sync_to_release above still correctly
# fast-forwards $DEST's git CONTENT to the new tag (tag fetches aren't
# affected by that lag). Left alone, that stale running script would finish
# "successfully" while never knowing the new release added steps c/d/etc.
# Re-exec into the now-current on-disk script once (guarded against a loop)
# so everything past this point always runs fresh code, not what curl served.
if [ -z "${OMARCHY_DASHBOARD_REEXECED:-}" ] && [ -f "$DEST/install.sh" ]; then
  export OMARCHY_DASHBOARD_REEXECED=1
  exec bash "$DEST/install.sh" "$@"
fi

# --- c. everything outside this folder ------------------------------------
# Before the packages, so a cancelled password prompt doesn't leave it undone.
bash "$DEST/hooks/setup.sh"

# --- d. packages ----------------------------------------------------------
missing="$(bash "$DEST/hooks/deps.sh" | xargs)"
# For the GPU tile only, so it's not in deps.sh, where it could hold up updates.
if [ -d /proc/driver/nvidia ] && ! pacman -Qq nvidia-utils >/dev/null 2>&1; then
  missing="$missing nvidia-utils"
fi
if [ -n "$missing" ]; then
  say "Installing: $missing"
  # shellcheck disable=SC2086
  omarchy pkg add $missing || die "Could not install: $missing. Install them, then re-run."
fi

if ! sensors 2>/dev/null | grep -Eq 'Core|Package|temp'; then
  warn "No temp sensors detected - run 'sudo sensors-detect --auto' once or the temp tiles stay blank."
fi

# --- e. (re)start ---------------------------------------------------------
# A full restart, as hot reload can stop on a half-updated folder. In its own
# session: updaters before v2.1.3 run this in a terminal that closes with the
# dashboard.
if [ -e "$HOME/.local/state/omarchy/toggles/dashboard-off" ]; then
  say "The dashboard is hidden - bring it back with Show Dashboard in the Omarchy menu."
else
  say "Starting the dashboard"
  setsid -w bash -c 'for i in {1..20}; do timeout 10 qs kill -c dashboard || break; sleep 0.1; done; exec qs -c dashboard -d -n' >/dev/null 2>&1 \
    || warn "It did not start - run 'qs -c dashboard' to see why."
fi

say "Done: $("${GIT[@]}" -C "$DEST" describe --tags --always) in $DEST"
say "Settings: double-click any tile. Undo with $DEST/uninstall.sh"
