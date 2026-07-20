#!/usr/bin/env bash
# Turn a prompt into a 1-3 word herdr tab label using a cheap model, then apply
# it. Invoked detached by rename-tab-from-prompt.sh, so latency here is fine.
#
# Every firing appends one line to the log (default: ~/.claude/rename-tab.log,
# override with $RENAME_TAB_LOG) so the behaviour is visible:
#   FIRE   - worker started for a prompt
#   RENAME - tab was renamed to the shown label
#   NOOP   - model judged the prompt pure small talk, no rename
#   SKIP   - model returned nothing usable
#   ERROR  - model call or `herdr tab rename` failed
set -uo pipefail

HOOK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$HOOK_DIR/.." && pwd)"

LOG="${RENAME_TAB_LOG:-$HOME/.claude/rename-tab.log}"
mkdir -p "$(dirname "$LOG")" 2>/dev/null || true
log() { printf '%s %s\n' "$(date '+%Y-%m-%dT%H:%M:%S')" "$*" >>"$LOG" 2>/dev/null || true; }

prompt="${1:-}"
[ -z "$prompt" ] && exit 0

# One-line, truncated view of the prompt for the log.
_p="$(printf '%s' "$prompt" | tr '\n' ' ' | cut -c1-80)"
log "FIRE   tab=${HERDR_TAB_ID:-<unset>} prompt=\"$_p\""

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
[ $rc -ne 0 ] && log "ERROR  model call failed rc=$rc"

# Keep only letters, numbers, spaces and hyphens, then take the first 3 words.
clean="$(printf '%s' "$raw" | tr -cd '[:alnum:] -')"
read -r w1 w2 w3 _ <<<"$clean" || true
label="$(printf '%s %s %s' "$w1" "$w2" "$w3" | xargs)"

if [ -z "$label" ]; then
  log "SKIP   empty label (raw=\"$raw\")"
  exit 0
fi
case "$label" in NOOP|Noop|noop) log "NOOP   model declined"; exit 0 ;; esac

# rename-tab.sh resolves the tab from $HERDR_TAB_ID, enforces the 3-word cap,
# and calls `herdr tab rename`.
if bash "$REPO_DIR/rename-tab.sh" $label >/dev/null 2>&1; then
  log "RENAME -> \"$label\""
else
  log "ERROR  rename-tab.sh failed for \"$label\" (tab=${HERDR_TAB_ID:-<unset>})"
fi
