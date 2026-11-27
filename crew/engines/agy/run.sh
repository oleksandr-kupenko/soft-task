#!/usr/bin/env bash
# crew adapter: Gemini through Google Antigravity CLI (agy). Contract: ../README.md
# Headless agy stalls on tool approvals without --dangerously-skip-permissions.
set -uo pipefail

model="$CREW_MODEL${CREW_EFFORT:+-$CREW_EFFORT}"
exec agy --dangerously-skip-permissions --model "$model" -p "$(cat "$CREW_PROMPT_FILE")"
