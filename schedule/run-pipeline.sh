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
# Exit codes: 0 ok | 1 another run in progress | 2 bad setup | 3 protected files changed
#             4 could not take the integrity baseline | anything else = the agent's own failure code
#
# Safety model (details in schedule/README.md):
#  * Trusted copy: this script and the prompt are copied to a private temp directory first, and
#    everything after that runs from the copy, so an agent that edits the repo's scripts cannot
#    change what runs next.
#  * The live log is written inside that private directory, not in the repo, and is copied to
#    schedule/logs/ only at the end (and only if that folder was not swapped for a symlink).
#  * Every line the agent prints is prefixed "[agent] ", so only this script can produce a bare
#    OK / WARNING / FAILED verdict line.
#  * Every file outside the agent's working set is hashed before and after; any difference, or
#    any failure to take the snapshot, fails the run.
#  * The result is reported as fixed text plus runner-computed counts, never raw agent output.
set -euo pipefail

if [ -z "${JH_TRUSTED:-}" ] && [ "${DRY_RUN:-0}" != "1" ]; then
  REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
  TMPD="$(mktemp -d)"
  cp "$REPO/schedule/run-pipeline.sh" "$TMPD/run.sh"
  cp "$REPO/schedule/prompt.md"       "$TMPD/prompt.md"
  mkdir -m 700 "$TMPD/w"                       # private, writable scratch for the live log
  chmod 500 "$TMPD/run.sh"; chmod 400 "$TMPD/prompt.md"; chmod 500 "$TMPD"
  JH_TRUSTED=1 JH_REPO="$REPO" JH_TMP="$TMPD" exec bash "$TMPD/run.sh" "$@"
fi

cd "${JH_REPO:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
AGENT="${AGENT:-claude}"
MODE="${MODE---backlog-only}"
LOG_DIR="schedule/logs"
LOCK="schedule/.lock"
if [ -n "${JH_TMP:-}" ]; then PROMPT_FILE="$JH_TMP/prompt.md"; else PROMPT_FILE="schedule/prompt.md"; fi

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
[ -n "${JH_TMP:-}" ] || { echo "Start this via schedule/run-pipeline.sh; it relaunches itself from a private copy." >&2; exit 2; }

LIVE="$JH_TMP/w/run.log"; : > "$LIVE"
mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/$(date +%Y%m%d-%H%M%S).log"
emit() { printf '%s\n' "$*" | tee -a "$LIVE"; }          # runner line: stdout + live log
persist_log() {                                             # copy the live log into the repo, safely
  if [ -L "$LOG_DIR" ] || [ -L "$LOG" ]; then
    echo "schedule/logs was replaced by a symlink; not writing there. Live log: $LIVE" >&2
  else
    cat "$LIVE" > "$LOG" 2>/dev/null || true
  fi
}

