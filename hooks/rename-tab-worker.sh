#!/usr/bin/env bash
# Turn a prompt into a 1-3 word herdr tab label using a cheap model, then apply
# it. Invoked detached by rename-tab-from-prompt.sh, so latency here is fine.
#
# Every firing appends one line to the log (default: ~/.claude/rename-tab.log,
# override with $RENAME_TAB_LOG) so the behaviour is visible:
#   FIRE   - worker started for a prompt
#   RENAME - tab was renamed to the shown label
#   NOOP   - model judged the prompt pure small talk, no rename
#   SKIP   - model returned nothing label-shaped, so the name was left alone
#   ERROR  - model call or `herdr tab rename` failed
set -uo pipefail

HOOK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$HOOK_DIR/.." && pwd)"
# shellcheck source=_common.sh
. "$HOOK_DIR/_common.sh"

require_tab_id

prompt="${1:-}"
[ -z "$prompt" ] && exit 0

# One-line, truncated view of the prompt for the log.
_p="$(printf '%s' "$prompt" | tr '\n' ' ' | cut -c1-80)"
log "FIRE   tab=$HERDR_TAB_ID prompt=\"$_p\""

# Run from home so the throwaway model call does not pick up project context.
cd "$HOME" 2>/dev/null || true

# Skip logic is deliberately narrow: only pure pleasantries get NOOP. Any prompt
# that continues, refines, or shifts the work gets a fresh label ("rename on task
# shifts"), so the tab tracks what is actually happening instead of freezing on
# the first task of the session.
read -r -d '' instruction <<EOF || true
You label terminal tabs for a coding agent based on the user's latest message. Reply with a 1 to 3 word Title Case label naming the current task (concrete nouns or verbs; no punctuation, no quotes, no filler words like Task, Help, or Please). Reply with exactly NOOP ONLY when the message is pure small talk, a greeting, thanks, or a bare acknowledgement with no task content (for example: "thanks", "ok", "sounds good"). If the message continues, refines, corrects, or shifts the work in any way, produce a label for the current focus - do NOT answer NOOP just because it is a follow-up. Reply with only the label or NOOP and nothing else.

Message:
$prompt
EOF

# Weakest/cheapest model; guard env var stops the nested session re-firing the hook.
raw="$(RENAME_TAB_HOOK_ACTIVE=1 timeout 45 claude -p "$instruction" --model haiku 2>/dev/null | head -n1)"
rc=$?

# A failed call must abort, not fall through. `timeout` kills a hung `claude -p`
# with rc=124, but the CLI may already have printed a partial line - and treating
# that as a label is how tabs ended up named things like "Execution error".
if [ $rc -ne 0 ]; then
  log "ERROR  model call failed rc=$rc (tab name left unchanged)"
  exit 0
fi

# Normalise only what is presentational: surrounding quotes, backticks, markdown
# emphasis and trailing whitespace.
raw="$(printf '%s' "$raw" | sed -e 's/^[[:space:]`"'"'"'*]*//' -e 's/[[:space:]`"'"'"'*]*$//')"

if [ -z "$raw" ]; then
  log "SKIP   empty model reply"
  exit 0
fi
case "$raw" in NOOP|Noop|noop) log "NOOP   model declined"; exit 0 ;; esac

# Validate, do not coerce. The old code stripped punctuation and kept the first
# three words of whatever came back, so a conversational reply ("I need to check
# the...") silently became the tab name. A label the model got wrong is worth
# far less than the correct name already on the tab, so anything that is not
# already label-shaped is rejected outright.
#
# Label-shaped means: 1-3 words, letters/digits/hyphens only, no sentence
# punctuation, and not one of the stray tokens the model emits when it wraps its
# answer in markdown or JSON instead of replying plainly.
reject() { log "SKIP   $1 (raw=\"$raw\")"; exit 0; }

case "$raw" in
  *[.,:\;?!\(\)\{\}\[\]\<\>/\\\|]*) reject "reply contains sentence punctuation" ;;
esac
case "$raw" in
  *[!A-Za-z0-9\ -]*) reject "reply has non-label characters" ;;
esac

read -ra _words <<<"$raw"
[ "${#_words[@]}" -eq 0 ] && reject "no words in reply"
[ "${#_words[@]}" -gt 3 ] && reject "reply is prose, not a label (${#_words[@]} words)"

label="${_words[*]}"

# Stray tokens from a model that answered with scaffolding rather than a label.
case "$label" in
  json|JSON|Json|Title|title|TITLE|Label|label|Output|output|null|None|undefined)
    reject "reply is a scaffolding token" ;;
esac

# rename-tab.sh addresses $HERDR_TAB_ID; RENAME_TAB_REQUIRE_TAB_ID (exported by
# _common.sh) stops it falling back to whatever tab happens to be focused.
if bash "$REPO_DIR/rename-tab.sh" "$label" >/dev/null 2>&1; then
  log "RENAME -> \"$label\""
else
  log "ERROR  rename-tab.sh failed for \"$label\" (tab=$HERDR_TAB_ID)"
fi
