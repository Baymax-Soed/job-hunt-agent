# Scheduling the job-hunt-agent

Run the pipeline automatically (for example every weekday morning) so new postings are captured, CVs are drafted and you get a Slack ping, without opening your agent.

`run-pipeline.sh` calls your agent's headless mode with a fixed prompt. It works with any agent that has a one-shot CLI.

## Safety design
A scheduled run has no human present, so it is deliberately limited:
- It never applies to jobs and never messages anyone except the `job-hunt:notify` Slack post to you.
- It skips interview prep (which needs your answers) and does not edit `facts/`.
- Anything needing a decision is written to *Open Actions* in `.agents/skills/job-hunt/state.md` for you to read next time.
- A lock folder stops two runs overlapping. Each run logs to `schedule/logs/`.

## 1. Test it first
```bash
DRY_RUN=1 schedule/run-pipeline.sh          # prints the command only
schedule/run-pipeline.sh                     # real run, backlog only (default)
```
Start with the default `MODE=--backlog-only`, which only processes URLs you pasted into `backlog.md`. A full site scan (`MODE=""`) needs a browser tool that is signed in to LinkedIn and available without you at the keyboard, which many setups cannot provide. Try it interactively first.

## 2. Give the agent just enough permission
Headless runs cannot ask for approval, so a run stalls unless the agent is pre-approved for the few things it needs: read and write files in this folder, `uv run` (CV builder) and `curl` (Slack). Pass the flags through `AGENT_ARGS`. Check your version's CLI help; flag names change between releases. Examples:
```bash
# Claude Code
AGENT=claude AGENT_ARGS='--permission-mode acceptEdits --allowedTools Bash(uv:*) Bash(curl:*)' schedule/run-pipeline.sh
# Codex
AGENT=codex  AGENT_ARGS='--sandbox workspace-write' schedule/run-pipeline.sh
# Gemini CLI
AGENT=gemini schedule/run-pipeline.sh
```
Avoid "skip all permissions" modes. This project holds personal data and the agent reads web pages.

## 3. Schedule it
**macOS or Linux (cron)**: run `crontab -e` and add (weekdays 08:00):
```cron
0 8 * * 1-5  cd /full/path/to/job-hunt-agent && AGENT=claude AGENT_ARGS='...' schedule/run-pipeline.sh >> schedule/logs/cron.log 2>&1
```
Cron has a minimal PATH. If it cannot find `claude`, `uv` or `curl`, add a `PATH=...` line at the top of the crontab, and put `SLACK_WEBHOOK_URL=...` there too.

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
3. In the task's environment settings, add `SLACK_WEBHOOK_URL` if you want the notification, and make sure `uv` is available so CVs can be built. If it is not, the task can still capture jobs and draft the CV markdown.
4. Run it once manually and read the result before trusting the schedule.

**Things to confirm in Claude Code, since this changes between releases**
- Where a cloud run's output lands (commits, a branch or a pull request) and whether you must merge it back into your local folder.
- Whether the cloud environment can run `uv`, reach `curl`/Slack, and use a browser. Assume it **cannot** use your signed-in LinkedIn session, so use `--backlog-only`.
- What the task is allowed to do without asking. Keep it limited to reading and writing files in the repo.
You can ask Claude Code directly: "Set up a scheduled task for this repo using schedule/prompt.md, weekdays at 08:00, backlog only."

**Which to choose**
- Want it hands-off and your laptop is often closed: cloud scheduled task, `--backlog-only`.
- Want local files, local `uv` and your own browser: use the shell script with cron or launchd on your own machine (sections 1-3 above).
- Same safety rules either way: scheduled runs never apply, never ask questions, never edit `facts/`.

## 4. Review what it did
- Read the newest file in `schedule/logs/`.
- Read *Open Actions* in `.agents/skills/job-hunt/state.md`.
- Open new CVs in `companies/<company>/cv/` and check them before you apply. A scheduled run produces drafts, never submissions.
