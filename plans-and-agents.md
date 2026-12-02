# Plans and Agents: One File per Task, Status from GitHub

Each piece of work gets one markdown file in `~/plans`. Agents read the plan, do the work and write back into it. Whether the work is done comes from GitHub, not from a list you keep up to date. There is no long-running coordinator agent and no index file: any new session can pick up any plan, because everything it needs is in the file.

| Command | What it does |
|---------|--------------|
| `plans` | Open plans across all projects, each with the live state of its PRs |
| `plans <project>` | The same for one project |
| `plans -a` | Also show `done` and `dropped` |
| `plan <slug> [title]` | Capture a draft for the repo you are in; with no title, open it in the editor |
| `/plan-write <slug>` | In Claude Code: turn a draft into a plan an agent can run without questions |
| `/plan-run <slug>` | In Claude Code: start a background agent on a `ready` plan |
| `/plan-retro` | In Claude Code: the monthly retro over finished plans |

The shell commands also work inside Claude Code as `! plans` or `! plan <slug> <title>` (always give `plan` a title there, the `!` shell cannot open an editor), and agents run them through their Bash tool.

```
$ plans
active   api/rate-limit.md #812:MERGED #815:OPEN
active   web/search-dropdown.md #841:MERGED #840:MERGED  <- all merged
draft    web/cookie-banner.md
ready    web/csv-export.md
```

`<- all merged` means every PR of an `active` plan has merged. Read its log, then set it to `done` or add the next PR.

---

## Layout

```
~/plans/                  its own private git repo, not part of dotfiles
  <project>/              the main checkout's directory name, the same in every worktree
    <slug>.md             one file per task, never moved or renamed
```

The status lives in the front matter, not in folders, so a file keeps its path for life. Links and agent prompts that point to it never break, and git history stays on one path.

`~/plans` holds work notes, so it is a separate repo with a private remote (or none). This dotfiles repo is public and only holds this document, the shell functions and the skills.

---

## Plan file

```markdown
---
status: draft          # draft | ready | active | done | dropped
repo: owner/name       # where the PRs live, for gh
prs: [812, 815]
blocked_by: [other-slug]
---
# Title

## Why
The problem, with links to the issue, alert or thread.

## Decisions
Every design choice made up front, so the agent that runs the plan never has to ask.

## PRs
The split, one logical change each, in merge order. Note which ones can run in parallel.

## Verify
Commands that prove it works: tests, a curl, a query. For a bug, the command that showed it first.

## Log
- 2026-12-02 PR #812 opened; rate limit now per key, not per IP.
```

| Status | Meaning | Set by |
|--------|---------|--------|
| `draft` | An idea or an investigation. Open questions are allowed | you or an agent, when the idea is captured |
| `ready` | The decisions are made and it can be run without questions | you, after reading it |
| `active` | At least one PR is open | the agent, when it opens the first PR |
| `done` | Every PR has merged and the log says nothing is left | you, when `plans` flags it |
| `dropped` | Not doing it. Add one line to the log saying why | you |

An investigation that ends without a code change stays `draft` with its findings in the log, or becomes `dropped`.

---

## Daily flow

1. **Capture.** An idea, a bug, an alert or a small todo: `plan <slug> <one line>` from inside the repo writes the draft with its front matter. Or ask an agent to write it with what it can see now (links, error text, related PRs). Seconds, so nothing gets lost. A small todo can stay a one-line draft and never become a full plan.
2. **Write.** Later, in a session on a stronger model: `/plan-write <slug>`. It brainstorms, then writes the plan into the same file. It is ready when Decisions and Verify leave nothing to ask. Read it and set `ready`.
3. **Run.**
   - Interactive: `feat <branch>`, then start the agent with `implement ~/plans/<project>/<slug>.md`.
   - Background: `/plan-run <slug>` from a Claude Code session in the repo. It runs `claude --bg -w <slug> --add-dir ~/plans "implement ~/plans/<project>/<slug>.md"`, which works in `.claude/worktrees/<slug>` on branch `worktree-<slug>`. `claude agents` lists running agents; `claude logs <id>` and `claude attach <id>` follow one.
