#!/usr/bin/env bash
# SessionEnd hook.
# When the user ends a session with /clear (reason "clear"), /logout
# (reason "logout"), or /exit / Ctrl+D (reason "prompt_input_exit"), the tab is
# no longer working on that task, so rename the herdr tab back to "unassigned".
# Companion to rename-tab-from-prompt.sh, which labels the tab while work is
# active. Both append to the log (default: ~/.claude/rename-tab.log, override
# with $RENAME_TAB_LOG) so the behaviour stays visible.
set -uo pipefail

# Recursion guard: rename-tab-worker.sh runs `claude -p` under
# RENAME_TAB_HOOK_ACTIVE=1 to compute a label. That nested session ends too
# (SessionEnd reason "prompt_input_exit"), and would otherwise wipe the label we
# are about to set on every prompt. Bail whenever we are inside that worker.
[ -n "${RENAME_TAB_HOOK_ACTIVE:-}" ] && exit 0

HOOK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$HOOK_DIR/.." && pwd)"
# shellcheck source=_common.sh
. "$HOOK_DIR/_common.sh"

# Only unassign the tab we actually live in. A headless session ending outside
# any herdr pane must not blank the name of whatever tab the user is looking at.
require_tab_id

payload="$(cat 2>/dev/null || true)"
# SessionEnd reason: clear, logout, prompt_input_exit, resume, other, ...
reason="$(printf '%s' "$payload" | jq -r '.reason // empty' 2>/dev/null || true)"

# /clear, /logout, and /exit-or-Ctrl+D (prompt_input_exit) all free the tab.
# The nested `claude -p` in rename-tab-worker.sh also ends with
# prompt_input_exit, but that case is already handled by the
# RENAME_TAB_HOOK_ACTIVE guard above, so any prompt_input_exit reaching here is a
# genuine top-level user exit. Ignore resumes and everything else, and log the
# skip so a mismatched reason is never an invisible blind spot again.
case "$reason" in
  clear|logout|prompt_input_exit) ;;
  *) log "SKIP   reason=${reason:-<none>} tab=$HERDR_TAB_ID (not an unassign trigger)"; exit 0 ;;
esac

log "END    reason=$reason tab=$HERDR_TAB_ID -> unassigned"

# rename-tab.sh resolves the tab from $HERDR_TAB_ID and calls `herdr tab rename`.
if bash "$REPO_DIR/rename-tab.sh" unassigned >/dev/null 2>&1; then
  log "RENAME -> \"unassigned\" (session end: $reason)"
else
  log "ERROR  unassign rename failed (tab=$HERDR_TAB_ID)"
fi
