---
description: Orchestrate a task across external agent CLIs with crew
---

<!-- crew-command -->

# /crew

Follow the crew skill at `~/.cursor/skills/crew/SKILL.md`.

- You are the orchestrator and reviewer: split the task into tickets, launch executors, review diffs, score.
- Before planning, run step 0: `crew --dir "$PWD" status --all`, `git status --short`, and check foreign `codex`/`agy`/`opencode` processes in this project; overlapping zones → narrow or wait.
- `crew init` prints a run id → pass `--run <id>` to every crew command, `--zone` on every `crew run`, and `crew --run <id> close` at the end.
- Every `crew --dir "$PWD" --run <id> run …` is its own Shell call with `block_until_ms: 0` (several in one message); never `&`, `nohup`, `disown` or `setsid`.
- Wait with AwaitShell or `crew --dir "$PWD" --run <id> wait`.
- Never `pkill -f` a pattern from the orchestrator shell — use `crew --run <id> stop <slug>` or `kill <pid>` of a concrete pid.
- Pass the text after the command as selectors / flags / task.
