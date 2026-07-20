#!/usr/bin/env bash
# Remove the rename-tab skill symlink from the Claude Code skills directory, and
# remove the auto-rename hooks from the settings file if they were installed.
# Leaves this repo untouched. Override the skills location with CLAUDE_SKILLS_DIR
# and the settings file with CLAUDE_SETTINGS.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skills_dir="${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}"
dest="$skills_dir/rename-tab"

if [ -L "$dest" ]; then
  rm -f "$dest"
  echo "uninstalled: removed symlink $dest"
elif [ -e "$dest" ]; then
  echo "uninstall: '$dest' is a real directory, not a symlink from this repo; leaving it alone." >&2
else
  echo "uninstall: nothing to do; '$dest' does not exist."
fi

# Always try to strip the hooks too; the script is a no-op if they were never
# installed.
bash "$repo/hooks/uninstall-hooks.sh"
