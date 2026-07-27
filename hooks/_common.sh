#!/usr/bin/env bash
# Shared helpers for the rename-tab hooks. Sourced, never executed directly.
#
# Every hook logs to the same file (default: ~/.claude/rename-tab.log, override
# with $RENAME_TAB_LOG) so the whole auto-rename layer stays visible in one place.

LOG="${RENAME_TAB_LOG:-$HOME/.claude/rename-tab.log}"
mkdir -p "$(dirname "$LOG")" 2>/dev/null || true
log() { printf '%s %s\n' "$(date '+%Y-%m-%dT%H:%M:%S')" "$*" >>"$LOG" 2>/dev/null || true; }

# Guard: only act when we know which tab we belong to.
#
# The hooks are installed in ~/.claude/settings.json, which applies to *every*
# Claude session on this machine - including headless ones that are not running
# in a herdr pane at all (skills like no-mistakes spawn `claude` inside their own
# worktrees). Those sessions have no $HERDR_TAB_ID. Without this guard they fall
# through to rename-tab.sh's focused-tab fallback and rename whichever tab the
# user happens to be looking at, which is never what anyone wanted.
#
# The fallback itself is still correct for a human running rename-tab.sh by hand
# inside a pane; it is only wrong for automation. So the guard lives here, in the
# hook path, rather than being removed from rename-tab.sh.
require_tab_id() {
  if [ -z "${HERDR_TAB_ID:-}" ]; then
    log "SKIP   no HERDR_TAB_ID (not a herdr tab; refusing to touch the focused tab)"
    exit 0
  fi
}

# Hooks address their tab explicitly and never fall back to whatever is focused.
export RENAME_TAB_REQUIRE_TAB_ID=1
