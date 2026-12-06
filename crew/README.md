# crew

Light-weight orchestrator skill ([`SKILL.md`](SKILL.md)) and CLI (`bin/crew`) that splits a coding task into tickets, runs them on external agent CLIs (`softoria` via `opencode`, Gemini via `agy`, `codex`), shows progress on a live dashboard, and scores every run in a ledger.

## Roles

- **Orchestrator & reviewer** — your session agent (Claude Code, Cursor, Codex, or OpenCode). Plans non-overlapping tickets, picks profiles, writes self-contained prompts, reviews every `git diff`, and scores results. Never writes project code beyond trivial review fixes.
- **Executors** — fresh external CLI processes launched via `crew run`, one ticket per process.
- **Cross-reviewer** (optional) — a profile from a different model family than the executor, run on size `L`, risky zones, or low-data/low-score profiles.

## Install

```bash
./install.sh [--harness claude,agents,codex,opencode,cursor] [--bin] [--force] [--dry-run] [--uninstall]
crew doctor [--probe]
```

`install.sh` symlinks the skill into each installed harness's skills directory and writes `/crew` command files for OpenCode and Cursor; `--bin` adds `~/.local/bin/crew`. `crew doctor` checks available binaries, logins, and profiles (`--probe` also tests network/VPN via `probe.sh`).

## Usage

```text
/crew <task>                # orchestrator chooses profiles from the ledger
/crew codex+agy <task>      # restrict to specific engines or profiles
/crew !secret <task>        # secrets/customer data: excludes engines marked untrusted in the config
/crew ab <task>             # run the key ticket on two families, keep the better diff
```

## Concepts

- **Profiles (`engine · model · effort`)** — named in [`config.default.toml`](config.default.toml) (e.g. `soft-high`, `soft-max`, `agy-high`, `codex-high`) and scored separately in the ledger.
- **Engines & adapters** — one folder per engine (`engine.json` + `run.sh` + optional `probe.sh`). Adapters handle CLI flags, session resume, retries, stall detection, and failure classification.
- **Harnesses** — Claude Code and Cursor launch each ticket in its own background shell (`run_in_background: true` / `block_until_ms: 0`) and receive exit notifications; Codex and OpenCode start tickets detached with `nohup` and poll via `crew wait --timeout 9`.
- **Parallel slots & work hours** — machine-wide concurrency limits in `~/.local/state/crew/slots/` (falls back to per-project slots with a warning if `~/.local/state/crew` is not writable). `[schedule]` switches rate-limited engines like Softoria between `parallel_work` (3) and `parallel_off` (5).
- **Repairs & snapshots** — `crew run` snapshots the git tree before a ticket starts so `crew diff <slug>` shows changes since launch (including untracked files). If review finds issues, `crew run ... --repair` keeps the snapshot and resumes the executor session when the engine supports it.
- **Dashboard** — `crew dash` starts a local server at `http://127.0.0.1:47831/` (`--stop` stops it) showing active runs, logs, slots, and ledger stats across projects.
- **Ledger** — `~/.config/crew/ledger.md` (backed by `ledger.jsonl`). Closed tickets are scored 1–10 (`crew ledger add <slug> --score N`), and dated routing notes accumulate under `## Notes`.

## Layout

```text
crew/
  SKILL.md              orchestrator instructions
  install.sh            link skill into harnesses, /crew commands, --bin
  config.default.toml   default dashboard, schedule, engines, profiles
  bin/crew              CLI (init, run, wait, tick, status, diff, dash, ledger)
  dashboard/            live web UI
  engines/              engine adapters (agy, codex, softoria) and README.md
  prompts/              executor.md and review.md templates
```

Per-project state lives in `<project>/.crew/` (auto-added to `.git/info/exclude`). Every `crew init` is its own run in `.crew/runs/<id>/` — `state.json`, per-ticket logs, copied prompts and tree snapshots — so several orchestrators can share a project; pass `--run <id>` (or `$CREW_RUN`) to pick one. A pre-runs `.crew/state.json` is read as the run `legacy`. User overrides and ledger live in `~/.config/crew/`.

## Adding a profile or engine

- **New profile**: add a `[profiles.<name>]` table (`engine`, `model`, `effort`) to `~/.config/crew/config.toml`. Tables merge key-by-key over `config.default.toml`.
- **Accounts (any engine)**: under `[engines.<name>]` set `account` (default), `fallback_accounts` (tried in order on `quota`), and `[engines.<name>.accounts.<acct>]` tables of env vars (`~` and `$VAR` expanded). Override per launch with `crew run ... --account <acct>`.
- **New engine**: create `engines/<name>/` or `~/.config/crew/engines/<name>/` (user adapters win) with `engine.json` and executable `run.sh` (plus optional `probe.sh`) per [`engines/README.md`](engines/README.md), then add a profile referencing it.

## Relation to soft-task

`crew` is the **light mode** of this repository: go straight from a prompt to parallel tickets, diff review, and profile scoring without specs, manifest gates, or `.soft-task/` tracking. [`soft-task`](../README.md) is the **heavy mode** for large tasks that need formal requirements (`G1`–`G4`), specs, and blind acceptance; `soft-task` will reuse `crew`'s engine adapters later.
