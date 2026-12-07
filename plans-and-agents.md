# Plans and Agents: One File per Task, Status from GitHub

Each piece of work gets one markdown file in `~/plans`. Agents read the plan, do the work and write back into it. Whether the work is done comes from GitHub, not from a list you keep up to date. There is no coordinator agent and no index file: any new session can pick up any plan, because everything it needs is in the file.

| Command | What it does |
|---------|--------------|
| `plans [project]` | Open plans, each with the live state of its PRs. `-a` also shows `done` and `dropped` |
| `plan <slug> [title]` | Capture a draft for the repo you are in; with no title, open it in the editor |
| `/plan-write <slug>` | In Claude Code: turn a draft into a plan an agent can run without questions |
| `/plan-run <slug>` | In Claude Code: start a background agent on a `ready` plan |
| `/plan-retro` | In Claude Code: the monthly retro over finished plans |

`! plans` and `! plan <slug> <title>` work inside Claude Code too (always give `plan` a title there, the `!` shell cannot open an editor).

```
$ plans
active   api/rate-limit.md #812:MERGED #815:OPEN
active   web/search-dropdown.md #841:MERGED  <- all merged
draft    web/cookie-banner.md
ready    web/csv-export.md
```

`<- all merged` means every PR of an `active` plan has merged. Read its log, then set it to `done` or add the next PR. `#812:?` means `gh` could not see the PR (wrong `repo` or number, or no access). `invalid` means the front matter is not valid YAML.

---

## Rex layout

One session per group of repos (Poltio, hio), one tab per project (websdk, api), one pane per plan, labelled with its slug.

| Rex action | Use |
|------------|-----|
| **New Session** / **New Tab** | A session per group, a tab per project in the repo's folder, left open |
| **Split Pane** | One per plan, for the agent. Split again for nvim or a shell |
| `rex block rename <slug>` | Label the pane, so you and Claude can tell plans apart |
| **Close Pane** | When the plan is merged, or to hand over to a fresh session |

To check on a plan without switching, ask Claude in any pane: "how is the `<slug>` pane doing?". It runs `rex capture -b <slug>`.

---

## Files

```
~/plans/                  its own private git repo, not part of dotfiles
  <project>/              the main checkout's directory name, the same in every worktree
    <slug>.md             one file per task, never moved or renamed
```

Status lives in the front matter, not in folders, so a file keeps its path for life. `~/plans` holds work notes, so it has a private remote or none; this public dotfiles repo only holds this document, the shell functions and the skills.

```markdown
---
status: draft          # draft | ready | active | done | dropped
repo: owner/name       # where the PRs live, for gh
prs: [812, 815]
blocked_by: [other-slug]   # same project; /plan-run refuses until each is done
---
# Title

## Why
The problem, with links to the issue, alert or thread.

## Decisions
Every design choice made up front, so the agent never has to ask.

## PRs
The split, one logical change each, in merge order.

## Verify
Commands that prove it works. For a bug, the command that showed it first.

## Log
- 2026-12-02 PR #812 opened; rate limit now per key, not per IP.
```

| Status | Meaning | Set by |
|--------|---------|--------|
| `draft` | An idea or investigation; open questions allowed | you or an agent |
| `ready` | Decisions made, runnable without questions | you, after reading it |
| `active` | At least one PR is open | the agent, on the first PR |
| `done` | Every PR merged, nothing left in the log | you, when `plans` flags it |
| `dropped` | Not doing it; one log line says why | you |

An investigation that ends without a code change stays `draft` with its findings in the log, or becomes `dropped`. Keep one plan per logical change; more than four PRs means split it.

---

## Daily flow

1. **Capture.** `plan <slug> <one line>` from inside the repo writes the draft. Or ask an agent to fill the Why from an issue or alert. A small todo can stay a one-line draft forever.
2. **Write.** In a fresh session at high effort (`claude --effort high`): `/plan-write <slug>`. It is ready when Decisions and Verify leave nothing to ask. Read it, set `ready`.
3. **Run.** Pick one:
   - Pane (default): **Split Pane** in the project's tab, then `pgo <slug>`. It labels the pane and runs `claude -w <slug> --add-dir ~/plans "implement ~/plans/<project>/<slug>.md"`; the agent works in `.claude/worktrees/<slug>` on branch `worktree-<slug>`. If that worktree already exists, `pgo` continues the plan from its last Log line instead (the handover). Extra args go to claude: `pgo <slug> --model sonnet`.
   - With nvim: `feat <branch>` (worktree and nvim), then **Split Pane** and run `claude "implement ~/plans/<project>/<slug>.md"`.
   - Background: `/plan-run <slug>` from a session in the repo. `claude agents`, `claude logs <id>` and `claude attach <id>` follow it.
4. **Follow.** Glance at the pane, or ask Claude about it. Run `/steward` in the session that opened the PR to watch CI and reviews until merge.
5. **Close.** When `plans` flags it, set `done`, then `git worktree remove .claude/worktrees/<slug>`, delete the branch with `git branch -d worktree-<slug>`, and **Close Pane**. Use `wt remove` for a `feat` worktree, `claude rm <id>` for a background run.
6. **Retro**, on the first of the month: `/plan-retro`.

