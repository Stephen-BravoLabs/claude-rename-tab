#!/usr/bin/env bash
# Wire the auto-rename hooks into a Claude Code settings file (default:
# ~/.claude/settings.local.json, override with CLAUDE_SETTINGS).
#
# Installs two hooks, both pointing at the scripts in this repo:
#   UserPromptSubmit -> rename-tab-from-prompt.sh  (relabel tab from each prompt)
#   SessionEnd       -> rename-tab-unassign.sh      (reset to "unassigned" on end)
#
# Idempotent: any existing rename-tab hook entries are stripped first, so
# re-running never duplicates them and always repoints to this repo's copies.
set -euo pipefail

command -v jq >/dev/null 2>&1 || { echo "install-hooks: jq is required" >&2; exit 1; }

hook_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
settings="${CLAUDE_SETTINGS:-$HOME/.claude/settings.local.json}"

from_prompt_cmd="bash '$hook_dir/rename-tab-from-prompt.sh'"
unassign_cmd="bash '$hook_dir/rename-tab-unassign.sh'"

mkdir -p "$(dirname "$settings")"
[ -f "$settings" ] || echo '{}' >"$settings"

# Strip any prior rename-tab entries (match by command), then append fresh ones
# for UserPromptSubmit and SessionEnd. Writing to a temp file keeps the original
# intact if jq fails.
tmp="$(mktemp "${TMPDIR:-/tmp}/rename-tab-settings.XXXXXX")"
trap 'rm -f "$tmp"' EXIT

jq \
  --arg fp "$from_prompt_cmd" \
  --arg ue "$unassign_cmd" '
  def strip: map(select(([.hooks[]?.command] | map(test("rename-tab")) | any) | not));
  .hooks = (.hooks // {})
  | .hooks.UserPromptSubmit = ((.hooks.UserPromptSubmit // []) | strip)
      + [ { hooks: [ { type: "command", command: $fp, timeout: 10 } ] } ]
  | .hooks.SessionEnd = ((.hooks.SessionEnd // []) | strip)
      + [ { hooks: [ { type: "command", command: $ue, timeout: 10 } ] } ]
' "$settings" >"$tmp"

mv "$tmp" "$settings"
trap - EXIT

echo "hooks installed into: $settings"
echo "  UserPromptSubmit -> $hook_dir/rename-tab-from-prompt.sh"
echo "  SessionEnd       -> $hook_dir/rename-tab-unassign.sh"
echo "restart your Claude Code session for the hooks to take effect."
