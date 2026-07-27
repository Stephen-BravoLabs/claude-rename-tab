#!/usr/bin/env bash
# rename-tab.sh - rename the herdr tab this agent is running in.
#
# Usage: rename-tab.sh <label...>
#   The label must be 3 words or fewer (words split on whitespace, "-", or "_").
#   Resolves the current tab from $HERDR_TAB_ID, falling back to the focused tab.
set -euo pipefail

if ! command -v herdr >/dev/null 2>&1; then
  echo "error: herdr CLI not found on PATH" >&2
  exit 1
fi

# Join all args into one label and trim surrounding whitespace.
label="$*"
read -r label <<< "$label" || true   # trims leading/trailing whitespace via IFS
if [ -z "${label:-}" ]; then
  echo "usage: rename-tab.sh <label>   (1-3 words)" >&2
  exit 2
fi

# Enforce <=3 words. Treat "-" and "_" as word separators too, so hyphenated
# names like "Fix-Login-Bug" are still counted as three words.
read -ra _words <<< "${label//[-_]/ }"
if [ "${#_words[@]}" -gt 3 ]; then
  echo "error: label \"$label\" has ${#_words[@]} words; keep it to 3 or fewer." >&2
  exit 3
fi

# Resolve the tab id: prefer herdr's env var, else the currently focused tab.
#
# The focused-tab fallback exists for a person running this by hand inside a
# pane. It is actively wrong for automation: a caller with no $HERDR_TAB_ID is
# not in a tab at all, so "the focused tab" is somebody else's work. Callers that
# must address one specific tab set RENAME_TAB_REQUIRE_TAB_ID=1 to turn it off.
tab_id="${HERDR_TAB_ID:-}"
if [ -z "$tab_id" ] && [ -n "${RENAME_TAB_REQUIRE_TAB_ID:-}" ]; then
  echo "error: HERDR_TAB_ID is unset and RENAME_TAB_REQUIRE_TAB_ID is set;" >&2
  echo "       refusing to rename the focused tab." >&2
  exit 5
fi
if [ -z "$tab_id" ]; then
  tab_id=$(herdr tab list 2>/dev/null | python3 -c '
import sys, json
try:
    d = json.load(sys.stdin)
    for t in d.get("result", {}).get("tabs", []):
        if t.get("focused"):
            print(t["tab_id"]); break
except Exception:
    pass
' 2>/dev/null || true)
fi

if [ -z "$tab_id" ]; then
  echo "error: could not determine the current herdr tab." >&2
  echo "       (HERDR_TAB_ID is unset and no focused tab was found - are you inside a herdr pane?)" >&2
  exit 4
fi

herdr tab rename "$tab_id" "$label" >/dev/null
echo "Renamed tab $tab_id -> \"$label\""
