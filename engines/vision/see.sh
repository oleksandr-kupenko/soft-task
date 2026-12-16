#!/usr/bin/env bash
# Ask Softoria-HD about one image. Text-only stdout for the orchestrator.
#
# usage: see.sh <image-path> "<question>" [workdir]
#
# Requires: opencode with the softoria provider (Softoria-HD with "image" input),
#           Softoria API reachable (corporate VPN).
#
# The image is attached with -f/--file: this agent has no tools, so it cannot open a path.
set -euo pipefail

image=${1:?image path required}
question=${2:?question required}
workdir=${3:-$PWD}

if [ ! -f "$image" ]; then
  echo "error: image not found: $image" >&2
  exit 2
fi

# Resolve to absolute path (opencode -f needs a real file)
case "$image" in
  /*) abs="$image" ;;
  *) abs="$(cd "$(dirname "$image")" && pwd)/$(basename "$image")" ;;
esac

cd "$workdir" || exit 2

# The agent is defined inline, so nothing is needed in the global opencode.json: every
# tool is off, the model can only answer from the image. Do not add "steps": 1 — the
# answer comes back empty. -- before the prompt keeps it from being parsed as a flag.
# stdin is closed because opencode run waits for EOF on an open one.
export OPENCODE_CONFIG_CONTENT='{"agent":{"soft-task-vision":{"model":"softoria/Softoria-HD","mode":"primary","tools":{"*":false},"permission":{"*":"deny"}}}}'

exec opencode run --standalone --agent soft-task-vision -m softoria/Softoria-HD \
  -f "$abs" -- "$question" < /dev/null
