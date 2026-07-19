#!/usr/bin/env bash
# Install the rename-tab Claude Code skill by symlinking this repo into the
# Claude Code skills directory (default: ~/.claude/skills/rename-tab).
# Override the location with CLAUDE_SKILLS_DIR.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skills_dir="${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}"
dest="$skills_dir/rename-tab"

mkdir -p "$skills_dir"

if [ -e "$dest" ] || [ -L "$dest" ]; then
  if [ -L "$dest" ]; then
    echo "install: replacing existing symlink $dest"
    rm -f "$dest"
  else
    echo "install: '$dest' already exists and is a real directory." >&2
    echo "install: move it aside (e.g. mv '$dest' '$dest.bak') and re-run." >&2
    exit 1
  fi
fi

ln -sfn "$repo" "$dest"
chmod +x "$repo"/*.sh 2>/dev/null || true

echo "installed: $dest -> $repo"
echo "invoke it in a Claude Code session with /rename-tab"
