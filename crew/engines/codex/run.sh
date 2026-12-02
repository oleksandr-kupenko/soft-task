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

prompt_file="$CREW_PROMPT_FILE"
if [ -n "${CREW_SESSION:-}" ]; then
  found=$(python3 -c '
import json, os, shutil, sys
sid = os.environ["CREW_SESSION"]
cur_home = os.path.expanduser(os.environ.get("CODEX_HOME") or "~/.codex")
cur_sess = os.path.join(cur_home, "sessions")

def find_rollout(root):
    if not os.path.isdir(root):
        return []
    return [os.path.join(dp, fn) for dp, _, fs in os.walk(root)
            for fn in fs if fn.startswith("rollout-") and sid in fn]

if find_rollout(cur_sess):
    print("yes")
    sys.exit(0)
prev_raw = os.environ.get("CREW_PREV_ACCOUNT_ENV") or ""
if prev_raw:
    prev_env = json.loads(prev_raw)
    prev_home = os.path.expanduser(prev_env.get("CODEX_HOME") or "~/.codex")
    prev_sess = os.path.join(prev_home, "sessions")
    if os.path.abspath(prev_sess) != os.path.abspath(cur_sess):
        hits = find_rollout(prev_sess)
        if hits:
            for src in hits:
                dst = os.path.join(cur_sess, os.path.relpath(src, prev_sess))
                os.makedirs(os.path.dirname(dst), exist_ok=True)
                shutil.copy2(src, dst)
            print("yes")
            sys.exit(0)
print("no")')
  if [ "$found" != "yes" ]; then
    if [ -n "${CREW_ORIGINAL_PROMPT_FILE:-}" ]; then
      echo "crew/codex: warning: session $CREW_SESSION not found under ${CODEX_HOME:-~/.codex}/sessions; starting fresh" >&2
      prompt_file="$CREW_ORIGINAL_PROMPT_FILE"
    else
      echo "crew/codex: warning: session $CREW_SESSION not found under ${CODEX_HOME:-~/.codex}/sessions; starting fresh without prior context" >&2
      prompt_file="$CREW_PROMPT_FILE"
    fi
    CREW_SESSION=""
  fi
fi

if [ -n "${CREW_SESSION:-}" ]; then
  exec codex exec resume "${args[@]}" "$CREW_SESSION" "$(cat "$prompt_file")"
fi
exec codex exec "${args[@]}" "$(cat "$prompt_file")"