# Hash every file the agent must NOT change. Walks the whole repo (so NEW files are caught too)
# except the agent's working set. python -I = isolated mode: ignores env vars and the current
# directory, so planted modules cannot hijack it. Details:
#  * Symlinks (file or directory) are recorded as "symlink:<sha of target>" and never followed.
#    This runs BEFORE the working-set exclusions, so a working-set path replaced by a symlink
#    is caught too.
#  * Unreadable files are recorded as "unreadable". Directories are recorded with their mode.
#  * A directory that cannot be listed makes the snapshot FAIL (the run then fails closed).
#  * .git is hashed except for plain data that changes during normal use (objects/, refs/,
#    logs/, index, HEAD and similar), so hooks, config, commondir, modules/ etc. are covered.
#  * Any difference between BEFORE and AFTER fails the run.
snapshot() {
  python3 -I - <<'PY'
import hashlib, os
sep = os.sep
writable_files = {"index.md", "gaps.md", "backlog.md", ".agents/skills/job-hunt/state.md"}
writable_paths = {"companies", "schedule/logs", "schedule/.lock"}
writable_prefixes = tuple(p + "/" for p in writable_paths)
git_data_dirs = {"objects", "refs", "logs"}
git_data_files = {"index", "HEAD", "ORIG_HEAD", "FETCH_HEAD", "COMMIT_EDITMSG", "packed-refs", "AUTO_MERGE", "MERGE_HEAD", "MERGE_MSG", "index.lock"}
out = []
def rel(d, n):
    return os.path.relpath(os.path.join(d, n), ".").replace(sep, "/")
def is_writable(p):
    return p in writable_files or p in writable_paths or p.startswith(writable_prefixes)
def onerror(e):
    raise e                                   # fail closed: an unlistable directory aborts the snapshot
for d, dirs, fs in os.walk(".", onerror=onerror):
    in_git = d == "./.git" or d.startswith("./.git/")
    for n in dirs + fs:
        full = os.path.join(d, n)
        if os.path.islink(full):
            t = os.readlink(full)
            out.append("symlink:" + hashlib.sha256(t.encode("utf-8", "surrogateescape")).hexdigest() + "  " + rel(d, n))
    if in_git:
        dirs[:] = [x for x in dirs if x not in git_data_dirs]
    else:
        for n in dirs:
            full = os.path.join(d, n); p = rel(d, n)
            if not os.path.islink(full) and not is_writable(p) and p != ".git":
                out.append("dir:%o  %s" % (os.lstat(full).st_mode & 0o7777, p))
    for n in fs:
        full = os.path.join(d, n); p = rel(d, n)
        if os.path.islink(full) or n == ".DS_Store":
            continue
        if in_git:
            if n in git_data_files:
                continue
        elif is_writable(p):
            continue
        try:
            with open(full, "rb") as f:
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
  echo "Another run is in progress ($LOCK exists). Exiting." >&2
  exit 1
fi
trap 'persist_log; rmdir "$LOCK"' EXIT

if ! BEFORE="$(snapshot)"; then
  emit "FAILED: could not take the integrity baseline; the agent was not started."
  exit 4
fi
CBEFORE="$(company_files)"
emit "[runner] $(date +%Y-%m-%dT%H:%M:%S%z) start AGENT=$AGENT MODE='${MODE}'"
set +e
# Every agent line is prefixed so it can never look like a runner verdict.
"${CMD[@]}" 2>&1 | awk '{ print "[agent] " $0; fflush() }' | tee -a "$LIVE"
RC=${PIPESTATUS[0]}
set -e
emit "[runner] $(date +%Y-%m-%dT%H:%M:%S%z) agent exit=$RC"

# Integrity comes FIRST, before anything else can fail. Any failure to snapshot, or any
# difference at all between BEFORE and AFTER, is an integrity failure.
INTEGRITY_OK=1
if ! AFTER="$(snapshot)"; then
  INTEGRITY_OK=0; AFTER=""
elif [ "$BEFORE" != "$AFTER" ]; then
  INTEGRITY_OK=0
fi
if [ "$INTEGRITY_OK" -ne 1 ]; then
  emit "WARNING: job-hunt-agent run changed protected files (or the check could not complete), so its results should not be trusted. Review with git diff and git status before using anything. Log: $LOG"
  # Names are for display only: computed after the verdict, sanitised, and never allowed to abort.
  CHANGED="$( { diff <(printf '%s\n' "$BEFORE") <(printf '%s\n' "$AFTER") || true; } | sed -nE 's/^[<>] [^ ]+  //p' | sort -u | sed -n '1,20p' | tr -cd 'A-Za-z0-9._/() \n-')" || CHANGED="(could not list names)"
  [ -n "$CHANGED" ] && emit "[runner] first affected paths:" && emit "$CHANGED"
  exit 3
fi

if [ "$RC" -ne 0 ]; then
  emit "FAILED: job-hunt-agent run failed (exit $RC). Log: $LOG"
  exit "$RC"
fi

# Runner-computed facts only, never agent text. Best effort: a failure here is not fatal.
CAFTER="$(company_files)"
NEWF="$( { comm -13 <(printf '%s\n' "$CBEFORE") <(printf '%s\n' "$CAFTER") || true; } | sed 's/^[0-9a-f]*  //')"
N_JOBS="$(printf '%s\n' "$NEWF" | grep -c '/jobs/.*\.md$' || true)"
N_CVS="$(printf '%s\n' "$NEWF" | grep -c '/cv/.*\.docx$' || true)"
emit "OK: job-hunt-agent run finished (mode: ${MODE:-full scan}). New or changed job files: ${N_JOBS}. New or changed CV documents: ${N_CVS}. Review them and Open Actions in state.md before applying. Log: $LOG"
