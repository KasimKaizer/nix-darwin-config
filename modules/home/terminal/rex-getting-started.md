# Getting started with Rex

Install and update Rex through the app. Use Rex Settings for appearance,
notifications, and personal shortcuts. Home Manager generates `init.lua` from
[rex.nix](rex.nix).

## Directories, projects, and worktrees

| Shortcut | What it opens |
| --- | --- |
| `⇧⌘G` | Rex’s **Go to Directory…** picker for browsing folders. Close terminal Find first if it is open. |
| `⌃⌘I` | Rex’s **Insert Path…** picker. Type `cd ` first to insert a shell-escaped path into the command. |
| `⌃⌘P` | **Switch Project…**. Opens a Rex session for the chosen project. |
| `⌃⌘T` | **Switch Git Worktree…**. Opens a Rex session for a worktree of the Git repository in the focused pane. |
| `⌘K` | Rex’s **Change Session…** picker for open sessions. |

In a Rex zsh prompt, type `cd ` to show directory choices. Type part of a
directory name and use **Tab** to complete it or select from multiple matches.
`cd` is an alias for zoxide’s `z`. Use `zi` to search remembered directories
interactively.

The project picker lists the flake checkout and immediate subdirectories of
`~/Developer/projects`, `~/Developer/web-projects`, `~/Developer/IdeaProjects`,
and `~/Developer/Exercism`. The worktree picker shows existing worktrees
with their branch names where available. Use `wt switch --create <branch>` to
create one.

Both pickers open a plain shell on first use and return to the existing session
on subsequent selections. They store the association by canonical directory
path in `$XDG_STATE_HOME/rex/project-sessions/`, so two same-named
checkouts can have their own sessions and renaming a session preserves the
association. The pickers also read existing associations from
`project-sessions.json`.

## Codex

Use `co` to start Codex and `cor` to resume a conversation. Both use the
`lean` profile. Open a shell beside Codex with Rex’s native split shortcuts
(`⌘D` right, `⇧⌘D` below).

## Apply and troubleshoot

After applying the Nix configuration with `nixswitch`, run these commands
inside Rex:

```sh
rex config check
rex config reload
rex keymap
```

Open a new shell to pick up the directory-completion widget. App-recorded shortcuts in
**Settings → Shortcuts** take precedence over Lua bindings. A reference to a
missing `rex-workflow` executable means the server still has the older
configuration loaded. Use **Reload Config** from the command palette or
`rex config reload`. Start the worktree picker from a pane inside a Git
repository.

See the [Rex Mac shortcuts](https://www.superlogical.com/rex/docs/reference/mac-actions),
[Rex configuration docs](https://www.superlogical.com/rex/docs/customize/config),
and [configuration research](rex-research.md).