4. **Follow.** Run `/steward` in the session that opened the PR to watch CI and review comments until merge.
5. **Close.** `plans` flags the plan once everything has merged. Set `done`, then remove the worktree: `wt remove` in the feature window (see `agents-and-worktrees.md`), or `claude rm <id>` for a background run.
6. **Retro**, on the first of the month: `/plan-retro`.

---

## Examples

### An issue from start to end

A teammate assigns you `acme/issues#412`: "Search dropdown shows stale results after fast typing". The code lives in `acme/web`, checked out at `~/code/web`.

**Capture.** From the repo or any of its worktrees:

```
$ cd ~/code/web
$ plan search-stale-results acme/issues#412 search dropdown shows stale results
/Users/you/plans/web/search-stale-results.md
```

```markdown
---
status: draft
repo: acme/web
prs: []
blocked_by: []
---
# acme/issues#412 search dropdown shows stale results

## Why

## Log
- 2026-12-02 Captured.
```

To have an agent collect the context instead:

```
Read acme/issues#412 (gh issue view 412 -R acme/issues --comments) and fill the Why of
~/plans/web/search-stale-results.md with the problem, the repro and links. Keep it a draft.
```

**Write.** In a Claude Code session on a stronger model, from the repo:

```
> /plan-write search-stale-results
```

Read the result. When nothing is left to ask, set `status: ready` yourself.

**Run.**

```
$ feat fix/search-stale-results                                  # worktree, window, nvim
$ claude "implement ~/plans/web/search-stale-results.md"         # in a pane of that window
```

Or in the background, without a window, from a Claude Code session in the repo:

```
> /plan-run search-stale-results
```

When the agent opens PR #841, it updates the plan:

```markdown
status: active
prs: [841]
...
## Log
- 2026-12-02 Captured.
- 2026-12-03 PR #841 opened; requests now carry a sequence number and old responses are dropped.
```

**Follow and close.**

```
$ plans web
active   web/search-stale-results.md #841:OPEN
...after the merge...
active   web/search-stale-results.md #841:MERGED  <- all merged
```

Read the log, set `status: done`, then `wt remove` (or `claude rm <id>` for a background run).

### A small todo

Not everything needs a full plan:

```
$ plan bump-node-22 move CI to node 22
```

It stays a one-line `draft` in `plans` until you do it, turn it into a full plan, or set it to `dropped` with a line in the log saying why.

### Several PRs, one after another

```markdown
---
status: active
repo: acme/api
prs: [812, 815]
blocked_by: []
---
```

```
$ plans api
active   api/rate-limit.md #812:MERGED #815:OPEN
```

`<- all merged` only shows when every PR has merged. An agent usually opens every PR in `## PRs` in one run. If one is left, `claude attach <id>` and ask for it.

### A plan waiting on another

```markdown
blocked_by: [rate-limit]
```

`blocked_by` names other plan slugs in the same project. `/plan-run` refuses to start the plan until each of them is `done`. `plans` does not check it, so when you start a plan by hand, check it yourself.

### What `plans` can show

```
$ plans -a
active   api/rate-limit.md #812:MERGED #815:OPEN
active   api/webhooks.md #900:?
active   web/search-stale-results.md #841:MERGED  <- all merged
done     web/csv-export.md #790:MERGED
draft    web/bump-node-22.md
draft    web/notes.md
invalid  web/broken.md
ready    web/cookie-banner.md
```

`web/notes.md` has no front matter, `web/broken.md` has front matter that is not valid YAML, and `#900:?` means `gh` could not see the PR (see the table under the `plans` function below).

### `plan` refusing input

