---
name: plan-write
description: Turn a draft in ~/plans into a plan an agent can run without questions.
disable-model-invocation: true
argument-hint: <slug or path>
---

# Plan write

Turn the draft plan `$ARGUMENTS` into a plan another agent can run start to finish without asking a design question.

1. **Find the file.** A path is used as is. A slug is `~/plans/<project>/<slug>.md`, with `<project>` from the Plans section of CLAUDE.md. Its `status` must be `draft`; for any other status, stop and tell me which one it has. Read it and everything it links: issues (`gh issue view`), PRs, threads, and the plans in `blocked_by`.
2. **Investigate.** Read the code the change touches until you can name every file, caller and test it reaches.
3. **Settle the design** with `superpowers:brainstorming`. Every open question gets an answer, from me or from the code.
4. **Write the plan** with `superpowers:writing-plans`. This file is the only output: put the spec and the plan here, keep the front matter, and skip those skills' docs/ files, their commits and their execution handoff. Fill these sections:
   - `## Why`: the problem, with links.
   - `## Decisions`: every choice, each with its reason.
   - `## PRs`: one logical change each, in merge order, marking which can run in parallel. More than four PRs: propose splitting the plan.
   - `## Verify`: commands that prove it works. For a bug, the command that shows it first.
   - the tasks `writing-plans` produces.
5. **Stop** once the file is written, and tell me it is ready for my read.

Done when an agent holding only this file and the repo could open every PR in `## PRs` without asking anything.
