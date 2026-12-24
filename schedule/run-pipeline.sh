#!/usr/bin/env bash
# Run the job-hunt pipeline headlessly with the coding agent of your choice.
# Usage:   schedule/run-pipeline.sh
# Options (environment variables):
#   AGENT=claude|codex|gemini   which agent CLI to call            (default: claude)
#   MODE="--backlog-only"       flags passed to job-hunt:pipeline  (default: --backlog-only)
#                               use "" for a full site scan (needs a signed-in browser tool)
#   AGENT_ARGS="..."            extra flags for the agent CLI (permissions). See schedule/README.md
#   DRY_RUN=1                   print the command instead of running it
# Safety: the agent gets NO Slack access. This script snapshots protected files before the
# run, compares them after, and sends the Slack message itself (scripts/notify.sh).
set -euo pipefail

cd "$(dirname "$0")/.."
AGENT="${AGENT:-claude}"
MODE="${MODE---backlog-only}"
LOG_DIR="schedule/logs"
LOCK="schedule/.lock"
NOTIFY=".agents/skills/job-hunt/scripts/notify.sh"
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

# Hash everything the agent must NOT change: instructions, facts, scripts, schedule.
# state.md (the agent's notebook) and logs are excluded. Prints "hash  path" lines.
snapshot() {
  python3 - <<'PY'
import hashlib, os
skip_files = {os.path.join(".agents","skills","job-hunt","state.md")}
roots = ["AGENTS.md", "CLAUDE.md", "facts", "schedule", ".agents"]
out = []
def add(p):
    if p in skip_files or p.startswith(os.path.join("schedule","logs")) or p.startswith(os.path.join("schedule",".lock")):
        return
    with open(p, "rb") as f:
        out.append(hashlib.sha256(f.read()).hexdigest() + "  " + p)
for r in roots:
    if os.path.isfile(r):
        add(r)
    elif os.path.isdir(r):
        for d, _, fs in os.walk(r):
            for n in fs:
                add(os.path.join(d, n))
print("\n".join(sorted(out)))
PY
}

# Prevent overlapping runs (mkdir is atomic)
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "Another run is in progress ($LOCK exists). Exiting." | tee -a "$LOG" >&2
  exit 1
fi
trap 'rmdir "$LOCK"' EXIT

BEFORE="$(snapshot)"
echo "[$(date +%Y-%m-%dT%H:%M:%S%z)] start AGENT=$AGENT MODE='${MODE}'" | tee -a "$LOG"
OUT="$LOG.out"   # agent output copy, kept beside the log (gitignored)
set +e
"${CMD[@]}" 2>&1 | tee -a "$LOG" "$OUT"
RC=${PIPESTATUS[0]}
set -e
AFTER="$(snapshot)"
echo "[$(date +%Y-%m-%dT%H:%M:%S%z)] agent exit=$RC" | tee -a "$LOG"

# diff exits 1 when files differ; that is the case we want to report, not die on.
CHANGED="$( { diff <(printf '%s\n' "$BEFORE") <(printf '%s\n' "$AFTER") || true; } | sed -n 's/^[<>] [0-9a-f]*  //p' | sort -u | head -20)"
if [ -n "$CHANGED" ]; then
  echo "INTEGRITY FAIL: protected files changed during the run:" | tee -a "$LOG"
  echo "$CHANGED" | tee -a "$LOG"
  "$NOTIFY" ":warning: job-hunt-agent run changed protected files, so its results should not be trusted. Review with git diff before using anything. Files: $(echo "$CHANGED" | tr '\n' ' ') Log: $LOG" || true
  exit 3
fi

TAIL="$(tail -c 1500 "$OUT")"
if [ "$RC" -ne 0 ]; then
  "$NOTIFY" ":x: job-hunt-agent run failed (exit $RC). Log: $LOG" || true
  exit "$RC"
fi
"$NOTIFY" ":briefcase: job-hunt-agent run finished (mode: ${MODE:-full scan}). Review new CVs in companies/ and Open Actions in state.md before applying. Log: $LOG
${TAIL}" || true
echo "[$(date +%Y-%m-%dT%H:%M:%S%z)] done" | tee -a "$LOG"
