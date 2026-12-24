#!/usr/bin/env bash
# Run the job-hunt pipeline headlessly with the coding agent of your choice.
# Usage:   schedule/run-pipeline.sh
# Options (environment variables):
#   AGENT=claude|codex|gemini   which agent CLI to call            (default: claude)
#   MODE="--backlog-only"       flags passed to job-hunt:pipeline  (default: --backlog-only)
#                               use "" for a full site scan (needs a signed-in browser tool)
#   AGENT_ARGS="..."            extra flags for the agent CLI (permissions). See schedule/README.md
#   DRY_RUN=1                   print the command instead of running it
#
# Safety model (details in schedule/README.md):
#  * Trusted copy: this script, notify.sh and the prompt are copied to a private temp
#    directory first, and everything after that runs from the copy, so an agent that edits
#    the repo's scripts cannot change what runs next.
#  * The agent never sees SLACK_WEBHOOK_URL and has no Slack access.
#  * Every file outside the agent's working set is hashed before and after; any change fails the run.
#  * Slack messages are fixed text plus runner-computed counts, never raw agent output.
set -euo pipefail

if [ -z "${JH_TRUSTED:-}" ] && [ "${DRY_RUN:-0}" != "1" ]; then
  REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
  TMPD="$(mktemp -d)"
  cp "$REPO/schedule/run-pipeline.sh"                     "$TMPD/run.sh"
  cp "$REPO/.agents/skills/job-hunt/scripts/notify.sh"    "$TMPD/notify.sh"
  cp "$REPO/schedule/prompt.md"                           "$TMPD/prompt.md"
  chmod 500 "$TMPD/run.sh" "$TMPD/notify.sh"; chmod 400 "$TMPD/prompt.md"; chmod 500 "$TMPD"
  JH_TRUSTED=1 JH_REPO="$REPO" JH_TMP="$TMPD" exec bash "$TMPD/run.sh" "$@"
fi

cd "${JH_REPO:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
AGENT="${AGENT:-claude}"
MODE="${MODE---backlog-only}"
LOG_DIR="schedule/logs"
LOCK="schedule/.lock"
if [ -n "${JH_TMP:-}" ]; then
  NOTIFY="$JH_TMP/notify.sh"; PROMPT_FILE="$JH_TMP/prompt.md"
else
  NOTIFY=".agents/skills/job-hunt/scripts/notify.sh"; PROMPT_FILE="schedule/prompt.md"
fi
mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/$(date +%Y%m%d-%H%M%S).log"

PROMPT="$(sed "s|{MODE}|${MODE}|" "$PROMPT_FILE")"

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

# Hash every file the agent must NOT change. Walks the whole repo (so NEW files are caught too)
# except the agent's working set. python -I = isolated mode: ignores env vars and the current
# directory, so planted modules cannot hijack it. Details:
#  * Symlinks (file or directory) are recorded as "symlink:<sha of target>" and never followed.
#    This check runs BEFORE the working-set exclusions, so a working-set path replaced by a
#    symlink is also caught.
#  * Unreadable files are recorded as "unreadable". Any difference between BEFORE and AFTER fails.
#  * In .git only the parts that can run code or change behaviour are hashed: config,
#    config.worktree, hooks/ and info/. Objects, index, logs and refs are ignored.
snapshot() {
  python3 -I - <<'PY'
import hashlib, os
sep = os.sep
writable_files = {"index.md", "gaps.md", "backlog.md", ".agents/skills/job-hunt/state.md"}
writable_dirs = ("companies/", "schedule/logs/", "schedule/.lock/")
git_keep_files = {".git/config", ".git/config.worktree"}
git_keep_dirs = (".git/hooks/", ".git/info/")
out = []
def rel(d, n):
    return os.path.relpath(os.path.join(d, n), ".").replace(sep, "/")
for d, dirs, fs in os.walk("."):
    for n in dirs + fs:
        p = rel(d, n)
        if os.path.islink(os.path.join(d, n)):
            t = os.readlink(os.path.join(d, n))
            out.append("symlink:" + hashlib.sha256(t.encode("utf-8", "surrogateescape")).hexdigest() + "  " + p)
    if d == "./.git":
        dirs[:] = [x for x in dirs if x in ("hooks", "info")]   # skip objects/, refs/, logs/ ...
    for n in fs:
        p = rel(d, n)
        if os.path.islink(os.path.join(d, n)):
            continue
        if n == ".DS_Store" or p in writable_files or p.startswith(writable_dirs):
            continue
        if p == ".git" or p.startswith(".git/"):
            if not (p in git_keep_files or p.startswith(git_keep_dirs) or p == ".git"):
                continue
        try:
            with open(p, "rb") as f:
                out.append(hashlib.sha256(f.read()).hexdigest() + "  " + p)
        except OSError:
            out.append("unreadable  " + p)
print("\n".join(sorted(out)))
PY
}
# Same idea for the files under companies/, only used to COUNT what the run produced.
# Best effort and never fatal: only regular files, errors skipped.
company_files() {
  python3 -I - <<'PY' || true
import hashlib, os, stat
out = []
for d, _, fs in os.walk("companies"):
    for n in fs:
        p = os.path.join(d, n)
        try:
            if not stat.S_ISREG(os.lstat(p).st_mode):
                continue
            with open(p, "rb") as f:
                out.append(hashlib.sha256(f.read()).hexdigest() + "  " + p)
        except OSError:
            continue
print("\n".join(sorted(out)))
PY
}

