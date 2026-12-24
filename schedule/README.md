# Scheduling the job-hunt-agent

Run the pipeline automatically (for example every weekday morning) so new postings are captured and CVs are drafted without opening your agent.

`run-pipeline.sh` calls your agent's headless mode with a fixed prompt. It works with any agent that has a one-shot CLI.

## Safety design
A scheduled run has no human present and reads untrusted web pages, so a malicious job posting could try to hijack the agent ("prompt injection"). The design limits the damage:
- **You find out by exit code and log.** Exit 0 = finished cleanly; 1 = another run was in progress; 3 = protected files changed (do not trust the results); 4 = the integrity baseline could not be taken; any other number = the agent failed. The runner prints a one-line result and writes everything to `schedule/logs/`. Cron can mail you the output (`MAILTO=`), and launchd keeps the log file named in the plist.
- **Trusted copy.** At start the runner copies itself and the prompt to a private temp directory and runs from there. An agent that edits the repo's scripts cannot change what runs afterwards, and bash does not re-read a modified runner mid-run. Each run leaves a small temp directory for your OS to clean up.
- **The log and the verdict can't be forged.** The live log is written in the runner's private temp directory, out of the agent's reach, and copied into `schedule/logs/` only at the end (skipped if that folder was replaced by a symlink). Every line the agent prints is prefixed `[agent] `, so only the runner can produce a bare `OK`, `WARNING` or `FAILED` line.
- **Integrity check.** The runner hashes every file in the repo except the agent's working set (`index.md`, `gaps.md`, `backlog.md`, `companies/`, `state.md`, logs) before and after the run. It records every symlink without following it (checked before the exclusions, so a working-set path swapped for a link is caught), marks unreadable files, records directory modes, and hashes all of `.git` except plain data such as `objects/`, `refs/`, `logs/` and `index` (so hooks, `config`, `commondir`, `modules/` and similar are covered). A directory that cannot be listed makes the check fail. *Any* difference, or any failure to take the snapshot, ends the run with exit code 3 and a warning; if the baseline cannot be taken the agent is not started (exit 4). The check runs before anything else that could fail. This is a *detective* control: it tells you something went wrong, it does not stop the agent in the moment. The permission settings below limit what it can do.
- **CV builder is confined.** `build_cv.py` reads and writes only inside `companies/` (symlinks resolved), reads only `.md` and writes only `.docx`, so the allowed command cannot be used to overwrite other files.
- **Python runs in isolated mode** (`python3 -I`) in the runner, so a planted module cannot hijack it.
- **It never applies to jobs**, skips interview prep, and does not edit `facts/`.
- Decisions that need you go to *Open Actions* in `.agents/skills/job-hunt/state.md`.
- A lock folder stops two runs overlapping. Each run logs to `schedule/logs/`.

## 1. Test it first
```bash
DRY_RUN=1 schedule/run-pipeline.sh          # prints the command only
schedule/run-pipeline.sh                     # real run, backlog only (default)
```
Start with the default `MODE=--backlog-only`, which only processes URLs you pasted into `backlog.md`. A full site scan (`MODE=""`) needs a browser tool that is signed in to LinkedIn and available without you at the keyboard, which many setups cannot provide. Try it interactively first.

## 2. Give the agent just enough permission
Headless runs cannot ask for approval, so pre-approve only what the pipeline needs. Pass flags through `AGENT_ARGS`. **Check your version's CLI help; flag names and rule syntax change between releases.**

What the agent legitimately needs:
- read and write files in this folder (narrowed below)
- run the CV builder: `uv run .agents/skills/job-hunt/scripts/build_cv.py ...`
- browse, for a full scan only

What it must **not** get: `curl`, general `uv`, or general shell. Do not use wildcard grants such as `Bash(uv:*)` or `Bash(curl:*)`, and avoid "skip all permissions" modes.

Examples (verify against your CLI version):
```bash
# Claude Code: use the example settings file (allow-list + deny-list), no quoting problems
AGENT=claude AGENT_ARGS='--permission-mode acceptEdits --settings schedule/claude-settings.example.json' schedule/run-pipeline.sh
# Codex
AGENT=codex  AGENT_ARGS='--sandbox workspace-write' schedule/run-pipeline.sh
# Gemini CLI
AGENT=gemini schedule/run-pipeline.sh
```
`schedule/claude-settings.example.json` allows edits only to `index.md`, `gaps.md`, `backlog.md`, `companies/` and `state.md`, allows only the CV builder command in the shell, and denies `curl`, `wget`, `rm`, edits to `.git/`, and edits to `facts/`, `schedule/`, the scripts, `AGENTS.md` and the agent and skill definitions. Other agents have similar settings files; copy the same allow/deny idea. Remember `AGENT_ARGS` is split on spaces, so put rules in a settings file rather than on the command line.

