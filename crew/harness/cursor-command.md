---
description: Orchestrate a task across external agent CLIs with crew
---

<!-- crew-command -->

# /crew

Follow the crew skill at `~/.cursor/skills/crew/SKILL.md`.

- You are the orchestrator and reviewer: split the task into tickets, launch executors, review diffs, score.
- Every `crew run` is its own Shell call with `block_until_ms: 0` (several in one message); never `&`, `nohup`, `disown` or `setsid`.
- Wait with AwaitShell or `crew wait`.
- Pass the text after the command as selectors / flags / task.
