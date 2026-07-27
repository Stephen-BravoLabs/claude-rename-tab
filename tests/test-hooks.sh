#!/usr/bin/env bash
# Regression tests for the auto-rename hook layer.
#
# Each test covers a way the hooks were previously observed to put a wrong name
# on a tab. `claude` and `herdr` are stubbed on PATH, so nothing here touches a
# real session or a real tab.
#
# Run: bash tests/test-hooks.sh
set -uo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOKS="$REPO_DIR/hooks"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
BIN="$TMP/bin"; mkdir -p "$BIN"

# --- stubs -------------------------------------------------------------------
# `claude` replies with $STUB_CLAUDE_OUT and exits $STUB_CLAUDE_RC.
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "${STUB_CLAUDE_OUT:-}"
exit "${STUB_CLAUDE_RC:-0}"
EOF

# `herdr` records every invocation so a test can assert a rename did not happen.
cat >"$BIN/herdr" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$HERDR_CALLS"
[ "${1:-}" = "tab" ] && [ "${2:-}" = "list" ] && \
  printf '%s\n' '{"result":{"tabs":[{"tab_id":"wZ:t9","focused":true,"label":"Someone Elses Work"}]}}'
exit 0
EOF
chmod +x "$BIN/claude" "$BIN/herdr"
export PATH="$BIN:$PATH"

pass=0; fail=0
# run <name> -- sets $LOG/$CALLS fresh for each test
setup() {
  export RENAME_TAB_LOG="$TMP/log.txt"; : >"$RENAME_TAB_LOG"
  export HERDR_CALLS="$TMP/calls.txt";  : >"$HERDR_CALLS"
  export STUB_CLAUDE_RC=0
  unset RENAME_TAB_HOOK_ACTIVE
}
# rename-tab-from-prompt.sh detaches its worker with setsid, so the worker is not
# a child of this shell and `wait` will not see it. Give it time to finish before
# asserting, otherwise a test can pass simply by checking too early.
settle() { sleep 2; }
ok()   { pass=$((pass+1)); printf '  PASS  %s\n' "$1"; }
bad()  { fail=$((fail+1)); printf '  FAIL  %s\n' "$1"
         printf '        log:   %s\n' "$(tr '\n' '|' <"$RENAME_TAB_LOG")"
         printf '        herdr: %s\n' "$(tr '\n' '|' <"$HERDR_CALLS")"; }
# assert_no_rename <name>: herdr was never asked to rename anything
assert_no_rename() {
  if grep -q 'tab rename' "$HERDR_CALLS" 2>/dev/null; then bad "$1"; else ok "$1"; fi
}
# assert_renamed_to <name> <label>
assert_renamed_to() {
  if grep -qF "tab rename wZ:t9 $2" "$HERDR_CALLS" 2>/dev/null \
     || grep -qF "tab rename w1:t1 $2" "$HERDR_CALLS" 2>/dev/null; then ok "$1"; else bad "$1"; fi
}

echo "== Bug 1: sessions outside a herdr tab must not touch the focused tab =="

# A valid label from the stub, so a regressed guard produces a real rename here
# rather than being masked by an empty model reply.
setup; unset HERDR_TAB_ID; export STUB_CLAUDE_OUT="Hijacked Label"
printf '{"prompt":"refactor the auth module"}' | bash "$HOOKS/rename-tab-from-prompt.sh"
settle
assert_no_rename "UserPromptSubmit with no HERDR_TAB_ID leaves the focused tab alone"
unset STUB_CLAUDE_OUT

setup; unset HERDR_TAB_ID
printf '{"reason":"prompt_input_exit"}' | bash "$HOOKS/rename-tab-unassign.sh"
assert_no_rename "SessionEnd with no HERDR_TAB_ID leaves the focused tab alone"

setup; unset HERDR_TAB_ID
RENAME_TAB_REQUIRE_TAB_ID=1 bash "$REPO_DIR/rename-tab.sh" "Some Label" >/dev/null 2>&1
rc=$?
[ $rc -eq 5 ] && ok "rename-tab.sh refuses the focused-tab fallback in strict mode" \
              || bad "rename-tab.sh refuses the focused-tab fallback in strict mode (rc=$rc)"

setup; unset HERDR_TAB_ID
bash "$REPO_DIR/rename-tab.sh" "Manual Label" >/dev/null 2>&1
assert_renamed_to "rename-tab.sh keeps the focused-tab fallback for manual use" "Manual Label"

echo "== Bug 2: a failed model call must not become the tab name =="

setup; export HERDR_TAB_ID=w1:t1
STUB_CLAUDE_RC=124 STUB_CLAUDE_OUT="Execution error" \
  bash "$HOOKS/rename-tab-worker.sh" "do a thing"
assert_no_rename "timed-out model call (rc=124) leaves the tab name unchanged"

echo "== Bug 3: prose and scaffolding must be rejected, not truncated =="

for reply in "I need to understand the codebase first" \
             "I apologize for the confusion" \
             "The current working directory is not a repo" \
             "json" "Title" '```json' "Here is your label: Fix Auth"; do
  setup; export HERDR_TAB_ID=w1:t1
  STUB_CLAUDE_OUT="$reply" bash "$HOOKS/rename-tab-worker.sh" "do a thing"
  assert_no_rename "rejects non-label reply: \"$reply\""
done

echo "== good replies still work =="

for reply in "Fix Auth Bug" "Deploy" '"Refactor Parser"' "**Update Docs**"; do
  setup; export HERDR_TAB_ID=w1:t1
  STUB_CLAUDE_OUT="$reply" bash "$HOOKS/rename-tab-worker.sh" "do a thing"
  expect="$(printf '%s' "$reply" | tr -d '`"*')"
  assert_renamed_to "accepts label: \"$reply\"" "$expect"
done

setup; export HERDR_TAB_ID=w1:t1
STUB_CLAUDE_OUT="NOOP" bash "$HOOKS/rename-tab-worker.sh" "thanks"
assert_no_rename "NOOP still declines to rename"

echo "== Bug 4: harness-generated prompts are not user tasks =="

# STUB_CLAUDE_OUT is a valid label here on purpose: if the harness-prompt guard
# ever regresses, the worker will happily rename the tab and this test fails.
setup; export HERDR_TAB_ID=w1:t1 STUB_CLAUDE_OUT="Notification Label"
printf '{"prompt":"<task-notification> <task-id>abc</task-id> done"}' \
  | bash "$HOOKS/rename-tab-from-prompt.sh"
settle
assert_no_rename "task-notification prompt does not rename the tab"
unset STUB_CLAUDE_OUT

setup; export HERDR_TAB_ID=w1:t1
printf '{"prompt":"fix the login redirect"}' | bash "$HOOKS/rename-tab-from-prompt.sh"
settle
grep -q 'FIRE' "$RENAME_TAB_LOG" && ok "a real typed prompt still reaches the worker" \
                                 || bad "a real typed prompt still reaches the worker"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
