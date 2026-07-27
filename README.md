# rename-tab

A [Claude Code](https://claude.com/claude-code) skill that renames the
[herdr](https://herdr.dev) tab an agent is running in, based on what the agent is
currently working on.
Labels are kept to **3 words or fewer** so they stay readable in the sidebar and
tab bar.

When you have several agents running across herdr tabs, they all default to
generic names.
This skill lets the agent (or you) label its own tab with a short, specific name
like `Fix Login Bug` or `Users Pagination`, so you can tell them apart at a glance.

## Requirements

- [herdr](https://herdr.dev) - the agent must be running inside a herdr pane
  (the skill reads `$HERDR_TAB_ID`, which herdr sets automatically).
- [Claude Code](https://claude.com/claude-code) with skills enabled.
- `bash` and `python3` (python3 is only used as a fallback to find the focused
  tab when `$HERDR_TAB_ID` is unset).

## Install

Clone the repo and run the installer, which symlinks it into your Claude Code
skills directory (`~/.claude/skills/rename-tab` by default):

```bash
git clone https://github.com/Stephen-BravoLabs/claude-rename-tab.git
cd claude-rename-tab
./install.sh
```

Override the target directory with `CLAUDE_SKILLS_DIR` if your skills live
elsewhere:

```bash
CLAUDE_SKILLS_DIR=/path/to/skills ./install.sh
```

Uninstall (removes the symlink and any installed hooks, leaves the repo alone):

```bash
./uninstall.sh
```

### Optional: automatic renaming

Beyond the on-demand `/rename-tab` skill, the repo ships an **auto-rename layer**:
two [hooks](https://docs.claude.com/en/docs/claude-code/hooks) that keep the tab
label in sync without you asking.

- **`UserPromptSubmit` -> `hooks/rename-tab-from-prompt.sh`** - on each prompt,
  detaches a worker that asks a cheap model (`claude -p --model haiku`) for a
  1-3 word label and applies it, so the tab tracks the current task.
- **`SessionEnd` -> `hooks/rename-tab-unassign.sh`** - resets the tab to
  `unassigned` when you end the session with `/clear`, `/logout`, or `/exit` /
  Ctrl+D (reason `prompt_input_exit`).

Because it calls a model once per prompt, it is **opt-in**. Enable it with:

```bash
./install.sh --with-hooks
```

That wires both hooks into `~/.claude/settings.local.json` (override with
`CLAUDE_SETTINGS`). It is idempotent - re-running just repoints the entries and
never duplicates them, and it leaves your other hooks and settings untouched.
Restart your Claude Code session for the hooks to take effect.

> **Scope caveat.** In some Claude Code versions, hooks in
> `~/.claude/settings.local.json` only fire for sessions whose working directory
> is your home directory - sessions started in other project directories (e.g.
> git worktrees) never load them. If auto-rename works in some projects but not
> others, wire the hooks into your **user-global** `~/.claude/settings.json`
> instead (the same file that holds globally-applied hooks), e.g.
> `CLAUDE_SETTINGS=~/.claude/settings.json ./hooks/install-hooks.sh`. That file
> applies to every session regardless of directory.

Every firing appends a line (`FIRE`/`RENAME`/`NOOP`/`SKIP`/`END`/`ERROR`) to
`~/.claude/rename-tab.log` (override with `RENAME_TAB_LOG`) so the behaviour
stays visible. A nested-session recursion guard (`RENAME_TAB_HOOK_ACTIVE`) stops
the worker's own `claude -p` from re-firing the hooks.

#### What the hooks refuse to do

The hooks are installed globally, so they fire for every Claude session on the
machine - including headless ones that are not in a herdr pane at all. Three
guards keep that from putting a wrong name on a tab:

- **No tab, no rename.** A session with no `$HERDR_TAB_ID` is not in a tab, so
  the hooks exit rather than fall back to the focused tab. Without this, a
  background session (a `no-mistakes` worktree run, a scheduled agent) renames
  whichever tab you happen to be looking at. The focused-tab fallback still
  works when *you* run `rename-tab.sh` by hand; callers can disable it with
  `RENAME_TAB_REQUIRE_TAB_ID=1`.
- **A failed model call changes nothing.** If `claude -p` errors or is killed by
  the 45s timeout, the worker stops. It never treats partial output as a label.
- **Replies are validated, not truncated.** Only a genuine 1-3 word label is
  applied. Prose (`I need to check the...`), markdown scaffolding (` ```json `),
  and anything with sentence punctuation is rejected and the existing name is
  kept - a name the model got wrong is worth less than the correct one already
  on the tab.

Harness-generated prompts (task notifications and similar, which arrive as an
XML-ish tag) are also skipped, since they are not tasks you asked for.

Run the regression tests for these with:

```bash
bash tests/test-hooks.sh
```

Remove just the hooks (keep the skill) with:

```bash
./hooks/uninstall-hooks.sh
```

## Usage

Inside a Claude Code session running in a herdr pane:

- **Let the agent name the tab after its task:**

  > /rename-tab

  The agent derives a 1-3 word Title-Case label from whatever it is working on
  and renames the tab.

- **Give it an explicit name:**

  > /rename-tab Fix Login Bug

- **Ask in plain language:** "name this tab after what you're working on" or
  "rename the tab to Auth Refactor" also triggers the skill.

You can also run the underlying script directly:

```bash
bash ~/.claude/skills/rename-tab/rename-tab.sh Fix Login Bug
```

## How it works

The script:

1. Joins its arguments into a single label and trims whitespace.
2. Enforces the 3-word limit. Words are counted after splitting on whitespace,
   `-`, and `_`, so `Fix-Login-Bug-Now` is correctly rejected as four words.
   Over-long labels are **rejected**, not silently truncated, so you never get a
   mangled half-name.
3. Resolves the current tab id from `$HERDR_TAB_ID`, falling back to the focused
   tab reported by `herdr tab list`. Set `RENAME_TAB_REQUIRE_TAB_ID=1` to turn
   that fallback off and fail instead - automated callers should, so they can
   never rename a tab that is not theirs.
4. Calls `herdr tab rename <tab_id> <label>`.

## License

MIT - see [LICENSE](LICENSE).
