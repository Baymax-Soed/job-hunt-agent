#!/usr/bin/env bash
# Run the job-hunt pipeline headlessly with the coding agent of your choice.
# Usage:   schedule/run-pipeline.sh
# Options (environment variables):
#   AGENT=claude|codex|gemini   which agent CLI to call            (default: claude)
#   MODE="--backlog-only"       flags passed to job-hunt:pipeline  (default: --backlog-only)
#                               use "" for a full site scan (needs a signed-in browser tool)
#   AGENT_ARGS="..."            extra flags for the agent CLI (permissions, model). See schedule/README.md
#   DRY_RUN=1                   print the command instead of running it
set -euo pipefail

cd "$(dirname "$0")/.."
AGENT="${AGENT:-claude}"
MODE="${MODE---backlog-only}"
LOG_DIR="schedule/logs"
LOCK="schedule/.lock"
mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/$(date +%Y%m%d-%H%M%S).log"

PROMPT="$(sed "s|{MODE}|${MODE}|" schedule/prompt.md)"

case "$AGENT" in
  claude) CMD=(claude -p "$PROMPT") ;;
  codex)  CMD=(codex exec "$PROMPT") ;;
  gemini) CMD=(gemini -p "$PROMPT") ;;
  *) echo "Unknown AGENT '$AGENT' (use claude, codex or gemini)" >&2; exit 2 ;;
esac
# shellcheck disable=SC2206
[ -n "${AGENT_ARGS:-}" ] && CMD+=( $AGENT_ARGS )

if [ "${DRY_RUN:-0}" = "1" ]; then
  printf 'Would run:'; printf ' %q' "${CMD[@]}"; echo; exit 0
fi

# Prevent overlapping runs (mkdir is atomic)
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "Another run is in progress ($LOCK exists). Exiting." | tee -a "$LOG" >&2
  exit 1
fi
trap 'rmdir "$LOCK"' EXIT

echo "[$(date -Iseconds)] start AGENT=$AGENT MODE='${MODE}'" | tee -a "$LOG"
"${CMD[@]}" 2>&1 | tee -a "$LOG"
echo "[$(date -Iseconds)] done" | tee -a "$LOG"
