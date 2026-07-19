---
name: rename-tab
description: Rename the herdr tab the agent is running in to a short (<=3 word) label describing the current task. Use when the user asks to name/rename/label the current tab, name the tab after what you're working on, or invokes /rename-tab. Optionally takes an explicit label as arguments.
user-invocable: true
---

# rename-tab

Renames the herdr tab this agent is running in so its label reflects the task at
hand. Tab labels are kept to **3 words or fewer** so they stay readable in the
sidebar and tab bar.

## How to use it

1. **Pick the label.**
   - If the user passed an explicit label as arguments, use that.
   - Otherwise, derive a **1-3 word** label from what this agent is actually
     working on right now (the current task in the conversation), not a generic
     word like "Task", "Work", or "Agent".
   - Use Title Case. Prefer concrete nouns/verbs from the task. Words may be
     separated by spaces or hyphens (both render fine in herdr).

2. **Apply it:**

   ```bash
   bash ~/.claude/skills/rename-tab/rename-tab.sh <label>
   ```

   Example: `bash ~/.claude/skills/rename-tab/rename-tab.sh Fix Login Bug`

3. **Report** the new tab name the script prints.

The script resolves the current tab automatically (from `$HERDR_TAB_ID`, falling
back to the focused tab), enforces the 3-word limit, and calls
`herdr tab rename` under the hood. If it rejects the label for having too many
words, shorten it and run again.

## Good labels

| Task in the conversation                     | Label              |
| -------------------------------------------- | ------------------ |
| Fixing a bug in the login flow               | `Fix Login Bug`    |
| Adding pagination to the users API           | `Users Pagination` |
| Investigating a flaky CI test                | `Flaky CI Test`    |
| Porting dotfiles to Linux                    | `Dotfiles Linux`   |
| Writing release notes                        | `Release Notes`    |

Keep it specific enough that the user can tell tabs apart at a glance.
