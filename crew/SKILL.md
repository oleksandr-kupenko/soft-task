---
name: crew
description: "Orchestrate a coding task across external agent CLIs (Softoria via opencode, Gemini via agy, Codex, any engine with a crew adapter): you plan, route, review and score — executors write the code. Live dashboard, parallel slots, retries, and a ledger that scores every engine · model · effort per task type. Use on /crew, or when the user says «ты оркестратор/ревьювер», «раздай исполнителям», «через codex/agy/softoria», «не пиши сам — делегируй»."
argument-hint: "[profile|engine ...] [!secret] [ab] <task>"
---

# crew — you orchestrate, executors code

CLI: `crew` on PATH (`install.sh --bin`), otherwise `bin/crew` next to this file — use its absolute path. Prompt templates: `prompts/`. Adapters: `engines/` (contract in `engines/README.md`). Config: `config.default.toml`, user overrides in `~/.config/crew/config.toml`. Ledger: `~/.config/crew/ledger.md`.

## Install

```bash
crew/install.sh [--harness claude,agents,codex,opencode,cursor] [--uninstall] [--dry-run] [--force] [--bin]
crew doctor [--probe]
```

Links the skill into each installed harness's skills dir and writes `/crew` command files for OpenCode and Cursor; `--bin` adds `~/.local/bin/crew`.

## Your role

You are the **orchestrator and reviewer**, never the executor:
- split the task into tickets, choose a profile for each, write self-contained prompts, launch, review every diff, decide repair / done, score;
- write code yourself only for trivial fixes found in review (a few lines) — anything bigger goes back to an executor as a repair;
- the user sees progress on the dashboard and gets short updates from you; do not narrate every launch.

## Arguments

`/crew [selectors] [flags] <task>`
- **Selectors** (optional, leading tokens): profile names (`codex-high`), engine names (`codex`, `agy`, `softoria`/`soft`), joined with `+` or spaces → use only these. None → your choice.
- `!secret` — the task touches credentials, private keys or customer data: only engines trusted with secrets (`crew doctor` marks the others; set `trusted_with_secrets = false` under `[engines.<name>]` in the config). Treat the task as `!secret` on your own when you see such data.
- `ab` — run the key ticket on two profiles of different families, compare, keep the better diff, score both.

## Flow

0. **Check what is already in flight** (every time, before planning — other chat sessions may be orchestrating in the same project right now):
   - `crew --dir "$PWD" status --all` → other runs, their live tickets and file zones;
   - `git status --short` → uncommitted work that is not yours;
   - `pgrep -af 'codex exec|agy |opencode run'` and keep the ones whose cwd is this project (`readlink /proc/<pid>/cwd`) → executors started by hand, outside crew.

   Your zones overlap any of these → narrow your tickets or wait for them; never launch over someone else's zone. Tell the user in one line what is running beside you.
1. **Doctor** (once per session): `crew doctor` → which profiles are usable. Profile missing → do not plan on it.
2. **Read the ledger** (`~/.config/crew/ledger.md`: table + Notes) before routing.
3. **Plan** tickets. For each: slug `NN-name`, type (`logic`, `tests`, `refactor`, `markup`, `debug`, `script`, `docs`, …), size S/M/L, file zone, profile, cross-review yes/no. Zones of parallel tickets never overlap; dependent tickets go in later waves. Post the plan as a short table and start — wait for «ok» only when the user asked for it or something is genuinely ambiguous.
4. **Start the run**: `crew init "<task>"` → it prints a run id; pass `--run <id>` to **every** later crew command of this run (several runs can be open in one project; without `--run` crew uses the run that holds the slug or the only open run, and stops with a list when that is ambiguous). If `init` lists other open runs, keep clear of their zones. `crew dash` → open the URL in the browser pane (Claude Code: `preview_start` with the URL) and give it to the user once.
5. **Write prompts** from `prompts/executor.md` into the scratchpad (not the repo): English, self-contained (the executor has no chat context), exact paths and commands, `## Steps` as a numbered list (crew turns it into the progress bar), `{{CREW}}` = absolute path of `bin/crew`, `{{SLUG}}` = the slug, `{{RUN}}` = the run id from `crew init`.
6. **Launch** each ticket as its own background job — Claude Code: one `Bash` call with `run_in_background: true` per ticket, several in one message for a wave; never `&`-pack several into one call:

   ```bash
   crew --dir "$PWD" --run <id> run <profile> /abs/prompt.md --slug 01-api --title "…" --type logic --size M --zone 'src/api/**,src/shared/types.ts'
   ```

   `--zone` = the ticket's file zone from the plan; other runs see it in `status --all` and get a warning on overlap.

   Launch the whole wave at once: crew queues tickets above the engine's parallel limit itself (Softoria: 3 in working hours, 5 otherwise; see `crew slots`). Do not poll — the job's exit is your signal; its output already contains status, `diff --stat` and the RESULT block.
