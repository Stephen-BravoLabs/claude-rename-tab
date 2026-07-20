#!/usr/bin/env bash
# Remove the auto-rename hooks from a Claude Code settings file (default:
# ~/.claude/settings.local.json, override with CLAUDE_SETTINGS). Strips any hook
# entry whose command references rename-tab, and drops the UserPromptSubmit /
# SessionEnd arrays if they end up empty. Leaves the repo and other hooks alone.
set -euo pipefail

command -v jq >/dev/null 2>&1 || { echo "uninstall-hooks: jq is required" >&2; exit 1; }

settings="${CLAUDE_SETTINGS:-$HOME/.claude/settings.local.json}"
if [ ! -f "$settings" ]; then
  echo "uninstall-hooks: nothing to do; '$settings' does not exist."
  exit 0
fi

tmp="$(mktemp "${TMPDIR:-/tmp}/rename-tab-settings.XXXXXX")"
trap 'rm -f "$tmp"' EXIT

jq '
  def strip: map(select(([.hooks[]?.command] | map(test("rename-tab")) | any) | not));
  if (.hooks | type) == "object" then
    .hooks.UserPromptSubmit = ((.hooks.UserPromptSubmit // []) | strip)
    | .hooks.SessionEnd = ((.hooks.SessionEnd // []) | strip)
    | if (.hooks.UserPromptSubmit | length) == 0 then del(.hooks.UserPromptSubmit) else . end
    | if (.hooks.SessionEnd | length) == 0 then del(.hooks.SessionEnd) else . end
  else . end
' "$settings" >"$tmp"

mv "$tmp" "$settings"
trap - EXIT

echo "hooks removed from: $settings"
