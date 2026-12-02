---
name: plan-retro
description: Monthly retro over finished plans, proposing rule, skill and memory edits.
disable-model-invocation: true
---

# Plan retro

1. **Collect.**
   - Plans finished in the last month: `find ~/plans -name '*.md' -not -path '*/.git/*' -mtime -31 -exec grep -lE '^status: (done|dropped)$' {} +`. Keep those whose front matter (not body) has that status.
   - Feedback memories: `grep -l 'type: feedback' ~/.claude/projects/*/memory/*.md`.

   Read every one in full, each plan's `## Log` above all.
2. **Find the patterns**: misunderstandings that show up in more than one plan or memory. A question asked twice, a decision reversed, a PR redone, a step an agent skipped. A single occurrence is noise.
3. **Propose** concrete edits, each citing the plans or memories that show it:
   - a line to add to, change in or delete from CLAUDE.md
   - a change to a skill
   - a memory to add, change or delete, including memories that are stale or only track task status
4. **Stop** at the proposal. Apply only the edits I pick.
