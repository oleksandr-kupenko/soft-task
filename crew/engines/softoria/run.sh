#!/usr/bin/env bash
# crew adapter: Softoria through opencode. Contract: ../README.md
set -uo pipefail

model="$CREW_MODEL${CREW_EFFORT:+#$CREW_EFFORT}"
start_ms=$(python3 -c 'import time; print(int(time.time() * 1000))')
prompt=$(cat "$CREW_PROMPT_FILE")

if [ -n "${CREW_SESSION:-}" ]; then
  opencode run --auto --standalone --model "$model" --session "$CREW_SESSION" "$prompt"
else
  opencode run --auto --standalone --model "$model" --title "$CREW_TITLE" "$prompt"
fi
code=$?

# opencode does not print the session id; find the newest session with our title.
if [ -z "${CREW_SESSION:-}" ]; then
  sid=$(opencode session list --format json -n 50 2>/dev/null | python3 -c '
import json, sys
title, since = sys.argv[1], int(sys.argv[2])
try:
    rows = json.load(sys.stdin)
except Exception:
    sys.exit(0)
rows = [r for r in rows if r.get("title") == title and int(r.get("created") or 0) >= since]
rows.sort(key=lambda r: int(r.get("created") or 0), reverse=True)
print(rows[0].get("id", "") if rows else "")
' "$CREW_TITLE" "$start_ms")
  [ -n "$sid" ] && echo "CREW_SESSION=$sid"
fi
exit "$code"
