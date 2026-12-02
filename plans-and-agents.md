# Plans and Agents: One File per Task, Status from GitHub

Each piece of work gets one markdown file in `~/plans`. Agents read the plan, do the work and write back into it. Whether the work is done comes from GitHub, not from a list you keep up to date. There is no long-running coordinator agent and no index file: any new session can pick up any plan, because everything it needs is in the file.

| Command | What it does |
|---------|--------------|
| `plans` | Open plans across all projects, each with the live state of its PRs |
| `plans <project>` | The same for one project |
| `plans -a` | Also show `done` and `dropped` |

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
  <project>/              the repo's directory name
    <slug>.md             one file per task, never moved or renamed
```

The status lives in the front matter, not in folders, so a file keeps its path for life. Links and agent prompts that point to it never break, and git history stays on one path.

`~/plans` holds work notes, so it is a separate repo with a private remote (or none). This dotfiles repo is public and only holds this document and the shell function.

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

1. **Capture.** An idea, a bug or an alert: ask an agent to write a draft to `~/plans/<project>/<slug>.md` with what it can see now (links, error text, related PRs). Thirty seconds, so nothing gets lost.
2. **Write.** Later, in a session on a stronger model: turn the draft into a plan (brainstorming, then writing-plans). It is ready when Decisions and Verify leave nothing to ask. Read it and set `ready`.
3. **Run.**
   - Interactive: `feat <branch>`, then start the agent with `implement ~/plans/<project>/<slug>.md`.
   - Background: `claude --bg -w <slug> --add-dir ~/plans "implement ~/plans/<project>/<slug>.md"`. `claude agents` lists running agents; `claude logs <id>` and `claude attach <id>` follow one.
4. **Follow.** Run `/steward` in the session that opened the PR to watch CI and review comments until merge.
5. **Close.** `plans` flags the plan once everything has merged. Set `done`, then `wt remove` in the feature window (see `agents-and-worktrees.md`).
6. **Retro**, on the first of the month (below).

---

## Pieces

### 1. The plans repo

```sh
mkdir -p ~/plans && git -C ~/plans init
```

Commit whenever it suits you; `git -C ~/plans commit -am wip` is enough. History is the point, not the messages.

### 2. Agent instructions (`claude/.claude/CLAUDE.md`)

```markdown
# Plans

Unless the project names another place, plans live in `~/plans/<project>/<slug>.md`,
where `<project>` is the repo's directory name. Front matter: `status`
(draft|ready|active|done|dropped), `repo` (owner/name), `prs`, `blocked_by`.

- Opening a PR for a plan: add its number to `prs` and set `status: active`.
- Ending a session on a plan: add one dated line to its `## Log`.
- Never set `done` or `dropped`; that is mine.
- Keep task status in the plan, not in memory. A memory about ongoing work is one line pointing to the plan.
```

A project whose own `AGENTS.md` or `CLAUDE.md` names a plan path wins over this.

### 3. `plans` function (`shell/.zshrc`)

Needs `yq` (v4) and `gh`.

```zsh
# plans [project] [-a]: open plans with their PR states, done/dropped only with -a
plans() {
  local root=${PLANS_DIR:-$HOME/plans} all= proj=* f st repo pr s line n m
  local -a prs
  for a in "$@"; do [[ $a == -a ]] && all=1 || proj=$a; done
  for f in $root/$~proj/*.md(N); do
    st=draft repo= prs=()
    # without front matter yq parses the markdown body as YAML and fails
    if [[ $(head -1 $f) == --- ]]; then
      st=$(yq --front-matter=extract '.status // "draft"' $f)
      repo=$(yq --front-matter=extract '.repo // ""' $f)
      prs=($(yq --front-matter=extract '.prs // [] | .[]' $f))
    fi
    [[ -z $all && $st == (done|dropped) ]] && continue
    line= n=0 m=0
    for pr in $prs; do
      s=$(gh pr view $pr -R $repo --json state -q .state 2>/dev/null || print '?')
      line+=" #$pr:$s"; ((++n)); [[ $s == MERGED ]] && ((++m))
    done
    (( n && m == n )) && [[ $st == active ]] && line+="  <- all merged"
    printf '%-8s %s%s\n' $st ${f#$root/} $line
  done | sort
}
```

`?` as a PR state means `gh` could not see it: a wrong `repo`, a missing number, or no access.

### 4. Retro

Once a month, in any directory:

```
Read the plans in ~/plans that went done or dropped in the last month, their logs, and my
feedback memories. Find the misunderstandings that happened more than once and propose
concrete edits to CLAUDE.md, skills or memory, including what to delete. Also list memories
that are stale or only track task status. Change nothing until I have read it.
```

This is how mistakes turn into rules and stale memory gets pruned. Nothing else does that.

---

## Why it is built this way

- **Status is stored once.** PR state comes from GitHub on every run, so it cannot go stale. Moving files between folders, or keeping an index, means bookkeeping that goes wrong the first busy week.
- **No coordinator.** A long-running agent that watches everything collects context until it loops or forgets. Here every session starts fresh from the file, so handing off needs nothing.
- **Tools that already exist.** Worktrees, background agents and PR watching are built into the agent and `wt`. The only new code is the 20-line `plans` function.
- **Memory is for facts, plans are for work.** Memory is loaded into every session, so task status there costs tokens everywhere and rots quietly.

---

## Gotchas

- `~/plans` is outside the repo you work in. Interactive sessions ask before reading it the first time; background ones need `--add-dir ~/plans`.
- Cloud agents and scheduled cloud tasks cannot see `~/plans`. Give it a private remote if you want them to read plans.
- `plans` calls `gh` once per PR. With many active plans it takes a few seconds.
- Keep one plan per logical change. If its PR list grows past three or four, split the plan.