Further hardening, in order of value:
1. Run the agent in a sandbox or container with **restricted network egress** (allow only the sites you scan).
2. Keep `--backlog-only`: you choose every URL, so the agent reads far less untrusted content.
3. Keep the repo on a machine and account that hold nothing else sensitive. The agent also inherits your other environment variables (for example API keys); if that worries you, start it with an allow-listed environment (`env -i PATH=... HOME=... ...`) instead of the full one.
4. Make `schedule/` and the scripts read-only to the agent's OS user, if you can run it as a different user.
5. Review each run's log and the git diff before acting on anything.

## 3. Schedule it
**macOS or Linux (cron)**: run `crontab -e` and add (weekdays 08:00):
```cron
0 8 * * 1-5  cd /full/path/to/job-hunt-agent && AGENT=claude AGENT_ARGS='...' schedule/run-pipeline.sh >> schedule/logs/cron.log 2>&1
```
Cron has a minimal PATH. If it cannot find `claude` or `uv`, add a `PATH=...` line at the top of the crontab.

**macOS (launchd)**: save as `~/Library/LaunchAgents/job-hunt-agent.plist`, then `launchctl load` it:
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>job-hunt-agent</string>
  <key>ProgramArguments</key><array><string>/full/path/to/job-hunt-agent/schedule/run-pipeline.sh</string></array>
  <key>StartCalendarInterval</key><dict><key>Hour</key><integer>8</integer><key>Minute</key><integer>0</integer></dict>
  <key>EnvironmentVariables</key><dict>
    <key>PATH</key><string>/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin</string>
    <key>AGENT</key><string>claude</string>
  </dict>
  <key>StandardOutPath</key><string>/full/path/to/job-hunt-agent/schedule/logs/launchd.log</string>
  <key>StandardErrorPath</key><string>/full/path/to/job-hunt-agent/schedule/logs/launchd.log</string>
</dict></plist>
```
**Agent-native schedulers**: see "Claude Code native option" below. Other agents may have their own; if so, give them the prompt in `schedule/prompt.md`.

## Claude Code native option

Claude Code can schedule the run itself, with no cron or shell script. The prompt is the same one: `schedule/prompt.md` (replace `{MODE}` with `--backlog-only`, or leave it empty for a full scan). There are two kinds, and they behave very differently:

| | Cloud scheduled task (`/schedule`) | Session loop (`/loop`) |
|---|---|---|
| Runs when | On a cron schedule, even if your laptop is off | Only while that Claude Code session stays open |
| Runs where | Anthropic's cloud, against a **GitHub copy of this repo** | Your machine, in this folder |
| Local files, `uv`, signed-in browser | No (cloud checkout only) | Yes |
| Good for | Daily `--backlog-only` runs | Short bursts while you are working |

**Set up a cloud scheduled task**
1. Push this repo to a **private** GitHub repo. It will hold your facts and CVs, so never make it public.
2. In Claude Code, type `/schedule`, paste the prompt from `schedule/prompt.md` with `{MODE}` set to `--backlog-only`, pick the repo, and choose a time (for example weekdays 08:00).
3. Make sure `uv` is available so CVs can be built; if it is not, the task can still capture jobs and draft the CV markdown. Review the task's output yourself before acting on it.
4. Run it once manually and read the result before trusting the schedule.

**Things to confirm in Claude Code, since this changes between releases**
- Where a cloud run's output lands (commits, a branch or a pull request) and whether you must merge it back into your local folder.
- Whether the cloud environment can run `uv` and use a browser. Assume it **cannot** use your signed-in LinkedIn session, so use `--backlog-only`.
- What the task is allowed to do without asking. Keep it limited to reading and writing files in the repo.
You can ask Claude Code directly: "Set up a scheduled task for this repo using schedule/prompt.md, weekdays at 08:00, backlog only."

**Which to choose**
- Want it hands-off and your laptop is often closed: cloud scheduled task, `--backlog-only`.
- Want local files, local `uv` and your own browser: use the shell script with cron or launchd on your own machine (sections 1-3 above).
- Same rules either way: scheduled runs never apply, never ask questions, never edit `facts/`. Only the shell script has the integrity check.

## 4. Review what it did
- Read the newest file in `schedule/logs/`.
- Read *Open Actions* in `.agents/skills/job-hunt/state.md`.
- Open new CVs in `companies/<company>/cv/` and check them before you apply. A scheduled run produces drafts, never submissions.
