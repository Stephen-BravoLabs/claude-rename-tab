#!/usr/bin/env bash
# UserPromptSubmit hook.
# Detaches a worker that turns the user's prompt into a short tab label (via a
# cheap model) and renames the current herdr tab. Returns immediately, so it
# never blocks prompt submission and adds nothing to the model's context.
#
# Part of the rename-tab repo's optional auto-rename layer. Wire it up with
# `./install.sh --with-hooks`. Scripts resolve their own location, so the repo
# can live anywhere.
set -euo pipefail

# Recursion guard: the worker calls `claude -p`, which starts a fresh Claude
# session that would fire this same hook. Bail out when we are already running
# underneath our own worker.
[ -n "${RENAME_TAB_HOOK_ACTIVE:-}" ] && exit 0

HOOK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_common.sh
. "$HOOK_DIR/_common.sh"

# Only label the tab we actually live in. See require_tab_id in _common.sh.
require_tab_id

payload="$(cat)"
prompt="$(printf '%s' "$payload" | jq -r '.prompt // empty' 2>/dev/null || true)"
[ -z "$prompt" ] && exit 0

# Not every UserPromptSubmit is a human typing. The harness routes task
# notifications and similar machinery through the same event, and labelling the
# tab after those names work the user never asked for. They arrive as an XML-ish
# tag at the start of the prompt, so skip those.
case "$prompt" in
  '<'[a-z]*'>'*) log "SKIP   harness-generated prompt tab=$HERDR_TAB_ID"; exit 0 ;;
esac

# Fully detach the slow work (model call + rename) so this hook returns now.
setsid bash "$HOOK_DIR/rename-tab-worker.sh" "$prompt" \
  >/dev/null 2>&1 </dev/null &

exit 0
