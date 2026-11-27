#!/usr/bin/env bash
# crew adapter: OpenAI Codex CLI (`codex exec`). Contract: ../README.md
set -uo pipefail

read -r sandbox network < <(python3 -c '
import json, os
c = json.loads(os.environ.get("CREW_ENGINE_CONF") or "{}")
print(c.get("sandbox", "workspace-write"), "true" if c.get("network", True) else "false")')

args=(-m "$CREW_MODEL" -c "sandbox_mode=\"$sandbox\"" --skip-git-repo-check)
[ -n "${CREW_EFFORT:-}" ] && args+=(-c "model_reasoning_effort=\"$CREW_EFFORT\"")
[ "$network" = true ] && args+=(-c "sandbox_workspace_write.network_access=true")

if [ -n "${CREW_SESSION:-}" ]; then
  exec codex exec resume "${args[@]}" "$CREW_SESSION" "$(cat "$CREW_PROMPT_FILE")"
fi
exec codex exec "${args[@]}" "$(cat "$CREW_PROMPT_FILE")"
