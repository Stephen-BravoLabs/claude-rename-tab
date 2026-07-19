#!/usr/bin/env bash
# Remove the rename-tab skill symlink from the Claude Code skills directory.
# Leaves this repo untouched. Override the location with CLAUDE_SKILLS_DIR.
set -euo pipefail

skills_dir="${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}"
dest="$skills_dir/rename-tab"

if [ -L "$dest" ]; then
  rm -f "$dest"
  echo "uninstalled: removed symlink $dest"
elif [ -e "$dest" ]; then
  echo "uninstall: '$dest' is a real directory, not a symlink from this repo; leaving it alone." >&2
  exit 1
else
  echo "uninstall: nothing to do; '$dest' does not exist."
fi
