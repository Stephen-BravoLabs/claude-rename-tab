#!/usr/bin/env bash
# Install the rename-tab Claude Code skill by symlinking this repo into the
# Claude Code skills directory (default: ~/.claude/skills/rename-tab).
# Override the location with CLAUDE_SKILLS_DIR.
#
# Pass --with-hooks to ALSO enable the optional auto-rename layer: two hooks that
# relabel the tab from each prompt and reset it to "unassigned" on session end.
# That layer calls a cheap model (`claude -p --model haiku`) once per prompt, so
# it is opt-in. Override the settings file it writes with CLAUDE_SETTINGS
# (default: ~/.claude/settings.local.json).
set -euo pipefail

with_hooks=0
for arg in "$@"; do
  case "$arg" in
    --with-hooks) with_hooks=1 ;;
    -h|--help)
      echo "usage: ./install.sh [--with-hooks]"
      echo "  --with-hooks   also wire the auto-rename hooks into settings.local.json"
      exit 0 ;;
    *) echo "install: unknown argument '$arg' (try --help)" >&2; exit 2 ;;
  esac
done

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
chmod +x "$repo"/*.sh "$repo"/hooks/*.sh 2>/dev/null || true

echo "installed: $dest -> $repo"
echo "invoke it in a Claude Code session with /rename-tab"

if [ "$with_hooks" -eq 1 ]; then
  echo
  bash "$repo/hooks/install-hooks.sh"
fi
