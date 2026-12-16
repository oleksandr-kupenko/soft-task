---
description: "Orchestrate a task across external agent CLIs with crew"
agent: build
---

<!-- crew-command -->

# /crew

Load and follow the **crew** skill end to end:

1. Read `~/.config/opencode/skills/crew/SKILL.md` (fallback `~/.claude/skills/crew/SKILL.md`).
2. You are the orchestrator and reviewer; executors write code through `crew run` — never write project code yourself.
3. Before planning, run step 0: `crew --dir "$PWD" status --all`, `git status --short`, and check foreign `codex`/`agy`/`opencode` processes in this project; overlapping zones → narrow or wait.
4. `crew init` prints a run id → pass `--run <id>` to every crew command, `--zone` on every `crew run`, and `crew --run <id> close` at the end.
5. This harness has no background notifications: launch each ticket detached (`nohup … --run <id> run …`) and block on `crew --dir "$PWD" --run <id> wait` (see the skill's «Harnesses» section).
6. Never `pkill -f` a pattern from the orchestrator shell — use `crew --run <id> stop <slug>` or `kill <pid>` of a concrete pid.
7. Arguments: `$ARGUMENTS`

Do not summarise the skill instead of running it.
