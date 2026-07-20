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

payload="$(cat)"
prompt="$(printf '%s' "$payload" | jq -r '.prompt // empty' 2>/dev/null || true)"
[ -z "$prompt" ] && exit 0

# Fully detach the slow work (model call + rename) so this hook returns now.
setsid bash "$HOOK_DIR/rename-tab-worker.sh" "$prompt" \
  >/dev/null 2>&1 </dev/null &

exit 0