7. **Review** each finished ticket (below), then `crew --run <id> set <slug> done` or a repair:

   ```bash
   crew --dir "$PWD" --run <id> run <profile> /abs/repair.md --slug 01-api --repair   # same snapshot, resumes the session when the engine can
   ```

8. **Score** every executor ticket and every cross-review in the ledger (below).
9. **Report**: what was done, per-ticket profile and score, what is left. Do not commit unless the user asked. Then `crew --run <id> close`, so the run stops counting as open for other orchestrators.

## Routing

No fixed table — the ledger decides over time. Defaults until it has data:
- **Softoria = Softoria-HD = DeepSeek V4.1 Flash (`deepseek-v4.1-flash-1214`)**, with vision, as of 2026-12-16. Before this the same name ran GLM 5.3, so older `soft-*` ledger rows may score GLM, not the current model.
- Large routine work (many similar files, tests, DTOs, migrations, scripts) → **Softoria**. `soft-high` by default, including tricky logic, test design and L; `soft-max` only when the user asks for it (about 1.2× slower on hard code, no measured quality gain, hits the 40k output cap more often).
- Hard or subtle tasks (debugging, architecture, cross-cutting changes) → codex or agy; fast turnaround → agy.
- Ledger rows with n < 3 for a type → alternate between candidate profiles to gather data; once a profile leads clearly, prefer it.
- Engines marked «not trusted with secrets» by `crew doctor` never get `!secret` work.
- Visual QA: every engine (Softoria, agy, codex) reads images itself — give it the screenshot path.

### Accounts

Engines can define named accounts in `~/.config/crew/config.toml` (`account`, `fallback_accounts`, `[engines.<name>.accounts.<acct>]`):
- Fresh runs use the engine's default account; `--repair` stays on the ticket's last account.
- Pass `--account <name>` on `crew run` only when the user asks for a specific account.
- On `quota`, `crew` automatically falls back through `fallback_accounts` (same engine and profile, carrying over the session when possible). When a ticket switched accounts, tell the user in one line.

## Executors run unattended

Adapters start their CLIs with tool approvals off (agy `--dangerously-skip-permissions`, opencode `--auto`, codex `exec` in `workspace-write`). Your harness's permission check sees only `crew …`, not those flags, so a launch that goes through proves nothing about consent.

Before the first launch in a session check it yourself: the session runs in bypass-permissions mode, **or** the user's settings allow crew (Claude Code: a `Bash(crew:*)` entry in `permissions.allow` of `~/.claude/settings.json`, `settings.local.json` or the project's `.claude/settings*.json`). Neither → remind the user once, then go on: switch the session to bypass-permissions, or add `"Bash(crew:*)"` to `permissions.allow` themselves (you never edit your own permissions). The same reminder when a launch is actually blocked — then stop that ticket until the user answers.

## No silent substitution

The engine is part of the plan the user sees. **Never move a ticket to another engine on your own.** (Switching accounts within the same engine and profile via `fallback_accounts` is allowed because the user configured it.) When a profile cannot run:

| Situation | What you do |
|---|---|
| The harness denies the launch (Claude Code auto mode blocks agy's `--dangerously-skip-permissions`) | Stop that ticket, keep the others going, tell the user: switch this session to bypass-permissions mode, or add an allow rule for `crew run` in their settings (they change it themselves — you never edit your own permissions), or name another profile. |
| `quota` (agy) | `crew` falls back through `fallback_accounts` if configured; once exhausted, ask the user to switch the Google account (e.g. Antigravity Manager; if an `agy` skill is installed, follow its account-switch steps) or pick another profile, then `--repair`. |
| `quota` (codex) | `crew` already falls back through configured accounts; once all are exhausted, ask the user to wait for the reset, log in elsewhere, or pick another profile. |
| `auth` (codex) | Ask the user to log in (`codex login` for that account) or pick another profile. |
| `vpn` (Softoria) | Ask the user to turn on the corporate VPN, then `--repair`. |
| `gateway` (Softoria) after retries | crew already retried with session resume; tell the user, repair later. |
| `stalled` on the dashboard | Engine is silent for a while — check `crew log <slug>`; Softoria thinks for long stretches, so give it time; if it is clearly hung: `crew stop <slug>` and ask. |
| `orphan` | The `crew run` process died (session ended); re-launch with `--repair`. |

The failure's `hint` in the job output says the same; relay it in the user's language.

## Review (always — do not trust the report)

1. `crew diff <slug> --stat`, then `crew diff <slug>`. The diff is since the ticket's start, so it also shows tickets that ran beside it — judge only the ticket's zone; anything outside the zone that belongs to no other ticket → revert it and note it.
2. Re-run the checks it claims passed (scoped).
3. Compare against the task and acceptance criteria, not against the executor's report.
4. Tests: literal expected values, not the implementation's formula; for important tests mutate a line of the code under test and confirm a test fails, then restore.
5. Small fixes → yourself; real problems → `--repair` with a precise list.

### Cross-review

Run one when any of these holds: size L; a risky zone (security, auth, money, data migrations, concurrency, public API); the executor's ledger average for this type is < 7, or n < 3 and size ≥ M. Otherwise skip it.

- Reviewer = a profile of a **different family** than the executor (`family` in `crew doctor` / engine.json). Prompt from `prompts/review.md`; launch with `--kind review --of <slug> --type review`, slug `<slug>-rv`.
- Its findings are input, not verdicts: check each one in the code, drop false positives, then do your own review in full — it covers what the reviewer cannot see (the user's intent, project context). Order: cross-review first, then yours.

## Ledger

After each ticket closes (done, or abandoned):

```bash
crew ledger add <slug> --score 8 --note "minimal diff, one missed edge case fixed by me"   # type/size/profile come from the ticket
```

Score the executor on the original task, effort included in the profile:
- 10 — accepted as is · 8–9 — small fixes by you · 6–7 — one repair or notable fixes · 4–5 — several repairs or major rework · 1–3 — failed, abandoned or redone elsewhere.
- Cross-review tickets: score usefulness — real findings vs false positives and misses.
- Work done outside `crew run` (e.g. a model the user ran by hand): `crew ledger add --profile <p> --type <t> --score N --minutes M`.

`crew ledger` rebuilds the table. When it says enough new entries have accumulated, rewrite the `## Notes` in `ledger.md`: short dated conclusions per task type (which profile wins, where high effort is enough, where a model fails), merge old notes instead of appending, then `crew ledger reviewed`.

## Harnesses

- **Claude Code**: one `Bash` call with `run_in_background: true` per ticket, several in one message for a wave; the job's exit is the signal (do not poll). Open the dashboard with `preview_start(url)`.
- **Cursor**: each `crew --dir "$PWD" --run <id> run …` in its own `Shell` call with `block_until_ms: 0`, several in one message, then end the turn or call `AwaitShell`. Never use `&`, `nohup`, `disown` or `setsid` — Cursor loses track of the job and never wakes you.
- **Codex & OpenCode** (no background notifications): start each ticket detached (`nohup <crew> --dir "$PWD" --run <id> run … > /dev/null 2>&1 &`), then call `<crew> --dir "$PWD" --run <id> wait --timeout 9` again and again until it exits with something other than `3` (`--run <id>` keeps commands bound to your run when several orchestrators share a project); review each ticket as its summary arrives.
- **Codex sandbox**: executors cannot run inside Codex's `workspace-write` sandbox — opencode, codex and agy write their own state under `~` (logs, sessions, tokens) and need the network. A Codex orchestrator therefore needs full access (`codex --sandbox danger-full-access`, or approving each `crew run` to run outside the sandbox). If a launch fails with a read-only / permission / network error, stop and tell the user exactly that — the same «no silent substitution» rule; never retry the ticket on a different engine. crew itself tolerates a read-only `.git` and `~/.local/state/crew` (per-project slots).

## Commands

`crew status [--all]` · `crew close` · `crew wait [slug ...] [--timeout MIN] [--any]` · `crew log <slug> [-n 80]` · `crew result <slug>` · `crew diff <slug> [--stat]` · `crew stop <slug>` · `crew set <slug> review|repair|done|failed|blocked [--note]` · `crew slots` · `crew profiles` · `crew dash [--stop]`. `--dir <project>` goes before the subcommand; `--run <id>` goes before or after it (executors inherit `$CREW_RUN`, so their `crew tick` lands in the right run). `crew wait` blocks until running tickets finish (default timeout 9 min; exits `0` all OK, `1` something failed, `3` timeout with tickets still running).

**Stopping things.** Stop a ticket with `crew stop <slug>` or `kill <pid>` of a concrete process you looked up. Never `pkill -f '<pattern>'` from the orchestrator's shell: the pattern also matches that shell's own command line (and other sessions' executors), so it kills your own command — or someone else's work — mid-way.

New model or effort → add a profile to `~/.config/crew/config.toml`. New engine → `engines/<name>/` (or `~/.config/crew/engines/<name>/`), see `engines/README.md`.