Two `ready` plans with no `blocked_by` between them can run at once, each in its own pane and worktree.

---

## Example

`acme/issues#412`: "Search dropdown shows stale results". Code in `~/code/web`.

```
$ cd ~/code/web
$ plan search-stale-results acme/issues#412 search dropdown shows stale results
$ claude --effort high
> /plan-write search-stale-results
```

Read the plan and set `status: ready`. In the `web` tab, **Split Pane**, then:

```
$ pgo search-stale-results
```

When the agent opens PR #841 it sets `status: active`, `prs: [841]` and adds a log line. After the merge `plans web` shows `#841:MERGED  <- all merged`. Set `done`, remove the worktree and branch, **Close Pane**.

### Handing over at ~150k tokens

Every turn re-reads the whole context, so hand over instead of pushing on:

```
> Add a Log line with what is done, what is left and anything the next session must know. Then stop.
```

**Close Pane**, **Split Pane**, and run `pgo rate-limit` in the `api` tab. It sees the worktree exists, labels the pane, `cd`s into it and continues from the last Log line.

If the old session never wrote its Log, the new one can read `git log main..` and `gh pr view`. Do the same after any long break: the prompt cache has expired, so typing into the old pane rewrites the whole context at twice the input price.

---

## Pieces

- **`~/plans`:** `mkdir -p ~/plans && git -C ~/plans init`. Commit with `git -C ~/plans add -A && git -C ~/plans commit -m wip`.
- **Agent instructions** (`claude/.claude/CLAUDE.md`, `# Plans`): where plans live, to create them with `plan`, to set `active` and add the PR on opening one, to add a dated Log line before the last reply, never to set `ready`, `done` or `dropped`. A project's own `AGENTS.md` or `CLAUDE.md` that names a plan path wins.
- **`pgo`** (`shell/.zshrc`): `pgo <slug>` from the project's repo, in a pane. Takes the project from git's common dir like `plan`, labels the Rex pane, then starts or continues the agent.
- **`plans` and `plan`** (`shell/.zshrc`, about 40 lines, need `yq` v4 and `gh`). `plan` takes the project from git's common dir, `repo` from a GitHub `origin` (empty for other remotes), accepts only `a-z 0-9 -` in the slug, refuses to overwrite with a title and opens the file without one. Both read `PLANS_DIR` instead of `~/plans` when set, for testing.
- **Skills** (`claude/.claude/skills/`, all `disable-model-invocation: true`, so they cost no context): `plan-write` brainstorms and writes the plan, `plan-run` checks status, blockers and repo then starts the agent, `plan-retro` turns last month's mistakes into rules and prunes stale memory. Each `SKILL.md` has the steps.

---

## Keeping sessions cheap

About three quarters of one month's spend was the model re-reading context it already had, so context size times turns is what costs.

| Rule | Share of spend |
|------|----------------|
| One plan per session, one session per pane; hand over at ~150k | ~22% |
| Never resume a big session after a break | ~10% |
| One review pass per change | most of the big sessions |
| Exploration in an `Explore` subagent | ~12% |
| Browser checks in a subagent, text over screenshots | ~6% |
| `/effort high` for `/plan-write`, medium for running | ~7% |
| Sonnet for docs, config and small todos (`claude --model sonnet ...`) | up to half of what moves |
| No advisor while the main model is Opus | ~7% |
| `git diff --stat` first, then only the paths needed | compounding |

Settings (`~/.claude/settings.json`): `modelSettings.claude-opus-5-5.effortLevel: "medium"`, `autoCompactWindow: 300000` as the backstop, no `advisorModel`, `deniedMcpServers` for connectors you never use (every connected tool name is loaded into every session), and only the skill packs you use. The same rules, written for agents, are in `# Token budget` in `claude/.claude/CLAUDE.md`.

---

## Why it is built this way

- **Status is stored once.** PR state comes from GitHub on every run, so it cannot go stale.
- **No coordinator.** Every session starts fresh from the file, so handing off needs nothing.
- **Tools that already exist.** Worktrees, background agents and PR watching are built in. The only new code is `plans`, `plan` and three short skills.
- **A pane per plan, not a dashboard.** Labelled panes already show every running agent, and Claude can read any of them.
- **Memory is for facts, plans are for work.** Task status in memory costs tokens in every session and rots quietly.

---

## Gotchas

- `~/plans` is outside the repo. Interactive sessions ask before reading it once; background ones need `--add-dir ~/plans`. Cloud agents cannot see it.
- `plans` calls `gh` once per PR, so many active plans take a few seconds.
- `claude --bg` only starts in a trusted folder; run `claude` in a new repo once first.
- `feat` renames the tmux window, not the Rex pane. Use `rex block rename`.
- An unlabelled pane is called `shell`, and two panes with the same label are ambiguous. Label every agent pane and close the old one before starting a fresh one.
- Claude sees another pane's screen and scrollback, not its transcript. For the full story read the plan's Log.