# Prevent overlapping runs (mkdir is atomic)
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "Another run is in progress ($LOCK exists). Exiting." | tee -a "$LOG" >&2
  exit 1
fi
trap 'rmdir "$LOCK"' EXIT

if ! BEFORE="$(snapshot)"; then
  echo "Could not take the integrity baseline; refusing to run the agent." | tee -a "$LOG" >&2
  exit 4
fi
CBEFORE="$(company_files)"
echo "[$(date +%Y-%m-%dT%H:%M:%S%z)] start AGENT=$AGENT MODE='${MODE}'" | tee -a "$LOG"
set +e
# The agent gets no Slack webhook. Only the notify calls below receive it.
env -u SLACK_WEBHOOK_URL "${CMD[@]}" 2>&1 | tee -a "$LOG"
RC=${PIPESTATUS[0]}
set -e
echo "[$(date +%Y-%m-%dT%H:%M:%S%z)] agent exit=$RC" | tee -a "$LOG"

# Integrity comes FIRST, before anything else can fail. Any failure to snapshot, or any
# difference at all between BEFORE and AFTER, is an integrity failure.
INTEGRITY_OK=1
if ! AFTER="$(snapshot)"; then
  INTEGRITY_OK=0; CHANGED="(could not take the after-run snapshot)"
elif [ "$BEFORE" != "$AFTER" ]; then
  INTEGRITY_OK=0
  # Names for display only. diff exits 1 when files differ, which is expected here.
  CHANGED="$( { diff <(printf '%s\n' "$BEFORE") <(printf '%s\n' "$AFTER") || true; } | sed -nE 's/^[<>] [^ ]+  //p' | sort -u | head -20)"
fi
if [ "$INTEGRITY_OK" -ne 1 ]; then
  echo "INTEGRITY FAIL: protected files changed during the run:" | tee -a "$LOG"
  echo "$CHANGED" | tee -a "$LOG"
  SAFE="$(echo "$CHANGED" | head -5 | tr -cd 'A-Za-z0-9._/() \n-' | tr '\n' ' ')"
  "$NOTIFY" ":warning: job-hunt-agent run changed protected files, so its results should not be trusted. Review with git diff before using anything. First files: ${SAFE} Log: $LOG" || true
  exit 3
fi

if [ "$RC" -ne 0 ]; then
  "$NOTIFY" ":x: job-hunt-agent run failed (exit $RC). Log: $LOG" || true
  exit "$RC"
fi

# Runner-computed facts only, never agent text. Best effort: a failure here is not fatal.
CAFTER="$(company_files)"
NEWF="$( { comm -13 <(printf '%s\n' "$CBEFORE") <(printf '%s\n' "$CAFTER") || true; } | sed 's/^[0-9a-f]*  //')"
N_JOBS="$(printf '%s\n' "$NEWF" | grep -c '/jobs/.*\.md$' || true)"
N_CVS="$(printf '%s\n' "$NEWF" | grep -c '/cv/.*\.docx$' || true)"
"$NOTIFY" ":briefcase: job-hunt-agent run finished (mode: ${MODE:-full scan}). New or changed job files: ${N_JOBS}. New or changed CV documents: ${N_CVS}. Review them and Open Actions in state.md before applying. Log: $LOG" || true
echo "[$(date +%Y-%m-%dT%H:%M:%S%z)] done" | tee -a "$LOG"
