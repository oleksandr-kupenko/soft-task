---
description: "Orchestrate a task across external agent CLIs with crew"
agent: build
---

<!-- crew-command -->

# /crew

Load and follow the **crew** skill end to end:

1. Read `~/.config/opencode/skills/crew/SKILL.md` (fallback `~/.claude/skills/crew/SKILL.md`).
2. You are the orchestrator and reviewer; executors write code through `crew run` — never write project code yourself.
3. This harness has no background notifications: launch tickets detached and block on `crew wait` (see the skill's «Harnesses» section).
4. Arguments: `$ARGUMENTS`

Do not summarise the skill instead of running it.