```
$ plan auth/login fix login
usage: plan <slug> [title...], slug in a-z 0-9 -
$ plan search-stale-results again
plan: /Users/you/plans/web/search-stale-results.md exists
$ cd /tmp && plan x y
plan: not in a git repo
```

---

## Pieces

### 1. The plans repo

```sh
mkdir -p ~/plans && git -C ~/plans init
```

Commit whenever it suits you; `git -C ~/plans add -A && git -C ~/plans commit -m wip` is enough. Plain `commit -a` would miss new plans. History is the point, not the messages.

### 2. Agent instructions (`claude/.claude/CLAUDE.md`)

The `# Plans` section tells every agent:

- where plans live, and how to work out `<project>` from a worktree
- to create a plan with `plan <slug> <title>`, so the front matter is always the same
- to add the PR number and set `active` when it opens a PR
- to add a dated `## Log` line before its last reply on a plan's work
- never to set `ready`, `done` or `dropped`

A project whose own `AGENTS.md` or `CLAUDE.md` names a plan path wins over this.

### 3. `plans` function (`shell/.zshrc`)

Needs `yq` (v4) and `gh`. One `yq` call per plan reads the front matter, then one `gh` call per PR reads its state.

| Shown | Meaning |
|-------|---------|
| `draft` with no PRs | Also used for a file without front matter, such as a loose note |
| `invalid` | The front matter is not valid YAML. Fix the file |
| `#812:?` | `gh` could not see the PR: `repo` is empty or wrong, the number is wrong, or you have no access |

### 4. `plan` function (`shell/.zshrc`)

- **Project:** the main checkout's directory name, from git's common dir, so a worktree files under the same project.
- **`repo`:** taken from a GitHub `origin` URL. Left empty for any other remote; fill it in by hand.
- **Slug:** only `a-z`, `0-9` and `-`. A slash or dot would put the file where `plans` never looks.
- **Existing slug:** with a title it refuses to overwrite; without one it opens the file.

Both functions read `PLANS_DIR` instead of `~/plans` when it is set, which is handy for testing them on a scratch folder.

### 5. Skills (`claude/.claude/skills/`)

Three skills you type in Claude Code. Each sets `disable-model-invocation: true`, so agents never load or fire them on their own and they cost no context. Stow links them into `~/.claude/skills/`.

| Skill | What it does |
|-------|--------------|
| `plan-write` | Brainstorms with you, then writes the plan into the draft's own file |
| `plan-run` | Starts the background agent after checking status, blockers and repo |
| `plan-retro` | Reads last month's finished plans and your feedback memories, proposes edits, applies the ones you pick |

Each skill's `SKILL.md` holds its exact steps.

The retro is how mistakes turn into rules and stale memory gets pruned. Nothing else does that.

---

## Why it is built this way

- **Status is stored once.** PR state comes from GitHub on every run, so it cannot go stale. Moving files between folders, or keeping an index, means bookkeeping that goes wrong the first busy week.
- **No coordinator.** A long-running agent that watches everything collects context until it loops or forgets. Here every session starts fresh from the file, so handing off needs nothing.
- **Tools that already exist.** Worktrees, background agents and PR watching are built into the agent and `wt`. The only new code is the `plans` and `plan` functions, about 40 lines in `shell/.zshrc`, and three short skills.
- **Memory is for facts, plans are for work.** Memory is loaded into every session, so task status there costs tokens everywhere and rots quietly.

---

## Gotchas

- `~/plans` is outside the repo you work in. Interactive sessions ask before reading it the first time; background ones need `--add-dir ~/plans`.
- Cloud agents and scheduled cloud tasks cannot see `~/plans`. Give it a private remote if you want them to read plans.
- `plans` calls `gh` once per PR. With many active plans it takes a few seconds.
- Keep one plan per logical change. If it needs more than four PRs, split the plan.
- `claude --bg` only starts in a trusted folder. Run `claude` in a new repo once and accept the prompt first.
