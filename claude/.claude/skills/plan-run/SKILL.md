---
name: plan-run
description: Start a background agent that implements a ready plan from ~/plans.
disable-model-invocation: true
argument-hint: <slug or path>
---

# Plan run

Start a background agent on the plan `$ARGUMENTS`.

1. **Find the file.** A path is used as is. A slug is `~/plans/<project>/<slug>.md`, with `<project>` from the Plans section of CLAUDE.md.
2. **Check it can run.** Stop and tell me why at the first check that fails:
   - `status` is `ready`.
   - Every slug in `blocked_by` has `status: done` in `~/plans/<project>/<slug>.md`.
   - The current repo is the plan's: `git remote get-url origin` names the plan's `repo`.
3. **Start it** from the current directory:

   ```sh
   claude --bg -w <slug> --add-dir ~/plans "implement ~/plans/<project>/<slug>.md"
   ```

4. **Report** the session id it prints, and that `claude attach <id>` opens it, where I run `/steward` once its PR is open.

Done when the command has printed a session id. If it says the workspace is not trusted, tell me to run `claude` in the repo once and accept the prompt.
