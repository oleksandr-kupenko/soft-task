# crew engine adapters

One folder per engine. `crew` finds it by the `engine` field of a profile.

```
engines/<name>/
  engine.json   detection, failure patterns, retries, notes
  run.sh        launches one attempt (executable)
  probe.sh      optional: tells a dead network from a broken service
```

## run.sh contract

`crew run` starts `run.sh` in the project root, with stdout+stderr going to the ticket log.
It gets these variables:

| Variable | Meaning |
|---|---|
| `CREW_PROMPT_FILE` | the prompt (or, on a resume, the follow-up message) |
| `CREW_MODEL`, `CREW_EFFORT` | from the profile; the adapter decides how to combine them |
| `CREW_SESSION` | non-empty → continue this session instead of starting a new one |
| `CREW_TITLE` | a title to give the session, unique per ticket |
| `CREW_WORKDIR` | project root (also the cwd) |
| `CREW_ENGINE_CONF` | JSON of `[engines.<name>]` from the config |
| `CREW_PREV_ACCOUNT_ENV` | when switching accounts mid-session, JSON of the previous account's expanded env vars |
| `CREW_ORIGINAL_PROMPT_FILE` | when switching accounts mid-session, the ticket's original prompt (`CREW_PROMPT_FILE` is the resume message) |
| `CREW_SLUG`, `CREW_BIN` | the ticket slug and the absolute path of `crew` (for `crew tick`) |

Exit code 0 = the agent finished its turn. Print `CREW_SESSION=<id>` if the CLI does not
print a session id that `sessionPattern` can catch. `crew` kills the whole process group
on stop, so `exec` the CLI when nothing has to run after it.

## engine.json

| Key | Meaning |
|---|---|
| `family` | model family; cross-review must use a different family than the executor |
| `detect` | `bin` on PATH, optional `cmd` whose output must match `expect` |
| `resume` | the adapter can continue `CREW_SESSION` (repairs and retries use it) |
| `sessionPattern` | regex with one group that finds the session id in the output |
| `retries`, `backoff` | extra attempts (seconds between them) for failures with `"retry": true` |
| `stallMinutes` | no new output for this long → ticket shows `stalled` (not killed); `stall_minutes` under `[engines.<name>]` in the config overrides it |
| `failures[]` | `kind`, `pattern` (regex over the attempt's output), `hint` for the orchestrator; `retry`; `probe` (run probe.sh first); `evenOnSuccess` (match even on exit 0) |
| `probeFailures` | probe result → failure that replaces the retry (e.g. `vpn`) |
| `notes` | shown by `crew doctor` |

## Accounts (config)

Any engine can define named accounts under `[engines.<name>]`:
- `account` — default account name (defaults to the first key under `accounts`).
- `fallback_accounts` — list of account names tried in order on `quota`.
- `[engines.<name>.accounts.<acct>]` — env vars added to `run.sh` and `detect.cmd` (`~` and `$VAR` expanded).

A new engine = a new folder plus a profile in `~/.config/crew/config.toml`.
