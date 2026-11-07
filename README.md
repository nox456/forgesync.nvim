# forgesync.nvim

A thin Neovim layer over the [`forgesync`](https://github.com/nox456/forgesync)
CLI. It runs your GitHub and Linear → Notion sync from inside the editor — in
the background, with notifications, and with auto-sync when you switch
projects.

The plugin **never reimplements sync logic**. Every field-ownership rule, status
mapping, and GitHub/Linear/Notion call lives in the Go CLI, where it's already
tested. forgesync.nvim shells out to the binary with `--json`, parses the result,
and summarizes it. The Lua side stays deliberately thin.

> **Heads up:** forgesync.nvim is the front-end. The actual syncing is done by the
> `forgesync` CLI (v1.0.0 or later), which you must install and configure
> **first**. See [Requirements](#requirements).

---

## What it does

Two features, both built on `forgesync sync`.

### Background sync with notifications

`:ForgeSync {scope}` runs `forgesync sync` for one Notion project — a GitHub repo
(`owner/name`) or a Linear team (`ENG`) — in the background, without blocking the
editor. You get a notification when it starts and a summary when it finishes
(`2 created, 1 updated`), or the error message if it fails. If a provider fails
partway (an expired GitHub token, say), the summary comes with a warning that
lists each error instead of a plain success. A built-in guard prevents two syncs
from running at once.

### Auto-sync on project switch

When you switch to a **tracked** project (one with a Project in your Notion
Projects database), forgesync.nvim runs a sync for just that project. It notices
the switch on its own — no hook to wire up. Untracked projects are left alone.
Repos whose issues live in Linear sync their team instead, through the
[`repos`](#configuration) option. See
[Auto-sync on project switch](#auto-sync-on-project-switch-1).

---

## Requirements

| Requirement | Why | Required? |
| ----------- | --- | --------- |
| [`forgesync` CLI](https://github.com/nox456/forgesync) **v1.0.0 or later**, installed **and configured** | Does the actual syncing | Yes |
| **Neovim ≥ 0.10** | Uses `vim.system()` for non-blocking subprocesses | Yes |
| A `vim.notify` handler (e.g. [snacks.nvim](https://github.com/folke/snacks.nvim)) | Renders the start/finish notifications | Recommended |
| [GitHub CLI](https://cli.github.com/) (`gh`), authenticated | Resolves a directory's repo for auto-sync and `:ForgeSyncRepository` | For auto-sync and `:ForgeSyncRepository` |

### Configure the CLI first

forgesync.nvim assumes `forgesync` is on your `PATH` and already set up with your
GitHub and/or Linear token, your Notion token, and your database IDs. Install it
(one option):

```sh
curl -fsSL https://github.com/nox456/forgesync/releases/latest/download/install.sh | sh
```

then follow the CLI's configuration guide to create
`~/.config/forgesync/config.yaml`. Since v1.0.0, every Notion Project names its
provider (GitHub or Linear); coming from an older CLI, follow its
[upgrade path](https://github.com/nox456/forgesync/blob/v1.0.0/docs/releases/v1.0.0.md#upgrade-path).
Verify it works **before** installing the plugin:

```sh
forgesync projects   # should list your Notion projects with their provider
```

If that command works in your terminal, the plugin will work too.

---

## Installation

### [lazy.nvim](https://github.com/folke/lazy.nvim)

```lua
{
  "nox456/forgesync.nvim",
  lazy = false,
  opts = {
    -- see Configuration below; {} is fine to start
  },
}
```

`opts` is passed straight to the plugin's `setup()`. An empty table uses the
defaults. `lazy = false` matters if your lazy.nvim setup lazy-loads by default
(`defaults = { lazy = true }`, as NvChad does): auto-sync can only notice a
project switch once the plugin is loaded.

Prefer to be explicit? This is equivalent:

```lua
{
  "nox456/forgesync.nvim",
  lazy = false,
  config = function()
    require("forgesync").setup({})
  end,
}
```

---

## Configuration

The plugin is intentionally minimal. Call `setup()` with any options you want to
override:

```lua
require("forgesync").setup({
  auto_sync = true, -- sync the project you switch to
  repos = {
    -- this repo's issues are tracked in Linear team ENG
    ["UnoPago/unopago"] = { team = "ENG" },
  },
})
```

| Option      | Type      | Default | Description |
| ----------- | --------- | ------- | ----------- |
| `auto_sync` | `boolean` | `true`  | Sync the project you switch to when the global or tab working directory changes (`:cd`, `:tcd`, most project pickers). Window-local `:lcd` changes and starting Neovim never sync. |
| `repos`     | `table`   | `{}`    | What a GitHub repo syncs, when it isn't the repo itself. Keys are repos (`owner/name`); each value is `{ team = "KEY" }` to sync a Linear team, or `{ repo = "owner/name" }` to sync another GitHub repo. Repos not listed sync as themselves. |

### Repos tracked in Linear

forgesync.nvim finds a directory's GitHub repo with `gh`, then syncs the Notion
Project with that repo. When a repo's work is tracked in a Linear team instead,
map the repo to the team:

```lua
repos = {
  ["UnoPago/unopago"] = { team = "ENG" },
}
```

Switching to `~/code/unopago`, or running `:ForgeSyncRepository` on it, then runs
`forgesync sync --team ENG`. Each repo syncs
exactly one project: a mapped repo syncs its target only, never also the repo's
own GitHub Project. Keys and values match case-insensitively. An invalid entry
is reported once at startup and ignored; the rest keep working.

---

## Usage

### Commands

| Command                       | Action |
| ----------------------------- | ------ |
| `:ForgeSync {scope}`          | Run a background sync for one Notion project: a GitHub repo (`owner/name`) or a Linear team key (`ENG`). <kbd>Tab</kbd> completes from `forgesync projects`. |
| `:ForgeSyncRepository {path}` | Resolve the repo at `{path}`, apply `repos`, confirm the project is in Notion, and sync it. Accepts `~` and paths with spaces. |

### Auto-sync on project switch

With `auto_sync = true` (the default), forgesync.nvim listens for `DirChanged`.
When the global or tab working directory changes — `:cd`, `:tcd`, or a project
picker that uses them, such as
[telescope-project.nvim](https://github.com/nvim-telescope/telescope-project.nvim)'s
project selection — it:

1. resolves the directory's GitHub repo with `gh`,
2. applies your `repos` mapping,
3. checks the project is in your Notion Projects database, and
4. runs one background sync for it.

A directory that isn't a GitHub repo, or whose project isn't in Notion, is left
alone without a notification. Moving around inside the project you last synced
(a `:cd` into a subdirectory, say) doesn't sync it again. Window-local `:lcd`
changes and starting Neovim never trigger a sync.

> **Upgrading?** Earlier versions needed a
> `vim.cmd("ForgeSyncRepository " .. vim.fn.getcwd())` line in your picker's
> hook. Delete it: the picker's directory change now triggers the sync, and
> keeping the line attempts a second sync on every switch (you'd see
> "Already syncing...").

`:ForgeSyncRepository {path}` runs the same steps by hand, for any directory and
whatever `auto_sync` is set to — e.g. `:ForgeSyncRepository ~/code/some-project`.
Unlike auto-sync, it reports every outcome, including a repo that isn't tracked.

---

## How it works

```
  :ForgeSync / project switch
        │
        ▼
  forgesync.nvim ──vim.system──▶ forgesync (Go) ──▶ GitHub / Linear + Notion
        ▲                              │
        └────────── --json ───────────┘
        │
        ▼
  vim.notify
```

Only one module ever touches JSON or spawns the binary; the rest of the plugin
works with plain Lua tables. All sync rules stay in the CLI, so the plugin can't
drift out of step with them — and changing how it talks to the CLI later is a
one-module change.

---

## Troubleshooting

| Symptom | Likely cause |
| ------- | ------------ |
| `forgesync: command not found` | The CLI isn't installed or isn't on Neovim's `PATH`. Confirm with `:!forgesync version`. |
| `forgesync >= 1.0.0 is required` | Your CLI predates providers. Run `forgesync update`, then migrate your Notion workspace as its [upgrade path](https://github.com/nox456/forgesync/blob/v1.0.0/docs/releases/v1.0.0.md#upgrade-path) describes. |
| "Sync failed" with a config error | The CLI isn't configured. Run `forgesync projects` in a terminal to see the real error. |
| "Synced with N errors" | The sync ran, but a provider failed — an expired token, for example. Each line names the provider, Project, or issue; fix it in the CLI's config. |
| No notifications appear | No `vim.notify` handler is installed. Add snacks.nvim (or noice.nvim) for a proper notifier. |
| Auto-sync never runs | `auto_sync` is `false`, the plugin is lazy-loaded (see [Installation](#installation)), your picker changes directory with `:lcd`, `gh` isn't authenticated, or the project isn't in Notion. Run `:ForgeSyncRepository .` to see which. |
| `No project found for repo …` / `team …` | Notion has no Project with that repo or team key — for a Linear team, check the `repos` entry and the Project's `teamKey`. A Project added after Neovim started isn't seen until you restart Neovim: the projects list is cached per session. |

---

## Roadmap

- [ ] Configurable `forgesync` binary path (currently assumed on `PATH`)
- [ ] Persisted tracked-projects cache between sessions
