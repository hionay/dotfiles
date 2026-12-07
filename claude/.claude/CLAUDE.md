@RTK.md

# Commits

Always use Conventional Commits 1.0.0 (https://www.conventionalcommits.org/en/v1.0.0/):

```
<type>[optional scope]: <description>

[optional body]

[optional footer(s)]
```

- Types: `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `revert`.
- Description: imperative, lowercase, no trailing period, under ~72 chars.
- Breaking changes: `!` after type/scope (`feat(api)!: ...`) and/or a `BREAKING CHANGE: <details>` footer.
- Body explains why, separated by a blank line. Footers use `Token: value` (e.g. `Refs: #123`).
- Applies to PR titles and squash-merge messages too.

# Plans

Unless the project names another place, plans live in `~/plans/<project>/<slug>.md`,
where `<project>` is the main checkout's directory name, the same in every worktree:
`basename "$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"`.
Front matter: `status` (draft|ready|active|done|dropped), `repo` (owner/name), `prs`, `blocked_by`.

- New plan: run `plan <slug> <title>` in the repo (slug: a-z, 0-9, `-`). It writes a draft with the front matter. If `plan` is missing, write the same front matter with `status: draft`.
- Opening a PR for a plan: add its number to `prs` and set `status: active`.
- Before your last reply on a plan's work, add one line to its `## Log`: `- YYYY-MM-DD <what changed>`.
- Never set `ready`, `done` or `dropped`; those are mine.
- Keep task status in the plan, not in memory. A memory about ongoing work is one line pointing to the plan.
- Before splitting work into PRs, check recent merged PRs (`gh pr list --state merged --limit 10`) and `git log` so the plan doesn't redo work that already landed.
- Scale the plan to the change. Under ~100 changed lines: `## Why`, `## Decisions` and a short checklist, with no task-by-task implementation section and no restating of decisions in the steps.

# Subagents

When `superpowers:requesting-code-review` (or any review skill) says to dispatch a `general-purpose` reviewer, dispatch `subagent_type: "code-reviewer"` instead (it runs on Sonnet). Never pass `model: "opus"` for review subagents.

# Token budget

- One code review per change: a single `code-reviewer` pass at the end. Even if I name several review skills, run one pass and ask before running more.
- Send reading-heavy exploration (sweeping files, reading many logs) to an `Explore` subagent; keep only its conclusion in the main thread.
- Send multi-step browser checks to a subagent. Prefer `get_page_text` or `javascript_tool` over screenshots.
- Diffs: `git diff --stat` first, then only the paths you need. Don't `rtk proxy` a whole diff.
- When a task is done, or context passes ~150k tokens, record the state in the plan's Log and tell me to start a fresh session instead of continuing here.
- When a plan's code is merged and what's left is waiting on people (admin setup, smoke tests), write the remaining steps into the plan and tell me to continue in a fresh session that reads the plan. If I keep going here anyway, answer in as few turns as possible.
- For GitHub pages (issues, PRs, runs), a link is enough; read it with `gh` instead of asking for a screenshot.

# graphify
- **graphify** (`~/.claude/skills/graphify/SKILL.md`) - any input to knowledge graph. Trigger: `/graphify`
When the user types `/graphify`, use the installed graphify skill or instructions before doing anything else.
